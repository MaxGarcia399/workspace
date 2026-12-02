// Los recorridos guiados (29-nov · diseño decidido, sección 7): la herramienta `recorrido` de las manos.
//
// El agente explica cómo se hace algo en una app, en pasos. La app:
//   1. revisa la forma (Recorrido.leer) y busca cada lugar (Manos.ubicar: por número de leer_ventana o por texto). Si
//      algo no vale (un paso vacío, un lugar que no está, algo tapado), contesta con un error claro y no dibuja nada;
//   2. el monito se queda en su nido: el globo de cada paso le sale al nido (la burbuja: WSMRecorrido) y avanza solo con
//      su temporizador, que se pausa con el mouse encima o con «Pausa»;
//   3. en cada paso mide los marcos con la pantalla quieta: los mide, los vuelve a medir a los 320 ms y, si cambiaron,
//      espera otra vez (hasta 3); luego acomoda (LogicaRecorrido.swift · Acomodador) y la capa los pinta;
//   4. mientras el paso está a la vista, mira cada 250 ms: si su control se movió, sus marcas se apagan y lo vuelven a
//      medir con la pantalla quieta (y lo siguen); si desapareció (ya no está, otra ventana lo tapa, salió de la vista o,
//      si se tomó del texto de una foto, desplazaste), se oculta. Nunca apunta a un lugar viejo.
// Contesta al terminar o, a más tardar, a los 80 s (si sigue, se queda a la vista y lo controla el socio). Sin permisos,
// como senalar: solo enseña y nunca hace clic ni escribe.
import AppKit
import ApplicationServices

/// Un lugar que se sigue mientras su paso está a la vista.
enum Seguidor {
    /// un elemento de accesibilidad de la app `pid`: se lee su marco de ahora
    case ax(AXUIElement, pid: pid_t)
    /// una línea del texto de la última foto (tomada `cuando`): vale mientras su ventana siga donde estaba y no hayas
    /// desplazado nada desde la foto
    case foto(CGRect, ventana: CGWindowID, marcoVentana: CGRect, cuando: Date)
}

@MainActor
final class GuiaRecorrido {
    unowned let manos: Manos
    var monito: Monito { manos.monito }
    /// Lo más que vive un recorrido a la vista (si se queda en pausa): luego se apaga solo.
    static let vida: TimeInterval = 600

    private final class EnCurso {
        let id: String
        let pedido: RecorridoPedido
        let seguidores: [[Seguidor]]
        /// la ventana del turno (para saber si un control salió de su vista)
        let ventana: CGWindowID
        var color = "#ffffff"
        var paso = 0
        var pausa = false
        /// ya salió su globo (la burbuja avisó el primer paso)
        var vio = false
        /// cada paso (o cada vuelta de medir) lleva su número: lo de una vuelta vieja no pinta
        var vuelta = 0
        var visibles: [Recorrido.Visible] = []
        var medidas: [CGRect?] = []
        var zonas: [CGRect] = []
        var ocultas: [String] = []
        var contestar: ((Int, [String: Any]) -> Void)?
        var tope: Timer?
        var mira: Timer?
        var muere: Timer?

        init(id: String, pedido: RecorridoPedido, seguidores: [[Seguidor]], ventana: CGWindowID) {
            self.id = id
            self.pedido = pedido
            self.seguidores = seguidores
            self.ventana = ventana
        }

        func parar() {
            tope?.invalidate(); mira?.invalidate(); muere?.invalidate()
            tope = nil; mira = nil; muere = nil
            vuelta += 1
        }
    }
    private var e: EnCurso?

    init(manos: Manos) { self.manos = manos }

    var enCurso: Bool { e != nil }

    // MARK: empezar

    func empezar(_ args: [String: Any], quien: Llamador, _ fin: @escaping (Int, [String: Any]) -> Void) {
        let (p, error) = Recorrido.leer(args)
        guard let pedido = p else { fin(200, ["ok": false, "error": error ?? "Pedido inválido."]); return }
        // escondido, en una llamada o compartiendo la pantalla: no se dibuja nada encima (que lo explique en el chat)
        if let porque = Recorrido.callado(oculto: monito.bolitaOculta, silencio: monito.silencio()?.rawValue) {
            fin(200, ["ok": false, "error": porque])
            return
        }
        guard monito.manosListas else {
            fin(200, ["ok": false, "error": "El Compañero todavía no está listo: vuelve a intentarlo en un momento."])
            return
        }
        // vetados («no mirar»): no se busca nada en esa ventana (ni por texto: delataría si un texto está)
        if let v = monito.actuar?.noMirar() { fin(200, ["ok": false, "error": v]); return }
        // cada lugar, antes de dibujar nada: si uno no está, no se dibuja ninguno
        let app = manos.enfrente()
        var seguidores: [[Seguidor]] = []
        var faltan: [(Int, String)] = []
        for (i, paso) in pedido.pasos.enumerated() {
            var fila: [Seguidor] = []
            for m in paso.marcas {
                let (s, no) = manos.ubicar(m.lugar, app: app)
                if let no = no { fin(200, ["ok": false, "error": "Paso \(i + 1): " + no]); return }
                if let s = s { fila.append(s) } else { faltan.append((i + 1, m.lugar.dicho)) }
            }
            seguidores.append(fila)
        }
        if faltan.isEmpty {
            for (i, fila) in seguidores.enumerated() {
                for (j, s) in fila.enumerated() where GuiaRecorrido.marco(s) == nil {
                    faltan.append((i + 1, pedido.pasos[i].marcas[j].lugar.dicho))
                }
            }
        }
        if !faltan.isEmpty { fin(200, ["ok": false, "error": Recorrido.noEncontrados(faltan)]); return }
        // ¿se ve? (como senalar): ni tapado por otra ventana ni fuera de la vista de la suya
        let ventana = manos.objetivo?.ventana ?? 0
        for (i, fila) in seguidores.enumerated() {
            for s in fila {
                guard let r = GuiaRecorrido.marco(s) else { continue }
                let c = CGPoint(x: r.midX, y: r.midY)
                if case .ax(_, let pid) = s, pid != 0, let dueño = Manos.dueñoEn(c), dueño != pid {
                    let otra = NSRunningApplication(processIdentifier: dueño)?.localizedName ?? "otra ventana"
                    fin(200, ["ok": false, "error": "Lo del paso \(i + 1) está tapado por \(otra): dile que traiga \(app?.localizedName ?? "la ventana") al frente y vuelve a intentarlo. No dibujé nada."])
                    return
                }
                if ventana != 0, let m = Manos.marcoDeVentana(ventana), !m.insetBy(dx: -4, dy: -4).contains(c), c.y > 30 {
                    fin(200, ["ok": false, "error": "Lo del paso \(i + 1) quedó fuera de la vista de su ventana: dile que baje (o suba) un poco y vuelve a leer. No dibujé nada."])
                    return
                }
            }
        }
        // una cosa a la vez: otro recorrido se corta y, si el monito andaba volando a señalar, regresa
        cortar()
        monito.aterrizar?(.cortado)
        let id = UUID().uuidString
        let x = EnCurso(id: id, pedido: pedido, seguidores: seguidores, ventana: ventana)
        x.contestar = fin
        e = x
        let numeros = Recorrido.numeros(pedido.pasos)
        manos.anotar(["herramienta": "recorrido", "pasos": pedido.pasos.count, "marcas": numeros.joined().count,
                      "pid": quien.pid.map { Int($0) } ?? -1])
        let d: [String: Any] = ["id": id, "agente": monito.turno?.agente ?? "", "titulo": pedido.titulo, "seg": pedido.segundos,
                                "pasos": pedido.pasos.enumerated().map { ["texto": $0.element.texto, "nums": numeros[$0.offset]] as [String: Any] }]
        let js = "(function(d){return typeof WSMRecorrido!=='undefined'&&WSMRecorrido.empezar(d)==='ok'?WSMRecorrido.color():''})(\(Permisos.json(d)))"
        monito.web.evaluateJavaScript(js) { [weak self] r, _ in
            MainActor.assumeIsolated {
                guard let self = self, let x = self.e, x.id == id else { return }
                guard let c = r as? String, !c.isEmpty else {
                    self.fallo(x, "No pude enseñar el recorrido junto al monito (¿se está reabriendo?). Vuelve a intentarlo en un momento.")
                    return
                }
                x.color = c
                if !x.medidas.isEmpty { self.pintar(x) }
            }
        }
        x.tope = Timer.scheduledTimer(withTimeInterval: Recorrido.tope, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.alTope(id) }
        }
        x.muere = Timer.scheduledTimer(withTimeInterval: GuiaRecorrido.vida, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { if self?.e?.id == id { self?.cortar() } }
        }
    }

    // MARK: lo que dice el globo (la burbuja)

    func deLaBurbuja(_ d: [String: Any]) {
        guard let x = e, (d["id"] as? String) == x.id else { return }
        let i = min(max((d["i"] as? NSNumber)?.intValue ?? 0, 0), x.pedido.pasos.count - 1)
        switch (d["op"] as? String) ?? "" {
        case "recorrido_paso":
            x.vio = true
            irA(i)
        case "recorrido_pausa":
            x.pausa = (d["si"] as? Bool) == true
        case "recorrido_fin":
            // pasó por todos sus pasos, o el socio lo cerró con la ✕ de su globo (el globo ya se fue solo)
            terminar((d["motivo"] as? String) == "cerrado" ? .quitado(.cerrado) : .termino, paso: i, enLaBurbuja: false)
        default:
            break
        }
    }

    // MARK: medir con la pantalla quieta, acomodar y seguir

    private func irA(_ i: Int) {
        guard let x = e else { return }
        x.paso = i
        x.mira?.invalidate()
        x.mira = nil
        x.vuelta += 1
        x.visibles = Recorrido.visibles(x.pedido.pasos, paso: i)
        medirQuieta(x.vuelta, antes: medir(x), intento: 1)
    }

    /// Se mide, se vuelve a medir a los 320 ms y, si cambió, se espera otra vez (hasta `tope`: 3 al cambiar de paso, más
    /// si se está siguiendo a un control que se mueve). Luego se pinta y se sigue.
    private func medirQuieta(_ v: Int, antes: [CGRect?], intento: Int, tope: Int = Quieta.intentos) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Quieta.espera) { [weak self] in
            MainActor.assumeIsolated {
                guard let self = self, let x = self.e, x.vuelta == v else { return }
                let ahora = self.medir(x)
                if !Quieta.igual(antes, ahora) && intento < tope {
                    self.medirQuieta(v, antes: ahora, intento: intento + 1, tope: tope)
                    return
                }
                x.medidas = ahora
                x.zonas = self.monito.zonasEnPantalla()
                self.pintar(x)
                x.mira = Timer.scheduledTimer(withTimeInterval: Quieta.cada, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.mirar(v) }
                }
            }
        }
    }

    /// Mientras el paso está a la vista: si su control se movió, sus marcas se apagan y se vuelve a medir con la pantalla
    /// quieta (nunca se dibuja a medio desplazamiento); si desapareció, se oculta ya. Y si la burbuja cambió (se abrió su
    /// barra) o salió otra ventana del Compañero, se vuelve a acomodar para no taparla.
    private func mirar(_ v: Int) {
        guard let x = e, x.vuelta == v else { return }
        let ahora = medir(x), zonas = monito.zonasEnPantalla()
        switch Quieta.vistazo(antes: x.medidas, ahora: ahora, zonasIguales: zonas == x.zonas) {
        case .igual:
            return
        case .reacomodar:
            x.medidas = ahora
            x.zonas = zonas
            pintar(x)
        case .esperar:
            x.mira?.invalidate()
            x.mira = nil
            x.vuelta += 1
            monito.capa?.apagarRecorrido()
            medirQuieta(x.vuelta, antes: ahora, intento: 1, tope: Quieta.intentosSiguiendo)
        }
    }

    /// Salió (o se movió) una ventana del Compañero: si el paso ya está medido, se acomoda otra vez con lo de ahora; si se
    /// está midiendo, sus marcas se apagan hasta que acabe (lo pinta al acabar, ya con lo de ahora).
    func reacomodar() {
        guard let x = e else { return }
        let z = monito.zonasEnPantalla()
        guard z != x.zonas else { return }
        guard x.mira != nil else { monito.capa?.apagarRecorrido(); return }
        x.zonas = z
        pintar(x)
    }

    private func medir(_ x: EnCurso) -> [CGRect?] {
        x.visibles.map { v in GuiaRecorrido.visible(x.seguidores[v.paso][v.marca], ventana: x.ventana) }
    }

    /// El marco de ahora (global, arriba-izquierda), o nil si ya no está.
    static func marco(_ s: Seguidor) -> CGRect? {
        switch s {
        case .ax(let el, _):
            var pos: CFTypeRef?, tam: CFTypeRef?
            var p = CGPoint.zero, t = CGSize.zero
            guard AXUIElementCopyAttributeValue(el, kAXPositionAttribute as CFString, &pos) == .success,
                  AXUIElementCopyAttributeValue(el, kAXSizeAttribute as CFString, &tam) == .success,
                  let pv = pos, let tv = tam, CFGetTypeID(pv) == AXValueGetTypeID(), CFGetTypeID(tv) == AXValueGetTypeID(),
                  AXValueGetValue(pv as! AXValue, .cgPoint, &p), AXValueGetValue(tv as! AXValue, .cgSize, &t),
                  t.width >= 1, t.height >= 1 else { return nil }
            return CGRect(origin: p, size: t)
        case .foto(let r, let ventana, let antes, let cuando):
            guard !Desplazo.desde(cuando) else { return nil }            // desplazaste: el texto ya no está ahí
            guard ventana != 0 else { return r }
            guard let m = Manos.marcoDeVentana(ventana), abs(m.minX - antes.minX) <= 1, abs(m.minY - antes.minY) <= 1,
                  abs(m.width - antes.width) <= 1, abs(m.height - antes.height) <= 1 else { return nil }
            return r
        }
    }

    /// Lo que se ve de verdad: su marco, si ninguna otra ventana lo tapa y sigue dentro de la vista de la suya.
    static func visible(_ s: Seguidor, ventana: CGWindowID) -> CGRect? {
        guard let r = marco(s) else { return nil }
        let c = CGPoint(x: r.midX, y: r.midY)
        if case .ax(_, let pid) = s, pid != 0, let dueño = Manos.dueñoEn(c), dueño != pid { return nil }
        if ventana != 0, let m = Manos.marcoDeVentana(ventana), !m.insetBy(dx: -4, dy: -4).contains(c), c.y > 30 { return nil }
        return r
    }

    /// Lo que mide una etiqueta de ancho con su relleno (la misma letra que la capa: redonda, seminegra, 12).
    static func anchoEtiqueta(_ t: String) -> CGFloat {
        let base = NSFont.systemFont(ofSize: 12, weight: .semibold)
        let f = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 12) } ?? base
        return ceil((t as NSString).size(withAttributes: [.font: f]).width) + 20
    }

    /// Cada pantalla, con lo suyo: las marcas que se ven, su lienzo (la barra de menús y lo que ocupa la burbuja) y el
    /// acomodador. La flecha, solo si sus dos marcas están en la misma pantalla.
    private func pintar(_ x: EnCurso) {
        let pantallas = NSScreen.screens
        let frames = pantallas.map { $0.frame }
        let h0 = frames.first?.height ?? 0
        var porPantalla: [Int: [EntradaMarca]] = [:]
        var donde: [Int: Int] = [:]
        for (k, v) in x.visibles.enumerated() where k < x.medidas.count {
            let m = x.pedido.pasos[v.paso].marcas[v.marca]
            guard let r = x.medidas[k],
                  let i = Coordenadas.pantalla(de: CGPoint(x: r.midX, y: r.midY), pantallas: frames, altoPrincipal: h0) else {
                if !v.tenue { oculta(x, v) }
                continue
            }
            let et = v.tenue ? nil : m.etiqueta
            porPantalla[i, default: []].append(EntradaMarca(n: v.n, tipo: m.tipo, control: Coordenadas.local(r, pantalla: frames[i], altoPrincipal: h0),
                                                            tenue: v.tenue, etiqueta: et, ancho: et.map(GuiaRecorrido.anchoEtiqueta) ?? 0))
            donde[v.n] = i
        }
        let par = Recorrido.flecha(x.visibles)
        var dibujos: [Int: [String: Any]] = [:]
        for (i, entradas) in porPantalla {
            let sf = frames[i], lienzo = CGRect(origin: .zero, size: sf.size)
            let ocupados = x.zonas.map { Coordenadas.local($0, pantalla: sf, altoPrincipal: h0) }.filter { $0.intersects(lienzo) }
            let arriba = max(0, pantallas[i].frame.maxY - pantallas[i].visibleFrame.maxY)
            let flecha = par.flatMap { donde[$0.desde] == i && donde[$0.hasta] == i ? $0 : nil }
            let d = Acomodador.acomodar(entradas, flecha: flecha, en: Lienzo(pantalla: lienzo, arriba: arriba, ocupados: ocupados))
            for p in entradas where !p.tenue && !d.marcas.contains(where: { $0.n == p.n }) {
                if let v = x.visibles.first(where: { $0.n == p.n }) { oculta(x, v) }
            }
            dibujos[i] = d.json(color: x.color)
        }
        monito.capa?.pintarRecorrido(dibujos)
    }

    /// Lo que dejó de verse (para decírselo al agente al final): «Filas» (paso 3).
    private func oculta(_ x: EnCurso, _ v: Recorrido.Visible) {
        let m = x.pedido.pasos[v.paso].marcas[v.marca]
        let s = (m.etiqueta.map { Texto.cita($0) } ?? m.lugar.dicho) + " (paso \(v.paso + 1))"
        if !x.ocultas.contains(s) { x.ocultas.append(s) }
    }

    // MARK: terminar

    /// A los 80 s la herramienta contesta (el motor no espera más): si el globo salió, el recorrido sigue a la vista y lo
    /// controla el socio; si nunca salió, se dice y se quita.
    private func alTope(_ id: String) {
        guard let x = e, x.id == id else { return }
        guard x.vio else {
            fallo(x, "No pude enseñar el recorrido junto al monito (su globo no salió). Vuelve a intentarlo en un momento.")
            return
        }
        guard let c = x.contestar else { return }
        x.contestar = nil
        c(200, ["ok": true, "texto": Recorrido.alTerminar(.sigue(pausa: x.pausa), titulo: x.pedido.titulo, paso: x.paso,
                                                          de: x.pedido.pasos.count, ocultas: x.ocultas)])
    }

    private func terminar(_ f: FinRecorrido, paso: Int, enLaBurbuja: Bool) {
        guard let x = e else { return }
        e = nil
        x.parar()
        if enLaBurbuja { quitarGlobo(x.id) }
        monito.capa?.quitarRecorrido(sigueSinNada: { [weak self] in self?.e == nil })
        manos.anotar(["herramienta": "recorrido", "fin": f.clave, "paso": paso + 1, "ocultas": x.ocultas.count])
        if let c = x.contestar {
            x.contestar = nil
            c(200, ["ok": f.ok, "texto": Recorrido.alTerminar(f, titulo: x.pedido.titulo, paso: paso, de: x.pedido.pasos.count,
                                                              ocultas: x.ocultas)])
        }
    }

    private func fallo(_ x: EnCurso, _ porque: String) {
        guard e === x else { return }
        e = nil
        x.parar()
        quitarGlobo(x.id)
        monito.capa?.quitarRecorrido(sigueSinNada: { [weak self] in self?.e == nil })
        if let c = x.contestar { x.contestar = nil; c(200, ["ok": false, "error": porque]) }
    }

    private func quitarGlobo(_ id: String) {
        monito.web.evaluateJavaScript("typeof WSMRecorrido!=='undefined'&&WSMRecorrido.cortar(\(Permisos.json(["id": id])).id)",
                                      completionHandler: nil)
    }

    /// Otro señalar u otro recorrido (o la app que se cierra): se quita ya, con su globo y sus marcas.
    func cortar() {
        guard let x = e else { return }
        terminar(.cortado, paso: x.paso, enLaBurbuja: true)
    }

    /// Lo quitó el socio (✕ en su globo, «Parar todo»), escondió al Compañero o empezó una llamada: se quita ya, con su
    /// globo (si no se quitó él solo) y sus marcas, y si la herramienta no ha contestado se le dice al agente por qué.
    func quitar(_ por: QuitaRecorrido) {
        guard let x = e else { return }
        terminar(.quitado(por), paso: x.paso, enLaBurbuja: por != .cerrado)
    }
}

// MARK: lo que ocupa el Compañero en la pantalla (lo que las marcas nunca tapan)
extension Monito {
    /// Las zonas de clic de la burbuja (el nido, el globo del recorrido, la barra, las tarjetas) y el nido, más las otras
    /// ventanas del Compañero a la vista (la ficha de permiso y sus cabecitas, la ventana grande, la pizarra), en global
    /// (arriba-izquierda), con un poco de aire (ZonasCompanero).
    func zonasEnPantalla() -> [CGRect] {
        guard let panel = panel, let web = web else { return [] }
        let h0 = NSScreen.screens.first?.frame.height ?? 0, f = panel.frame
        var out = zonas.map { z in
            Coordenadas.aGlobal(CGRect(x: f.minX + web.frame.minX + z.minX, y: f.minY + web.frame.maxY - z.minY - z.height,
                                       width: z.width, height: z.height), altoPrincipal: h0)
        }
        out.append(Coordenadas.aGlobal(nidoActual, altoPrincipal: h0))
        var ventanas = bandeja?.marcosALaVista ?? []
        if let g = entregas?.ventana?.panel, g.isVisible { ventanas.append(g.frame) }
        if let p = manos?.pizarra.marco { ventanas.append(p) }
        return ZonasCompanero.juntar(burbuja: out, ventanas: ventanas, altoPrincipal: h0)
    }

    /// Una ventana del Compañero va a salir o salió (una ficha, sus cabecitas, la pizarra, la ventana grande): las marcas
    /// de un recorrido se reacomodan ya, sin esperar a su próxima mirada, para no quedar encima.
    func ventanasCambiaron() { manos?.guia.reacomodar() }
}
