// A2 · carril 3: los dos modos de Workspace Compañero cuando actúa con su propio cursor, la parte que se prueba suelta
// (sin AppKit): escritorio/mac/Pruebas/PruebasModos.swift, con Logica.swift, Seguridad.swift y LogicaBandeja.swift.
//
//   · «Callado» (en segundo plano: lo hace y deja UNA línea, «hice X», con «Míralo») y «Míralo» (en vivo: su cursor
//     fantasma vuela, dice qué va a apretar, toca y enseña el resultado). El trabajo y el permiso son los mismos: el
//     modo NO cambia si hay ficha (eso lo decide el portero) ni lo que se puede hacer.
//   · El modo lo eliges TÚ, en tres lugares (ModosElegidos): la píldora «Callado | Míralo» al llamar a tu agente (se
//     queda pegada por agente), el botón «Hazlo y lo veo» de una ficha (esa vez) y lo de fábrica, en la barra de menú.
//     El agente nunca lo elige: lo que mande como «modo» solo es una OFERTA (Oferta), que sale como botón en la ficha.
//   · Lo que se ve EN VIVO aunque hayas elegido callado (Escena): lo coral, escribir en un campo, el modo manejar
//     y la siguiente a un «no vi que cambiara nada». La primera vez en un sitio ya no lo fuerza (su ficha la pone el
//     portero). Una llamada o compartir la pantalla le gana a TODO: callado, sin fantasma ni capa.
//   · La ficha «a punto de tocar» (TextoFicha.deTocar) y el aviso «hice X» (TextoFicha.hizo): los arma la app con la
//     identidad que da el sistema (rol, nombre, dónde: IdentidadObjetivo). Nunca con texto del agente.
//   · La repetición «Míralo» (Repeticiones): guarda DÓNDE fue y QUÉ SE VIO; no guarda ningún pedido, así que no puede
//     volver a hacerlo: solo vuelve a pintar el fantasma.
//   · Los frenos: «tu mouse encima» con margen de gracia (FrenoMouse), Esc Esc consumido (EscConsumido, Tomas), el
//     guardia del foco (GuardiaDeFoco) y el interruptor general (Interruptor).
import CoreGraphics
import Foundation

// MARK: elegir el modo (tres lugares; el agente nunca)

/// Los dos modos como los ves.
enum ModoVisto {
    static let visibles: [Modo] = [.segundoPlano, .aLaVista]

    static func nombre(_ m: Modo) -> String {
        switch m {
        case .aLaVista: return "Míralo"
        default: return "Callado"
        }
    }

    /// Una frase, para la ayuda de la píldora y el menú.
    static func ayuda(_ m: Modo) -> String {
        switch m {
        case .aLaVista: return "Lo ves pasar: su cursor vuela y te dice qué va a apretar. Tu mouse sigue siendo tuyo."
        default: return "Lo hace sin interrumpirte y te deja una línea con lo que hizo."
        }
    }
}

struct ModosElegidos: Equatable {
    /// El de la barra de menú: vale para el agente que no tiene su píldora elegida.
    var deFabrica: Modo = .segundoPlano
    /// La píldora «Callado | Míralo»: se queda pegada por agente.
    var porAgente: [String: Modo] = [:]
    // («Puede tocar y desplazar» NO vive aquí: tiene UN dueño, el permiso por agente del portero (Portero.puedeTocar, en
    //  ajustes.json). Un modos.json viejo con «puede_tocar» se lee sin hacerle caso: no hay un segundo interruptor.)

    func de(_ agente: String) -> Modo { porAgente[agente] ?? deFabrica }

    /// El modo de UNA acción: el botón de su ficha (esa vez) > la píldora del agente > lo de fábrica. Lo que diga el
    /// agente no entra aquí (ver Oferta).
    func resolver(agente: String, enLaFicha: Modo?) -> Modo {
        if let m = enLaFicha, ModoVisto.visibles.contains(m) { return m }
        return de(agente)
    }

    /// → false si ese modo no se elige aquí («con tu cursor» y «enséñame» no son de la píldora).
    @discardableResult
    mutating func elegir(_ m: Modo, agente: String) -> Bool {
        guard ModoVisto.visibles.contains(m), !agente.isEmpty else { return false }
        porAgente[agente] = m
        return true
    }

    func json() -> [String: Any] {
        ["version": 1, "de_fabrica": deFabrica.rawValue, "agentes": porAgente.mapValues { $0.rawValue }]
    }

    static func deJSON(_ o: [String: Any]) -> ModosElegidos {
        var m = ModosElegidos()
        if let f = (o["de_fabrica"] as? String).flatMap(Modo.init(rawValue:)), ModoVisto.visibles.contains(f) { m.deFabrica = f }
        for (k, v) in (o["agentes"] as? [String: String]) ?? [:] where !k.isEmpty {
            if let x = Modo(rawValue: v), ModoVisto.visibles.contains(x) { m.porAgente[k] = x }
        }
        return m
    }
}

/// Lo que el agente mande como «modo» no decide nada: si pide verlo (o son tres pasos o más), la ficha OFRECE «Hazlo y
/// lo veo». Pedir «callado» no le da nada: las fichas salen igual.
enum Oferta {
    static let pasosQueSeOfrecen = 3

    static func verlo(modoDelAgente: String?, pasos: Int) -> Bool {
        if let m = modoDelAgente, m == Modo.aLaVista.rawValue || m == "en_vivo" { return true }
        return pasos >= pasosQueSeOfrecen
    }
}

/// «Puede tocar y desplazar»: su ÚNICO dueño es el permiso por agente del portero. Aquí solo el texto: apagado para
/// ese agente, no toca ni desplaza (sigue señalando).
enum Interruptor {
    static let titulo = "Puede tocar y desplazar"

    static func motivo(puede: Bool) -> String? {
        puede ? nil : "El socio apagó «\(titulo)» para este agente en el menú de Compañero: no lo hago. Enséñale dónde con senalar()."
    }
}

// MARK: cómo se ve una acción

enum MotivoEnVivo: String, CaseIterable {
    case coral, escribir, manejar, sinCambio

    var frase: String {
        switch self {
        case .coral: return "no se deshace o sale de tu compu"
        case .escribir: return "para que veas dónde queda el texto"
        case .manejar: return "está manejando"
        case .sinCambio: return "la anterior no cambió nada"
        }
    }
}

enum MotivoSilencio: String, CaseIterable {
    case llamada, compartiendo
}

enum MotivoCallado: String, CaseIterable {
    case llamada, compartiendo, detras

    var frase: String {
        switch self {
        case .llamada: return "callado: estás en una llamada"
        case .compartiendo: return "callado: estás compartiendo tu pantalla"
        case .detras: return "detrás de tu ventana"
        }
    }
}

/// Lo que se sabe al presentar una acción. `primeraVezEnSitio` está para que conste que NO fuerza nada (delta 4).
struct Momento: Equatable {
    var coral = false
    var escribe = false
    var manejando = false
    var antesNoCambio = false
    var primeraVezEnSitio = false
    /// La ventana del elemento se ve (no está tapada ni en otro escritorio).
    var ventanaVisible = true
    var silencio: MotivoSilencio? = nil
}

enum ComoSeVe: Equatable {
    /// Con su cursor fantasma. Con motivo: salió en vivo aunque habías elegido callado.
    case enVivo(MotivoEnVivo?)
    /// Sin fantasma ni capa. Con motivo: iba en vivo y no se pudo (una llamada, la ventana tapada).
    case callado(MotivoCallado?)

    var conFantasma: Bool { if case .enVivo = self { return true } else { return false } }
}

/// (Al juntar con el portero de A2: su `Presentar.decidir` hace esta misma cuenta y viaja en `EventoToque.presentacion`;
/// esta se queda para armar la ficha y para lo que este carril presenta solo. CONTRATO_A2.md §3.)
enum Escena {
    /// Una función de PRESENTACIÓN: no cambia si hay ficha ni lo que se hace (eso es del portero).
    static func decidir(elegido: Modo, _ m: Momento) -> ComoSeVe {
        // una llamada o compartir la pantalla le gana a todo, también a lo forzado
        if let s = m.silencio { return .callado(s == .llamada ? .llamada : .compartiendo) }
        let forzado: MotivoEnVivo? = m.coral ? .coral : (m.escribe ? .escribir : (m.manejando ? .manejar : (m.antesNoCambio ? .sinCambio : nil)))
        let enVivo = forzado != nil || elegido == .aLaVista
        guard enVivo else { return .callado(nil) }
        // tapada o en otro escritorio: no vuela a donde no se ve nada, y no se trae al frente
        if !m.ventanaVisible { return .callado(.detras) }
        return .enVivo(elegido == .aLaVista ? nil : forzado)
    }
}

/// Las señales de que estás en una llamada o compartiendo (las lee FrenosApp.swift; aquí solo se decide).
struct Senales: Equatable {
    var micro = false
    var camara = false
    /// El micrófono lo está usando Compañero (le estás dictando): eso no es una llamada.
    var nuestroMicro = false
    var compartiendo = false
    /// No se pudo preguntar al sistema: callado (no se adivina que no).
    var noSeSabe = false
}

enum Silencio {
    static func de(_ s: Senales) -> MotivoSilencio? {
        if s.compartiendo { return .compartiendo }
        if s.camara || (s.micro && !s.nuestroMicro) || s.noSeSabe { return .llamada }
        return nil
    }
}

// MARK: la identidad del objetivo (del sistema) y los verbos (de la app)

/// Lo que se va a tocar, con lo que dice el sistema por accesibilidad. Nada de aquí lo escribe el agente.
struct IdentidadObjetivo: Equatable {
    var nombre: String
    var rol: String
    var app: String
    var sitio: String? = nil
    var ventana: String? = nil

    static let topeNombre = 80

    static func de(_ d: Destino) -> IdentidadObjetivo {
        IdentidadObjetivo(nombre: Texto.limpio(d.etiqueta, tope: topeNombre) ?? "(sin nombre)",
                          rol: d.rol == nil ? "elemento" : Recorte.rolSimple(d.rol ?? "", subrol: d.subrol),
                          app: Texto.limpio(d.app, tope: 40) ?? (d.bundle.isEmpty ? "tu Mac" : d.bundle),
                          sitio: d.sitio, ventana: Texto.limpio(d.ventana, tope: 70))
    }

    /// «Safari · youtube.com»
    var donde: String { app + (sitio.map { " · " + $0 } ?? "") }
    /// ««Pausa (k)» · Safari · youtube.com»
    var corta: String { "«" + nombre + "» · " + donde }
    /// «un botón», «una casilla» (con el catálogo del portero).
    var unRol: String {
        let a = ArmarTarjeta.articulo[rol] ?? "el " + rol
        if a.hasPrefix("la ") { return "una " + a.dropFirst(3) }
        if a.hasPrefix("el ") { return "un " + a.dropFirst(3) }
        return "un " + rol
    }
}

extension IdentidadFicha {
    /// Sus renglones en la ficha: dónde está y en qué ventana.
    var enDonde: String { "En: " + donde }
    var enVentana: String? { ventana.map { "Ventana: «" + $0 + "»" } }
    var renglones: [String] { ["«" + nombre + "» · " + rol, enDonde] + (enVentana.map { [$0] } ?? []) }
}

/// Lo que la mano nueva hace (los tipos del portero para tocar), con sus verbos: catálogo fijo de la app.
enum TipoTocar: String, CaseIterable {
    case presionar, elegir, escribir, desplazar, ajustar

    /// «quiere …»
    func quiere(_ o: IdentidadObjetivo) -> String {
        switch self {
        case .presionar: return "apretar " + o.unRol
        case .elegir: return "elegir " + o.unRol
        case .escribir: return "escribir en " + o.unRol
        case .desplazar: return "desplazar la página"
        case .ajustar: return "ajustar " + o.unRol
        }
    }

    /// «Luna …» (ya pasó)
    func hizo(_ o: IdentidadObjetivo) -> String {
        switch self {
        case .presionar: return "apretó " + o.unRol
        case .elegir: return "eligió " + o.unRol
        case .escribir: return "escribió en " + o.unRol
        case .desplazar: return "desplazó la página"
        case .ajustar: return "ajustó " + o.unRol
        }
    }

    /// La etiqueta del fantasma antes de tocar: «voy a apretar: Reproducir».
    var voyA: String {
        switch self {
        case .presionar: return "voy a apretar"
        case .elegir: return "voy a elegir"
        case .escribir: return "voy a escribir en"
        case .desplazar: return "voy a desplazar"
        case .ajustar: return "voy a ajustar"
        }
    }

    /// La de la repetición: «aquí apretó».
    var pasado: String {
        switch self {
        case .presionar: return "apretó"
        case .elegir: return "eligió"
        case .escribir: return "escribió en"
        case .desplazar: return "desplazó"
        case .ajustar: return "ajustó"
        }
    }

    /// «Luna lo apretó; no vi que cambiara nada»
    var loHizo: String {
        switch self {
        case .presionar: return "lo apretó"
        case .elegir: return "lo eligió"
        case .escribir: return "escribió"
        case .desplazar: return "desplazó"
        case .ajustar: return "lo ajustó"
        }
    }
}

/// Lo que pasó de verdad (lo dice la mano: lo que comprobó, no lo que intentó).
enum ResultadoToque: Equatable {
    case cambio(ahoraDice: String?)
    case sinCambio
    case fallo(String)
    /// MF-5 · en ensayo: no se tocó nada (la frase de la mano dice lo que habría hecho). No es un fallo: «Míralo» enseña dónde.
    case ensayo(String)

    var bien: Bool { if case .fallo = self { return false } else { return true } }
}

/// Qué quiere decir cada botón de la ficha de tocar.
enum RespuestaTocar {
    static func aprueba(_ boton: String) -> Bool { boton == "hazlo" || boton == "a_la_vista" }
    /// El modo que ese botón pide para ESA vez (nil: lo que tengas elegido).
    static func modo(boton: String) -> Modo? { boton == "a_la_vista" ? .aLaVista : nil }
}

extension TextoFicha {
    /// La ficha «a punto de tocar». Título: catálogo de la app. Identidad: del sistema (rol, nombre, dónde). `texto`: lo
    /// que escribiría (lo único que viene del agente), ENTERO y como dato. El tono lo trae el portero.
    static func deTocar(id: String, tipo: TipoTocar, objetivo o: IdentidadObjetivo, tono: TonoBandeja, agente: String, nombre: String,
                        color: String, elegido: Modo, momento: Momento, ofreceVerlo: Bool, texto: String? = nil, leyo: String? = nil,
                        casilla: String? = nil, deshacer: String = "", ahora: Date) -> FichaBandeja {
        let n = nombreLimpio(nombre, agente)
        let coral = tono == .coral
        var m = momento
        m.coral = m.coral || coral
        m.escribe = m.escribe || tipo == .escribir
        let como = Escena.decidir(elegido: elegido, m)
        var b = FichaBandeja(id: "p:" + id, origen: .portero, tono: coral ? .coral : .ambar, agente: agente, nombre: n, color: color,
                             titulo: "\(n) quiere \(tipo.quiere(o))",
                             principal: BotonFicha(id: "hazlo", titulo: "Sí"), llego: ahora)
        b.identidad = IdentidadFicha(nombre: o.nombre, rol: o.rol, donde: o.donde, ventana: o.ventana)
        var lineas = b.identidad?.renglones ?? []
        if let t = texto { lineas.append("Texto: «" + t + "»"); b.partes = [ParteFicha(etiqueta: "Texto", valor: t)] }
        b.detalle = lineas.joined(separator: "\n")
        b.detalleTipo = "texto"
        b.sitio = o.sitio
        b.leyo = leyo
        // «Hazlo y lo veo»: solo si iba a ir callado POR TU ELECCIÓN y verlo se puede (ni llamada, ni tapada, ni coral)
        if ofreceVerlo, como == .callado(nil), Escena.decidir(elegido: .aLaVista, m).conFantasma { b.tercero = BotonFicha(id: "a_la_vista", titulo: "Hazlo y lo veo") }
        if !coral, let c = casilla { b.casilla = c }
        b.armaMs = Tarjeta.armaMs
        var pie: [String] = []
        switch como {
        case .enVivo(let por): pie.append("Lo vas a ver" + (por.map { ": " + $0.frase } ?? ""))
        case .callado(let por): if let p = por { pie.append(p == .detras ? "Lo hago detrás de tu ventana" : "Lo hago " + p.frase) }
        }
        pie.append("Tu mouse no se mueve")
        if !deshacer.isEmpty { pie.append(deshacer) }
        b.pie = pie.joined(separator: " · ")
        return b
    }

    /// El aviso «hice X»: UNA línea junto a tu Compañero (menta; se va sola). Dice lo que se comprobó. `paso` (n, de):
    /// varios pasos son la MISMA ficha, que se va actualizando.
    static func hizo(id: String, tipo: TipoTocar, objetivo o: IdentidadObjetivo, resultado: ResultadoToque, como: ComoSeVe, agente: String,
                     nombre: String, color: String, paso: (Int, Int)? = nil, deshacer: String? = nil, ahora: Date) -> FichaBandeja {
        let n = nombreLimpio(nombre, agente)
        var titulo: String
        switch resultado {
        case .cambio: titulo = "\(n) \(tipo.hizo(o))"
        case .sinCambio: titulo = "\(n) \(tipo.loHizo); no vi que cambiara nada"
        case .fallo: titulo = "\(n) no pudo \(tipo.quiere(o))"
        case .ensayo: titulo = "\(n) lo ensayó: no tocó nada"
        }
        if let (i, de) = paso, i < de, resultado.bien { titulo = "\(n) va en \(i) de \(de)" }
        // «Míralo» solo donde hay algo que repetir y no lo viste ya en vivo
        let repetible = resultado.bien && !como.conFantasma
        var b = FichaBandeja(id: "h:" + id, origen: .aviso, tono: .menta, estado: .hecha, agente: agente, nombre: n, color: color,
                             titulo: titulo, principal: repetible ? BotonFicha(id: "miralo", titulo: "Míralo") : BotonFicha(id: "cerrar", titulo: "Cerrar"),
                             llego: ahora)
        var d = o.corta
        if case .cambio(let dice) = resultado, let x = Texto.limpio(dice, tope: IdentidadObjetivo.topeNombre) { d += " · ahora dice «" + x + "»" }
        if case .fallo(let por) = resultado, let x = Texto.limpio(por, tope: 120) { d += " · " + x }
        if case .ensayo(let habria) = resultado, let x = Texto.limpio(habria, tope: 160) { d += " · " + x }
        if case .callado(let por) = como, let p = por { d += " · " + p.frase }
        b.detalle = d
        b.detalleTipo = "texto"
        if let x = deshacer, resultado.bien { b.segundo = BotonFicha(id: "deshacer", titulo: x) }
        b.conNo = repetible || b.segundo != nil
        b.noTitulo = "Listo"
        b.armaMs = 0
        return b
    }
}

// MARK: el fantasma y su repetición

/// Un paso del cursor fantasma, para la capa (senalar.js): dónde, qué dice y si es una repetición.
struct PasoFantasma: Equatable {
    /// Global, puntos, arriba-izquierda (como los marcos de accesibilidad).
    var marco: CGRect
    var verbo: String
    var nombre: String
    var n = 1
    var de = 1
    var repeticion = false

    func json(pantalla: CGRect, altoPrincipal: CGFloat) -> [String: Any] {
        let l = Coordenadas.local(marco, pantalla: pantalla, altoPrincipal: altoPrincipal)
        return ["x": l.minX, "y": l.minY, "w": l.width, "h": l.height, "verbo": verbo, "nombre": nombre, "n": n, "de": de,
                "repeticion": repeticion]
    }
}

/// Lo que se vio de una acción ya hecha: DÓNDE fue y con qué palabras. No guarda el pedido, ni su autorización, ni el
/// elemento: con esto no se puede volver a hacer nada, solo volver a pintarlo.
struct HechoVisto: Equatable {
    var id: String
    var marco: CGRect
    /// «apretó» (TipoTocar.pasado)
    var verbo: String
    var nombre: String
    var agente: String
    var cuando: Date

    func paso(repeticion: Bool, pantalla: CGRect, altoPrincipal: CGFloat) -> [String: Any] {
        PasoFantasma(marco: marco, verbo: repeticion ? "Repetición · aquí " + verbo : verbo, nombre: nombre, repeticion: repeticion)
            .json(pantalla: pantalla, altoPrincipal: altoPrincipal)
    }
}

struct Repeticiones {
    /// Lo más que se guarda, y cuánto dura (después, lo que había en pantalla ya es otra cosa).
    static let tope = 20
    static let dura: TimeInterval = 600

    private var vistos: [HechoVisto] = []
    var cuantas: Int { vistos.count }

    mutating func guardar(_ h: HechoVisto) {
        vistos.removeAll { $0.id == h.id }
        vistos.append(h)
        if vistos.count > Repeticiones.tope { vistos.removeFirst(vistos.count - Repeticiones.tope) }
    }

    /// Para repetirla (las veces que quieras, mientras dure). No la gasta.
    func tomar(_ id: String, ahora: Date) -> HechoVisto? {
        vistos.first { $0.id == id && ahora.timeIntervalSince($0.cuando) <= Repeticiones.dura }
    }

    mutating func limpiar(ahora: Date) { vistos.removeAll { ahora.timeIntervalSince($0.cuando) > Repeticiones.dura } }
}

// MARK: los frenos

/// «Tu mouse encima»: si tu puntero ENTRA al elemento (o a 40 pt del fantasma) y se queda, o haces clic en esa ventana,
/// se pausa: «Pausé: estás aquí. ¿Sigo?». Con margen de gracia (delta 5; el bug de HeyClicky era que salir del botón de
/// aprobar cancelaba): lo que hiciste al aprobar no cuenta, pasar de largo no pausa y moverte nunca cancela.
struct FrenoMouse {
    /// Qué tan cerca del fantasma cuenta.
    static let cerca: CGFloat = 40
    /// Tras tu «Hazlo», este rato nada pausa (tu mano todavía viene del botón).
    static let gracia: TimeInterval = 0.6
    /// Hay que quedarse este rato dentro para que pause (pasar de largo no cuenta).
    static let quieto: TimeInterval = 0.25
    /// Pausado sin que contestes: no se hace (y se dice).
    static let espera: TimeInterval = 20
    static let texto = "Pausé: estás aquí. ¿Sigo?"

    enum Estado: Equatable { case libre, pausado, vencido }

    let zona: CGRect
    var fantasma: CGPoint?
    let empezo: Date
    private(set) var estado = Estado.libre
    /// Tu puntero ya estaba en la zona al empezar (o al decir «Sigo»): no cuenta hasta que salga.
    private var yaEstaba: Bool
    private var entro: Date?
    private var pausadoDesde: Date?
    private var botonAntes = false

    init(zona: CGRect, fantasma: CGPoint?, puntero: CGPoint, ahora: Date) {
        self.zona = zona
        self.fantasma = fantasma
        empezo = ahora
        yaEstaba = false
        yaEstaba = dentro(puntero)
    }

    func dentro(_ p: CGPoint) -> Bool {
        if zona.insetBy(dx: -4, dy: -4).contains(p) { return true }
        if let f = fantasma { let dx = p.x - f.x, dy = p.y - f.y; return dx * dx + dy * dy <= FrenoMouse.cerca * FrenoMouse.cerca }
        return false
    }

    /// Cada cuadro del reloj (la app PREGUNTA dónde está el puntero y si hay un botón apretado; no escucha eventos).
    /// `clic`: hay un botón del mouse apretado · `enVentana`: el puntero está sobre la ventana del elemento.
    @discardableResult
    mutating func tic(puntero p: CGPoint, ahora: Date, clic: Bool = false, enVentana: Bool = false) -> Estado {
        let botonNuevo = clic && !botonAntes
        botonAntes = clic
        switch estado {
        case .vencido:
            return estado
        case .pausado:
            if let d = pausadoDesde, ahora.timeIntervalSince(d) >= FrenoMouse.espera { estado = .vencido }
            return estado
        case .libre:
            break
        }
        if ahora.timeIntervalSince(empezo) < FrenoMouse.gracia { return estado }
        if botonNuevo && enVentana { return pausar(ahora) }
        let d = dentro(p)
        if yaEstaba {
            if !d { yaEstaba = false }
            return estado
        }
        guard d else { entro = nil; return estado }
        guard let e = entro else { entro = ahora; return estado }
        if ahora.timeIntervalSince(e) >= FrenoMouse.quieto { return pausar(ahora) }
        return estado
    }

    private mutating func pausar(_ ahora: Date) -> Estado {
        estado = .pausado
        pausadoDesde = ahora
        entro = nil
        return estado
    }

    /// «Sigo»: sigue. Si tu puntero sigue encima, ya no vuelve a pausar hasta que salga.
    mutating func seguir(ahora: Date) {
        guard estado == .pausado else { return }
        estado = .libre
        pausadoDesde = nil
        entro = nil
        yaEstaba = true
    }
}

/// Esc Esc se CONSUME (delta 6): es un atajo global de Carbon (RegisterEventHotKey), que el sistema entrega solo a
/// Compañero, y su manejador contesta «lo atendí» (noErr): la tecla nunca llega a la app de abajo. Un monitor global de
/// NSEvent no sirve para esto (ve la tecla pero no la detiene). Solo está tomado mientras algo se hace.
enum EscConsumido {
    enum Respuesta: Equatable { case consumido, sigue }
    static let soloMientrasActua = true

    /// Lo que contesta el manejador de atajos por su número (1 = ⌥ Espacio, 2 = Esc), al apretar y al soltar.
    static func respuesta(numero: Int, soltado: Bool) -> Respuesta { .consumido }
}

/// Quién tiene tomado el Esc: se arma con el primero y se suelta cuando ya NADIE lo necesita (la mano y el fantasma
/// pueden ir a destiempo).
struct Tomas: Equatable {
    private(set) var quienes: Set<String> = []
    var alguien: Bool { !quienes.isEmpty }

    /// → true si hay que armarlo (era el primero).
    mutating func tomar(_ q: String) -> Bool {
        let primero = quienes.isEmpty
        quienes.insert(q)
        return primero
    }

    /// → true si hay que soltarlo (era el último).
    mutating func soltar(_ q: String) -> Bool {
        guard quienes.remove(q) != nil else { return false }
        return quienes.isEmpty
    }

    mutating func soltarTodo() { quienes = [] }
}

// (El guardia del foco, GuardiaDeFoco, vive en Seguridad.swift: es UNO para la mano y para este carril.)
