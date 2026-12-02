// Tocar (A2): la MANO que aprieta, elige, desplaza, ajusta y escribe sin Enter, solo por las puertas de accesibilidad
// de cada app (las mismas con las que el Compañero ya lee tu ventana). Tu puntero y tu teclado nunca se usan.
//   · Es el ÚNICO archivo de la app que puede pedir una acción de accesibilidad o cambiar un valor o el foco
//     (tests/test_monito_seguridad.py lo revisa). Aquí no hay eventos de verdad, ni en esta mano ni en ningún ayudante:
//     nada de publicar ni fabricar clics o teclas, ni mover el puntero, ni escuchar el teclado.
//   · Aquí NO se decide nada: cuando esta mano corre, el portero (Seguridad.swift) ya dijo que sí, el socio ya dio su OK
//     (o lo recordó) y ese OK ya se gastó para ESTE elemento.
//   · El orden de cada toque, igual en los dos modos: se vuelve a leer el elemento → (en vivo: el cursor fantasma enseña
//     la intención y puede frenarlo) → se pide UNA vez → se vuelve a leer para comprobar → se dice lo que PASÓ. Nunca se
//     reintenta: el sistema puede devolver error aunque sí se hizo (lo avisa su documentación), y un reintento puede ser
//     un doble clic. «No vi que cambiara nada» se dice tal cual.
//   · La guardia del foco: se anota tu app de enfrente antes; si la acción la cambió (Safari o un menú pueden activarse
//     solos), se regresa. Los menús se piden fuera del hilo principal, con tope.
//   · La bitácora: cada toque deja su renglón con tu puntero y tu app de enfrente antes y después.
// Solo AppKit y ApplicationServices (más Logica.swift y Seguridad.swift): se compila con la app y, suelto, con la prueba
// en vivo contra una ventana propia (Pruebas/FantasmaTocar.swift).
import AppKit
import ApplicationServices

@MainActor
enum Tocar {
    // MARK: los ganchos de quien presenta (el cursor fantasma y el aviso «hice X»: CONTRATO_A2.md)

    /// Llega en todas las fases, en los dos modos.
    static var alEvento: ((EventoToque) -> Void)?
    /// En vivo, ANTES de tocar: quien presenta vuela el fantasma, enseña «Voy a apretar: …» y contesta. `false` = un
    /// freno lo paró: la mano no toca. Si está puesta y no contesta en `topeIntencion`, tampoco toca (falla cerrado).
    /// Sin presentador, la acción se hace callada (la presentación no es la seguridad: esa ya pasó).
    static var intencion: ((EventoToque, @escaping (Bool) -> Void) -> Void)?
    /// ¿El socio está en una llamada o compartiendo pantalla? (entonces: callado, sin fantasma)
    static var enLlamada: (() -> Bool)?
    /// ¿La ventana del elemento se ve? (si no: no vuela, y se dice «detrás de tu ventana»)
    static var ventanaVisible: ((Destino) -> Bool)?
    /// Esc Esc o «Parar»: lo que esté por tocarse, ya no se toca.
    static var parado = false
    /// (30 s: quien presenta puede pausar con «tu mouse encima» y esperar el «Sigo» del socio hasta 20 s)
    static let topeIntencion: TimeInterval = 30
    /// Cuánto se espera a VER el cambio después de pedirlo (solo se vuelve a leer; no se vuelve a pedir).
    static let topeComprobar: TimeInterval = 0.9
    static let cadaLectura: TimeInterval = 0.08

    // MARK: lo que dice el sistema de un elemento

    static func atributo(_ el: AXUIElement, _ k: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(el, k as CFString, &v) == .success ? v : nil
    }

    static func cadena(_ el: AXUIElement, _ k: String) -> String? {
        guard let v = atributo(el, k) else { return nil }
        if let s = v as? String { return Texto.limpio(s, tope: 300) }
        if let n = v as? NSNumber { return n.stringValue }
        return nil
    }

    static func marco(_ el: AXUIElement) -> CGRect? {
        guard let p = atributo(el, kAXPositionAttribute), let t = atributo(el, kAXSizeAttribute),
              CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(t) == AXValueGetTypeID() else { return nil }
        var o = CGPoint.zero, s = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &o), AXValueGetValue(t as! AXValue, .cgSize, &s) else { return nil }
        return CGRect(origin: o, size: s)
    }

    static func elemento(_ v: CFTypeRef?) -> AXUIElement? {
        guard let v = v, CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    static func padre(_ el: AXUIElement) -> AXUIElement? { elemento(atributo(el, kAXParentAttribute)) }

    static func hijos(_ el: AXUIElement) -> [AXUIElement] { (atributo(el, kAXChildrenAttribute) as? [AXUIElement]) ?? [] }

    /// Su nombre, en el mismo orden que usa el portero (Actuar.destino): título, descripción, marcador, ayuda.
    static func etiqueta(_ el: AXUIElement) -> String? {
        if let s = cadena(el, kAXTitleAttribute) ?? cadena(el, kAXDescriptionAttribute) ?? cadena(el, kAXPlaceholderValueAttribute)
            ?? cadena(el, kAXHelpAttribute) { return s }
        return elemento(atributo(el, kAXTitleUIElementAttribute)).flatMap { cadena($0, kAXValueAttribute) }
    }

    static func acciones(_ el: AXUIElement) -> [String] {
        var n: CFArray?
        guard AXUIElementCopyActionNames(el, &n) == .success, let l = n as? [String] else { return [] }
        return l
    }

    static func sePuedeCambiar(_ el: AXUIElement, _ k: String) -> Bool {
        var si: DarwinBoolean = false
        return AXUIElementIsAttributeSettable(el, k as CFString, &si) == .success && si.boolValue
    }

    /// La página MÁS CERCANA que contiene al elemento (un marco incrustado manda) y si está dentro de alguna.
    static func paginaDe(_ el: AXUIElement) -> (url: String?, dentro: Bool) {
        var x: AXUIElement? = el
        var vueltas = 0
        while let e = x, vueltas < 60 {
            if cadena(e, kAXRoleAttribute) == "AXWebArea" {
                if let v = atributo(e, kAXURLAttribute), CFGetTypeID(v) == CFURLGetTypeID() { return ((v as! URL).absoluteString, true) }
                return (nil, true)
            }
            x = padre(e)
            vueltas += 1
        }
        return (nil, false)
    }

    /// La barra de desplazamiento vertical del área que contiene al elemento (o la suya, si él es el área).
    static func barraDe(_ el: AXUIElement) -> AXUIElement? {
        var x: AXUIElement? = el
        var vueltas = 0
        while let e = x, vueltas < 60 {
            if cadena(e, kAXRoleAttribute) == "AXScrollArea", let b = elemento(atributo(e, kAXVerticalScrollBarAttribute)) { return b }
            x = padre(e)
            vueltas += 1
        }
        return nil
    }

    /// Lo que el portero necesita saber del elemento ANTES de decidir (sus puertas, si está habilitado, el marco de su
    /// ventana, su página más cercana, si está fuera de la página y algo que lo identifique). Lo llama Actuar.destino.
    static func completar(_ d: inout Destino, _ el: AXUIElement) {
        var a = acciones(el)
        if sePuedeCambiar(el, kAXValueAttribute) { a.append("AXValue") }
        if sePuedeCambiar(el, kAXFocusedAttribute) { a.append("AXFocused") }
        if barraDe(el) != nil { a.append("AXScrollBar") }
        d.acciones = a
        d.habilitado = (atributo(el, kAXEnabledAttribute) as? NSNumber)?.boolValue
        if let w = elemento(atributo(el, kAXWindowAttribute)) { d.marcoVentana = marco(w) }
        let (u, dentro) = paginaDe(el)
        if let u = u, Destino.host(u) != Destino.host(d.url) || d.url == nil { d.urlMarco = u }
        d.fueraDePagina = d.navegador && !dentro
        let dom = cadena(el, "AXDOMIdentifier") ?? cadena(el, kAXIdentifierAttribute) ?? ""
        d.ident = dom + "#" + String(CFHash(el))
    }

    /// Lo que la mano lee antes y después de tocar. `barra`: la de su área, si se va a desplazar.
    static func leer(_ el: AXUIElement, barra: AXUIElement? = nil, pagina: String? = nil) -> Lectura {
        guard let rol = cadena(el, kAXRoleAttribute) else { return Lectura(existe: false) }
        var l = Lectura(existe: true, rol: rol, etiqueta: etiqueta(el), valor: cadena(el, kAXValueAttribute), marco: marco(el))
        l.habilitado = (atributo(el, kAXEnabledAttribute) as? NSNumber)?.boolValue
        l.foco = (atributo(el, kAXFocusedAttribute) as? NSNumber)?.boolValue
        l.pagina = pagina ?? paginaDe(el).url.flatMap { u in URLComponents(string: u).map { ($0.host ?? "") + $0.path } }
        if let b = barra { l.desplazo = (atributo(b, kAXValueAttribute) as? NSNumber)?.doubleValue }
        return l
    }

    // MARK: tu puntero y tu app de enfrente (solo se LEEN: son la prueba de que no se tocaron)

    static var puntero: CGPoint { NSEvent.mouseLocation }
    static var frente: String { NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "" }
    static var frentePid: Int32 { NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0 }

    // MARK: un toque

    struct Pedido {
        var autorizacion: String
        var agente: String
        var pedido: PedidoAccion
        /// El destino que el portero autorizó (lo que decía el sistema al dar el OK).
        var destino: Destino
        var elemento: AXUIElement
        var presentacion: Presentacion
        var venia: Bool? = nil
        /// Lo que falta para los 700 ms entre dos toques (lo dice el portero).
        var esperar: TimeInterval = 0
        /// MF-5 · ensayo: todo igual (relectura, fantasma, bitácora) menos la llamada de accesibilidad.
        var ensayo = false
    }

    struct Resultado {
        var fase: FaseToque
        /// Lo que se le dice al socio y al agente: lo que pasó de verdad.
        var socio: String
        var agente: String
        var registro: RegistroToque
        var hecho: Bool { fase == .hizo || fase == .sinCambio }
    }

    /// Un toque, de principio a fin. Nunca levanta: siempre contesta con lo que pasó.
    static func hacer(_ q: Pedido, _ fin: @escaping (Resultado) -> Void) {
        guard let tipo = q.pedido.tipoConocido, tipo.deToque else {
            fin(resultado(q, .cancelo, "No es algo que esta mano haga.", puerta: "", codigo: 0, antes: Lectura(existe: false), despues: nil,
                          punteroAntes: puntero, frenteAntes: frente, restaurado: false, presentacion: q.presentacion))
            return
        }
        let punteroAntes = puntero, frenteAntes = frente
        var pres = q.presentacion
        // sin presentador no hay fantasma: se hace callado (y la bitácora lo dice)
        if pres.enVivo, intencion == nil { pres = Presentacion(modo: .segundoPlano, quien: "sin_presentador", forzadoPor: pres.forzadoPor, detras: pres.detras) }
        let barra = tipo == .desplazar && q.pedido.hasta == nil ? barraDe(q.elemento) : nil
        // 1 · justo antes: se vuelve a leer. Cambió el nombre, el rol o ya no está → no se toca
        let antes = leer(q.elemento, barra: barra)
        func termina(_ fase: FaseToque, _ texto: String, puerta: String = "", codigo: Int = 0, despues: Lectura? = nil, restaurado: Bool = false) {
            let r = resultado(q, fase, texto, puerta: puerta, codigo: codigo, antes: antes, despues: despues, punteroAntes: punteroAntes,
                              frenteAntes: frenteAntes, restaurado: restaurado, presentacion: pres)
            alEvento?(evento(q, tipo, fase, pres, r.socio))
            fin(r)
        }
        if let por = cambioDeIdentidad(q.destino, antes, tipo) { termina(.cancelo, "Lo cancelé: \(por)."); return }
        let aPunto = evento(q, tipo, .aPunto, pres, TextoToque.intencion(tipo, q.destino, pedido: q.pedido))
        alEvento?(aPunto)
        // 2 · en vivo: el fantasma enseña la intención; un freno (o el silencio) lo para
        func seguir() {
            DispatchQueue.main.asyncAfter(deadline: .now() + max(0, q.esperar)) {
                if parado { termina(.paro, "Lo paré antes de tocar."); return }
                // MF-2 · JUSTO antes de la puerta se vuelve a leer: en vivo el vuelo (y la pausa de «tu mouse encima») dura
                // segundos, y en ese rato una página puede cambiarle el letrero al mismo botón («Reproducir» → «Pagar»)
                let justo = leer(q.elemento, barra: barra)
                if let por = cambioDeIdentidad(q.destino, justo, tipo) { termina(.cancelo, "Lo cancelé: \(por)."); return }
                // MF-5 · en ensayo, aquí se queda: ni una puerta. La línea y la bitácora dicen lo que HABRÍA hecho
                if q.ensayo { termina(.ensayo, TextoToque.ensayo(tipo, q.destino, pedido: q.pedido)); return }
                // MF-3 · tu app de enfrente, anotada justo antes (si te cambias de app durante el vuelo, es la tuya nueva)
                let frenteJusto = frentePid
                tocar(q, tipo, barra: barra) { puerta, codigo, base in
                    // (si antes hubo que llevarlo a la vista, se compara contra lo leído DESPUÉS de moverlo: moverse no es «cambió»)
                    let de = base ?? justo
                    comprobar(q, tipo, antes: de, barra: barra, desde: Date()) { despues in
                        // 4 · la guardia del foco: si la tomó la app tocada o Compañero, tu app de enfrente vuelve a ser la tuya
                        let restaurado = guardarFoco(frenteJusto, objetivo: q.destino.pid)
                        let r = resultado(q, Cambio.entre(de, despues) == nil ? .sinCambio : .hizo, "", puerta: puerta, codigo: codigo, antes: de,
                                          despues: despues, punteroAntes: punteroAntes, frenteAntes: frenteAntes, restaurado: restaurado, presentacion: pres)
                        // (el evento final lleva el lugar de AHORA: si hubo que llevarlo a la vista, ya no es el de la ficha)
                        var e = evento(q, tipo, r.fase, pres, r.socio, ahoraDice: r.registro.cambio == "nombre" ? r.registro.etiquetaDespues : nil)
                        if let m = despues.marco { e.objetivo.marco = m }
                        alEvento?(e)
                        fin(r)
                    }
                }
            }
        }
        guard pres.enVivo, let presentar = intencion else { seguir(); return }
        var contesto = false
        presentar(aPunto) { si in
            DispatchQueue.main.async {
                guard !contesto else { return }
                contesto = true
                if si { seguir() } else { termina(.paro, "Lo paré antes de tocar.") }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + topeIntencion) {
            guard !contesto else { return }
            contesto = true
            termina(.paro, "No lo toqué: no pude enseñártelo a tiempo.")
        }
    }

    /// nil si el elemento sigue siendo el que se autorizó; si no, qué cambió.
    static func cambioDeIdentidad(_ d: Destino, _ l: Lectura, _ t: TipoAccion) -> String? {
        guard l.existe else { return "ese elemento ya no está" }
        if let r = d.rol, r != l.rol { return "cambió el elemento" }
        if (d.etiqueta ?? "") != (l.etiqueta ?? "") { return "cambió el botón (ahora dice «\(Texto.limpio(l.etiqueta ?? "", tope: 60) ?? "")»)" }
        if l.habilitado == false { return "ese elemento está apagado" }
        return nil
    }

    /// 3 · se pide UNA vez, por su puerta. → (la puerta usada, el código que devolvió el sistema)
    private static func tocar(_ q: Pedido, _ tipo: TipoAccion, barra: AXUIElement?, _ fin: @escaping (String, Int, Lectura?) -> Void) {
        var base: Lectura? = nil
        func listo(_ puerta: String, _ codigo: Int) { fin(puerta, codigo, base) }
        let el = q.elemento
        let tiene = acciones(el)
        AXUIElementSetMessagingTimeout(el, Float(GuardiaFoco.topeMenu))
        switch tipo {
        case .presionar, .elegir:
            // fuera de la vista: primero se lleva a la vista (misma ficha: «Bajo hasta «X» y lo aprieto»)
            if Visible.revisar(tipo, q.pedido, q.destino).bajaPrimero, tiene.contains("AXScrollToVisible") {
                _ = AXUIElementPerformAction(el, "AXScrollToVisible" as CFString)
                let hasta = Date().addingTimeInterval(0.3)
                while Date() < hasta { RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05)) }
                base = leer(el)
                if let por = cambioDeIdentidad(q.destino, base ?? Lectura(existe: false), tipo) { _ = por; listo("AXScrollToVisible", Int(AXError.invalidUIElement.rawValue)); return }
            }
            let puerta = tiene.contains(kAXPressAction) ? kAXPressAction : kAXPickAction
            guard GuardiaFoco.esMenu(rol: q.destino.rol) else {
                listo(puerta, Int(AXUIElementPerformAction(el, puerta as CFString).rawValue))
                return
            }
            // un menú puede quedarse esperando abierto: se pide fuera del hilo principal y con tope
            var contesto = false
            let caja = Caja(el)
            DispatchQueue.global(qos: .userInitiated).async {
                let c = Int(AXUIElementPerformAction(caja.el, puerta as CFString).rawValue)
                DispatchQueue.main.async { if !contesto { contesto = true; listo(puerta, c) } }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + GuardiaFoco.topeMenu) { if !contesto { contesto = true; listo(puerta, Int(AXError.cannotComplete.rawValue)) } }
        case .escribir:
            let texto = TextoToque.sinEnter(q.pedido.valor ?? "", rol: q.destino.rol)
            // en una página, sin el foco el campo dice «ok» y no escribe nada: primero el foco (no activa la app)
            if sePuedeCambiar(el, kAXFocusedAttribute) { _ = AXUIElementSetAttributeValue(el, kAXFocusedAttribute as CFString, kCFBooleanTrue) }
            let nuevo = q.pedido.agregar ? (cadena(el, kAXValueAttribute) ?? "") + texto : texto
            listo("AXValue", Int(AXUIElementSetAttributeValue(el, kAXValueAttribute as CFString, nuevo as CFString).rawValue))
        case .ajustar:
            let puerta = q.pedido.hacia == "abajo" ? kAXDecrementAction : kAXIncrementAction
            var c = 0
            for _ in 0..<min(max(q.pedido.pasos ?? 1, 1), 10) { c = Int(AXUIElementPerformAction(el, puerta as CFString).rawValue) }
            listo(puerta, c)
        case .desplazar:
            if q.pedido.hasta != nil {
                listo("AXScrollToVisible", Int(AXUIElementPerformAction(el, "AXScrollToVisible" as CFString).rawValue))
                return
            }
            guard let b = barra, let v = (atributo(b, kAXValueAttribute) as? NSNumber)?.doubleValue else { listo("AXScrollBar", Int(AXError.attributeUnsupported.rawValue)); return }
            let paso = pantalla(de: el)
            let a: Double
            switch q.pedido.hacia {
            case "arriba": a = max(0, v - paso)
            case "inicio": a = 0
            case "final": a = 1
            default: a = min(1, v + paso)
            }
            listo("AXScrollBar", Int(AXUIElementSetAttributeValue(b, kAXValueAttribute as CFString, NSNumber(value: a)).rawValue))
        default:
            listo("", Int(AXError.actionUnsupported.rawValue))
        }
    }

    /// Un elemento de accesibilidad que viaja a otro hilo (solo para pedirle una acción).
    private final class Caja: @unchecked Sendable {
        let el: AXUIElement
        init(_ e: AXUIElement) { el = e }
    }

    /// Cuánto es «una pantalla» en la barra (0…1): lo que se ve entre lo que hay. Sin saberlo, un sexto.
    static func pantalla(de el: AXUIElement) -> Double {
        var x: AXUIElement? = el
        var vueltas = 0
        while let e = x, vueltas < 60 {
            if cadena(e, kAXRoleAttribute) == "AXScrollArea", let alto = marco(e)?.height, alto > 0 {
                let dentro = hijos(e).compactMap { h -> CGFloat? in
                    guard let r = cadena(h, kAXRoleAttribute), r != "AXScrollBar" else { return nil }
                    return marco(h)?.height
                }.max() ?? 0
                if dentro > alto { return min(1, max(0.02, Double(alto * 0.9 / (dentro - alto)))) }
                break
            }
            x = padre(e)
            vueltas += 1
        }
        return 1.0 / 6
    }

    /// Se vuelve a LEER (sin volver a pedir) hasta ver un cambio o hasta el tope.
    private static func comprobar(_ q: Pedido, _ tipo: TipoAccion, antes: Lectura, barra: AXUIElement?, desde: Date, _ listo: @escaping (Lectura) -> Void) {
        let ahora = leer(q.elemento, barra: barra)
        // llevar algo a la vista: lo que cambia es dónde quedó
        if Cambio.entre(antes, ahora) != nil || Date().timeIntervalSince(desde) >= topeComprobar { listo(ahora); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + cadaLectura) { comprobar(q, tipo, antes: antes, barra: barra, desde: desde, listo) }
    }

    /// Si tu app de enfrente cambió POR el toque (se vino al frente la app tocada, o Compañero), se regresa; si te fuiste
    /// tú a otra app, no se toca (GuardiaDeFoco, la misma del carril de los modos). → si hubo que regresarla
    private static func guardarFoco(_ antes: Int32, objetivo: Int32) -> Bool {
        let ahora = frentePid
        guard GuardiaDeFoco.devolver(antes: antes, despues: ahora, nuestra: getpid(), objetivo: objetivo) else { return false }
        NSRunningApplication(processIdentifier: antes)?.activate(options: [])
        return true
    }

    private static func evento(_ q: Pedido, _ tipo: TipoAccion, _ fase: FaseToque, _ pres: Presentacion, _ texto: String,
                               ahoraDice: String? = nil) -> EventoToque {
        EventoToque(id: q.autorizacion, fase: fase, agente: q.agente, tipo: tipo, presentacion: pres, objetivo: q.destino, texto: texto,
                    ahoraDice: ahoraDice)
    }

    private static func resultado(_ q: Pedido, _ fase: FaseToque, _ texto: String, puerta: String, codigo: Int, antes: Lectura, despues: Lectura?,
                                  punteroAntes: CGPoint, frenteAntes: String, restaurado: Bool, presentacion: Presentacion) -> Resultado {
        let tipo = q.pedido.tipoConocido ?? .presionar
        let cambio = despues.flatMap { Cambio.entre(antes, $0) }
        var socio = texto, agente = texto
        if fase == .hizo || fase == .sinCambio {
            (socio, agente) = TextoToque.hecho(tipo, q.destino, pedido: q.pedido, cambio: cambio)
            if presentacion.detras { socio = "Detrás de tu ventana: " + socio.prefix(1).lowercased() + socio.dropFirst() }
            if restaurado { agente += " (Su app se puso al frente sola; el Compañero le regresó su ventana.)" }
        } else if fase == .ensayo {
            agente = texto + " Fue un ensayo: no se tocó nada de verdad. Díselo al socio en una frase."
        } else {
            agente = texto + " No lo repitas ni busques otro camino: díselo al socio en una frase."
        }
        let estado: String? = fase == .cancelo ? "cancelado" : (fase == .paro ? "parado" : (fase == .ensayo ? "ensayo" : nil))
        let reg = RegistroToque(autorizacion: q.autorizacion, tipo: tipo.rawValue, objetivo: q.destino, presentacion: presentacion, puerta: puerta,
                                codigo: codigo, comprobado: cambio != nil, cambio: cambio?.nombre, valorAntes: antes.valor, valorDespues: despues?.valor,
                                etiquetaDespues: despues?.etiqueta, punteroAntes: punteroAntes, punteroDespues: puntero, frenteAntes: frenteAntes,
                                frenteDespues: frente, focoRestaurado: restaurado, venia: q.venia, estado: estado)
        return Resultado(fase: fase, socio: socio, agente: agente, registro: reg)
    }
}
