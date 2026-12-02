// Los recorridos guiados (29-nov · diseño decidido, sección 7): el agente explica cómo se hace algo en una app, en pasos.
// El monito se queda en su nido; el mensaje de cada paso es un globo que le sale al nido (la burbuja:
// escritorio/web/src/25_recorrido.js) y las marcas las pinta la capa de la pantalla (escritorio/web/manos/senalar.js ·
// WSS.recorrido). Aquí, lo puro (sin AppKit; se prueba suelto: mac/Pruebas/PruebasRecorrido.swift):
//   · Recorrido.leer: la forma del pedido (1 a 6 pasos, 1 o 2 marcas por paso, 5 a 12 s por paso; nunca coordenadas ni
//     colores) y sus errores en una frase;
//   · el historial: los números siguen de paso en paso; máximo 3 marcas a la vista y las del paso anterior, tenues; la
//     flecha va entre las dos marcas del paso o de la del paso anterior a la de ahora;
//   · el acomodador, con las 10 reglas de Companero_Bocetos_v6: un orden fijo (marcas → números → etiquetas → flecha),
//     cada pieza en el primero de sus lugares que esté libre, nada tapa una marca ni el globo del nido, tamaños fijos
//     (trazo 2.5, número 24, punta 8), etiquetas de hasta 24 letras y una flecha de borde a borde, con su curva suave
//     fija, de hasta 360 y sin cruces. Misma entrada, mismo dibujo;
//   · la pantalla quieta: se mide, se vuelve a medir a los 320 ms y, si cambió, se reacomoda; mientras el paso está a
//     la vista, si su control se mueve, sus marcas se apagan hasta que la pantalla quede quieta (Quieta.vistazo).
// Todo en puntos de UNA pantalla (arriba-izquierda), como los pinta su capa.
import CoreGraphics
import Foundation

// MARK: lo que pide el agente

enum TipoMarca: String, CaseIterable {
    case anillo, area, circulo, subrayado

    /// Lo que la marca se separa de su control (el subrayado va pegado abajo).
    var holgura: CGFloat {
        switch self {
        case .anillo: return 5
        case .area: return 3
        case .circulo: return 7
        case .subrayado: return 0
        }
    }

    /// La caja de la marca alrededor de su control (el subrayado: una raya de 4 bajo el texto).
    func caja(_ c: CGRect) -> CGRect {
        self == .subrayado ? CGRect(x: c.minX, y: c.maxY - 1, width: c.width, height: 4) : c.insetBy(dx: -holgura, dy: -holgura)
    }
}

/// Dónde está lo que se marca: el número de leer_ventana o el texto que dice (lo busca la app). Nunca un punto.
enum LugarMarca: Equatable {
    case numero(Int)
    case texto(String)

    /// Cómo se nombra en una frase para el agente: «Insertar» o el 14.
    var dicho: String {
        switch self {
        case .numero(let n): return "el \(n)"
        case .texto(let t): return Texto.cita(t)
        }
    }
}

struct MarcaPedida: Equatable {
    var lugar: LugarMarca
    var tipo: TipoMarca
    var etiqueta: String?
}

struct PasoGuiado: Equatable {
    var texto: String
    var marcas: [MarcaPedida]
}

struct RecorridoPedido: Equatable {
    var titulo: String
    var pasos: [PasoGuiado]
    var segundos: Int
}

/// La flecha de un paso: de la marca `desde` a la marca `hasta` (por su número).
struct ParFlecha: Equatable {
    var desde: Int
    var hasta: Int
}

/// Por qué se quitó un recorrido a medias, si no fue otra herramienta: el socio (✕ en su globo o «Parar todo»), que
/// escondió al Compañero o que empezó una llamada (o a compartir su pantalla: los mismos nombres que MotivoSilencio).
enum QuitaRecorrido: String, Equatable {
    case cerrado, parar, escondido, llamada, compartiendo
}

/// Cómo terminó un recorrido (lo que la herramienta le dice al agente).
enum FinRecorrido: Equatable {
    case termino                 // pasó por todos sus pasos (solo o con «Sigue»)
    case sigue(pausa: Bool)      // el tope: sigue a la vista y lo controla el socio
    case cortado                 // otro señalar u otro recorrido lo interrumpió
    case quitado(QuitaRecorrido) // lo quitó el socio, escondió al Compañero o empezó una llamada

    /// ¿Salió como debía? (lo enseñó; cerrarlo el socio también cuenta)
    var ok: Bool {
        switch self {
        case .termino, .sigue, .quitado(.cerrado): return true
        default: return false
        }
    }

    /// Para la bitácora.
    var clave: String {
        switch self {
        case .termino: return "termino"
        case .sigue: return "sigue"
        case .cortado: return "cortado"
        case .quitado(let q): return q.rawValue
        }
    }
}

enum Recorrido {
    static let maxPasos = 6
    static let maxMarcas = 2
    /// máximo 3 marcas a la vista (las del paso anterior, tenues)
    static let maxVista = 3
    static let segundos = (minimo: 5, maximo: 12, deFabrica: 7)
    /// el texto de un paso cabe en los 4 renglones del globo
    static let topeTexto = 180
    static let topeEtiqueta = 24
    static let topeTitulo = 40
    static let topeLugar = 120
    static let titulo = "Paso a paso"
    /// La app contesta al terminar o, a más tardar, a los 80 s (manos_mcp.RECORRIDO_TOPE_APP): si sigue, sigue a la vista.
    static let tope: TimeInterval = 80

    private static let sinCoordenadas = "nunca coordenadas, tamaños ni colores: la app acomoda todo"

    /// Un número (de JSON o de Swift), nunca un sí/no.
    private static func numero(_ v: Any?) -> Double? {
        guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return n.doubleValue.isFinite ? n.doubleValue : nil
    }

    /// Lo que llega de la herramienta → el recorrido validado, o el error en una frase (y no se dibuja nada).
    static func leer(_ args: [String: Any]) -> (RecorridoPedido?, String?) {
        if let extra = Set(args.keys).subtracting(["titulo", "pasos", "segundos_por_paso"]).sorted().first {
            return (nil, "recorrido lleva titulo, pasos y segundos_por_paso (no «\(extra)»): \(sinCoordenadas).")
        }
        guard let crudos = args["pasos"] as? [Any], !crudos.isEmpty else {
            return (nil, "Faltan los pasos: recorrido(pasos=[{\"texto\": \"Abre «Insertar» [1].\", \"marcas\": [{\"lugar\": \"Insertar\", \"tipo\": \"anillo\"}]}]).")
        }
        guard crudos.count <= maxPasos else {
            return (nil, "Son \(crudos.count) pasos; un recorrido lleva de 1 a \(maxPasos). Enseña los primeros y sigue después.")
        }
        var seg = segundos.deFabrica
        if let v = args["segundos_por_paso"] {
            guard let d = numero(v), d == d.rounded(), d >= Double(segundos.minimo), d <= Double(segundos.maximo) else {
                return (nil, "segundos_por_paso va de \(segundos.minimo) a \(segundos.maximo) (de fábrica, \(segundos.deFabrica)).")
            }
            seg = Int(d)
        }
        let tit = Texto.limpio(args["titulo"] as? String, tope: topeTitulo) ?? titulo
        var pasos: [PasoGuiado] = []
        for (k, c) in crudos.enumerated() {
            let i = k + 1
            guard let p = c as? [String: Any] else { return (nil, "El paso \(i) no es un objeto: {\"texto\": …, \"marcas\": […]}.") }
            if !Set(p.keys).subtracting(["texto", "marcas"]).isEmpty {
                return (nil, "El paso \(i) lleva solo texto y marcas: \(sinCoordenadas).")
            }
            guard let texto = Texto.limpio(p["texto"] as? String, tope: Int.max), let ms = p["marcas"] as? [Any], !ms.isEmpty else {
                return (nil, "El paso \(i) está vacío: lleva su texto y de 1 a \(maxMarcas) marcas.")
            }
            guard texto.count <= topeTexto else {
                return (nil, "El texto del paso \(i) es largo para el globo (máximo \(topeTexto) letras, 4 renglones): acórtalo o pártelo en dos pasos.")
            }
            guard ms.count <= maxMarcas else {
                return (nil, "El paso \(i) lleva \(ms.count) marcas; cada paso lleva 1 o \(maxMarcas) marcas (si hay más, pártelo en otro paso).")
            }
            var marcas: [MarcaPedida] = []
            for (h, mc) in ms.enumerated() {
                let j = h + 1
                guard let m = mc as? [String: Any] else { return (nil, "La marca \(j) del paso \(i) no es un objeto: {\"lugar\": …, \"tipo\": …}.") }
                if !Set(m.keys).subtracting(["lugar", "tipo", "etiqueta"]).isEmpty {
                    return (nil, "Las marcas llevan solo lugar, tipo y etiqueta (paso \(i), marca \(j)): \(sinCoordenadas).")
                }
                guard let ts = m["tipo"] as? String, let tipo = TipoMarca(rawValue: ts) else {
                    return (nil, "El tipo de la marca \(j) del paso \(i) es anillo, area, circulo o subrayado.")
                }
                let lugar: LugarMarca
                if let d = numero(m["lugar"]) {
                    guard d >= 1, d == d.rounded(), d < 100_000 else { return (nil, sinLugar(j, i)) }
                    lugar = .numero(Int(d))
                } else if let t = Texto.limpio(m["lugar"] as? String, tope: topeLugar) {
                    lugar = .texto(t)
                } else {
                    return (nil, sinLugar(j, i))
                }
                marcas.append(MarcaPedida(lugar: lugar, tipo: tipo, etiqueta: Texto.limpio(m["etiqueta"] as? String, tope: topeEtiqueta)))
            }
            pasos.append(PasoGuiado(texto: texto, marcas: marcas))
        }
        return (RecorridoPedido(titulo: tit, pasos: pasos, segundos: seg), nil)
    }

    private static func sinLugar(_ j: Int, _ i: Int) -> String {
        "La marca \(j) del paso \(i) necesita su lugar: el número de leer_ventana o el texto que dice el botón (la app lo encuentra)."
    }

    // MARK: el historial

    /// El número de cada marca: siguen de paso en paso (1, 2, 3…), así las de antes no se confunden con las de ahora.
    static func numeros(_ pasos: [PasoGuiado]) -> [[Int]] {
        var n = 0
        return pasos.map { p in p.marcas.map { _ in n += 1; return n } }
    }

    struct Visible: Equatable {
        var paso: Int
        var marca: Int
        var n: Int
        var tenue: Bool
    }

    /// Lo que se ve en el paso `i`: las del paso anterior (tenues) y las suyas, máximo 3 (las últimas).
    static func visibles(_ pasos: [PasoGuiado], paso i: Int) -> [Visible] {
        guard i >= 0, i < pasos.count else { return [] }
        let ns = numeros(pasos)
        var v: [Visible] = []
        if i > 0 { for (j, n) in ns[i - 1].enumerated() { v.append(Visible(paso: i - 1, marca: j, n: n, tenue: true)) } }
        for (j, n) in ns[i].enumerated() { v.append(Visible(paso: i, marca: j, n: n, tenue: false)) }
        return Array(v.suffix(maxVista))
    }

    /// Una flecha por paso: entre sus dos marcas o, si tiene una, de la última del paso anterior a la suya.
    static func flecha(_ v: [Visible]) -> ParFlecha? {
        let ahora = v.filter { !$0.tenue }
        if ahora.count >= 2 { return ParFlecha(desde: ahora[0].n, hasta: ahora[1].n) }
        if let a = ahora.first, let antes = v.last(where: { $0.tenue }) { return ParFlecha(desde: antes.n, hasta: a.n) }
        return nil
    }

    // MARK: lo que se le dice al agente

    /// Antes de dibujar nada: con el Compañero escondido, en una llamada o compartiendo la pantalla (`silencio`: el
    /// nombre de MotivoSilencio) no se dibuja y se le dice al agente que lo explique en el chat. → nil si se puede.
    static func callado(oculto: Bool, silencio: String?) -> String? {
        if oculto { return "Compañero está escondido: no dibujé el recorrido. Explícaselo con palabras en el chat." }
        switch silencio {
        case nil: return nil
        case "compartiendo"?: return "El socio está compartiendo su pantalla: el Compañero no dibuja encima. Explícaselo con palabras en el chat."
        default: return "El socio está en una llamada: el Compañero no dibuja encima. Explícaselo con palabras en el chat."
        }
    }

    static func alTerminar(_ f: FinRecorrido, titulo: String, paso: Int, de: Int, ocultas: [String]) -> String {
        let t = Texto.cita(titulo)
        var s: String
        switch f {
        case .termino:
            s = "Listo: el recorrido \(t) terminó (\(de) \(de == 1 ? "paso" : "pasos")). No hizo clic en nada."
        case .sigue(let pausa):
            s = "El recorrido \(t) sigue a la vista (va en el paso \(paso + 1) de \(de)\(pausa ? ", en pausa" : "")): el socio lo "
                + "controla con Atrás, Pausa y Sigue. No esperes ni lo repitas. No hizo clic en nada."
        case .cortado:
            s = "Lo interrumpió otro señalar o recorrido (iba en el paso \(paso + 1) de \(de)). No hizo clic en nada."
        case .quitado(let q):
            let va = "(iba en el paso \(paso + 1) de \(de))"
            switch q {
            case .cerrado: s = "El socio cerró el recorrido \(t) \(va). No lo repitas si no te lo pide."
            case .parar: s = "El socio paró todo: quité el recorrido \(t) \(va). No lo repitas si no te lo pide."
            case .escondido: s = "El socio escondió al Compañero: quité el recorrido \(t) \(va). Si hace falta, explícaselo con palabras en el chat."
            case .llamada: s = "El socio entró a una llamada: quité el recorrido \(t) \(va) para que no salga en lo que comparte. Explícaselo con palabras en el chat."
            case .compartiendo: s = "El socio empezó a compartir su pantalla: quité el recorrido \(t) \(va). Explícaselo con palabras en el chat."
            }
            s += " No hizo clic en nada."
        }
        if !ocultas.isEmpty { s += " Ojo: dejó de verse y su marca se ocultó: " + ocultas.joined(separator: ", ") + "." }
        return s
    }

    /// Los lugares que no se encontraron (paso, cómo se dice): nada se dibuja y se dice cómo seguir.
    static func noEncontrados(_ l: [(Int, String)]) -> String {
        l.map { "Paso \($0.0): no encontré \($0.1) en la ventana." }.joined(separator: " ")
            + " No dibujé nada: llama a leer_ventana() y usa sus números o el texto exacto. Si un paso depende de lo que haga "
            + "el socio, enséñale hasta antes y, cuando lo haga, vuelve a leer."
    }
}

// MARK: el acomodador

/// Una marca que se dibuja en este paso: su número, su tipo, el marco de su control (en la pantalla), si es de antes
/// (tenue), su etiqueta (ya cortada a 24) y lo que mide su etiqueta de ancho (con su relleno).
struct EntradaMarca: Equatable {
    var n: Int
    var tipo: TipoMarca
    var control: CGRect
    var tenue: Bool
    var etiqueta: String?
    var ancho: CGFloat
}

/// La pantalla (en sus puntos), lo alto de su barra de menús y lo que no se tapa nunca: el nido, el globo y el resto
/// de la burbuja, y las otras ventanas del Compañero (ZonasCompanero).
struct Lienzo: Equatable {
    var pantalla: CGRect
    var arriba: CGFloat = 0
    var ocupados: [CGRect] = []
}

/// Lo que las marcas de un recorrido nunca tapan (en la pantalla: global, arriba-izquierda), con su aire: lo de la
/// burbuja (sus zonas de clic y el nido, ya en la pantalla) y las otras ventanas del Compañero que estén a la vista (la
/// ficha de permiso y su columna de cabecitas, la ventana grande, la pizarra), que llegan en AppKit. Una marca que
/// caería encima no se pinta y se le dice al agente, como con la burbuja.
enum ZonasCompanero {
    static let aire: CGFloat = 4

    static func juntar(burbuja: [CGRect], ventanas: [CGRect], altoPrincipal h0: CGFloat) -> [CGRect] {
        (burbuja + ventanas.filter { $0.width > 0 && $0.height > 0 }.map { Coordenadas.aGlobal($0, altoPrincipal: h0) })
            .map { $0.insetBy(dx: -aire, dy: -aire) }
    }
}

struct PiezaMarca: Equatable {
    var n: Int
    var tipo: TipoMarca
    var r: CGRect
    var tenue: Bool
}

struct PiezaNumero: Equatable {
    var n: Int
    var r: CGRect
    var tenue: Bool
    var lado: String
}

struct PiezaEtiqueta: Equatable {
    var n: Int
    var texto: String
    var r: CGRect
    var lado: String
}

struct Flecha: Equatable {
    var desde: Int
    var hasta: Int
    var p1: CGPoint
    var c: CGPoint
    var p2: CGPoint
    var largo: CGFloat
}

/// Lo que pinta la capa en un paso, ya acomodado, y lo que no se pudo (para el agente y la bitácora).
struct Dibujo: Equatable {
    var marcas: [PiezaMarca] = []
    var numeros: [PiezaNumero] = []
    var etiquetas: [PiezaEtiqueta] = []
    var flecha: Flecha? = nil
    var notas: [String] = []

    /// Para la capa (WSS.recorrido): medio punto de precisión, siempre igual para lo mismo.
    func json(color: String) -> [String: Any] {
        func q(_ v: CGFloat) -> Double { (Double(v) * 2).rounded() / 2 }
        return ["c": color, "trazo": Double(Acomodador.trazo), "num": Double(Acomodador.numero), "punta": Double(Acomodador.punta),
                "marcas": marcas.map { ["n": $0.n, "t": $0.tipo.rawValue, "x": q($0.r.minX), "y": q($0.r.minY), "w": q($0.r.width),
                                        "h": q($0.r.height), "tenue": $0.tenue] as [String: Any] },
                "numeros": numeros.map { ["n": $0.n, "x": q($0.r.minX), "y": q($0.r.minY), "tenue": $0.tenue] as [String: Any] },
                "etiquetas": etiquetas.map { ["n": $0.n, "texto": $0.texto, "x": q($0.r.minX), "y": q($0.r.minY), "w": q($0.r.width)] as [String: Any] },
                "flecha": flecha.map { ["desde": $0.desde, "hasta": $0.hasta, "x1": q($0.p1.x), "y1": q($0.p1.y), "cx": q($0.c.x),
                                        "cy": q($0.c.y), "x2": q($0.p2.x), "y2": q($0.p2.y)] as [String: Any] } ?? NSNull()]
    }
}

enum Acomodador {
    // tamaños fijos
    static let trazo: CGFloat = 2.5
    static let numero: CGFloat = 24
    static let punta: CGFloat = 8
    static let altoEtiqueta: CGFloat = 24
    /// la etiqueta, a 8 de su marca (abajo o arriba) o a 10 (a la derecha)
    static let sepAbajo: CGFloat = 8
    static let sepLado: CGFloat = 10
    /// lo que la etiqueta se hace a un lado para no tapar el número de su marca (arriba o a la izquierda)
    static let despegue: CGFloat = 16
    static let margen: CGFloat = 6
    static let flechaMax: CGFloat = 360
    static let flechaMin: CGFloat = 16
    /// de borde a borde: lo que la flecha se separa de cada marca
    static let hueco: CGFloat = 7
    /// la curva suave fija: hasta 36 (o la quinta parte del largo)
    static let curva: CGFloat = 36
    static let muestras = 24

    static func cruza(_ a: CGRect, _ b: CGRect, _ m: CGFloat = 0) -> Bool {
        a.minX < b.maxX + m && b.minX < a.maxX + m && a.minY < b.maxY + m && b.minY < a.maxY + m
    }

    private static func dentro(_ r: CGRect, _ p: CGRect, _ m: CGFloat) -> Bool {
        r.minX >= p.minX + m && r.maxX <= p.maxX - m && r.minY >= p.minY + m && r.maxY <= p.maxY - m
    }

    /// Una etiqueta cabe si queda dentro de la pantalla y bajo la barra de menús.
    private static func cabe(_ r: CGRect, _ s: Lienzo) -> Bool {
        dentro(r, s.pantalla, margen) && r.minY >= s.pantalla.minY + s.arriba + margen
    }

    private static func acotar(_ r: CGRect, _ p: CGRect) -> CGRect {
        CGRect(x: min(max(r.minX, p.minX), p.maxX - r.width), y: min(max(r.minY, p.minY), p.maxY - r.height), width: r.width, height: r.height)
    }

    /// De borde a borde (por el lado que mira a la otra marca), con su curva suave hacia arriba de la línea.
    static func puntos(_ A: CGRect, _ B: CGRect) -> (p1: CGPoint, c: CGPoint, p2: CGPoint, largo: CGFloat) {
        let ca = CGPoint(x: A.midX, y: A.midY), cb = CGPoint(x: B.midX, y: B.midY), dx = cb.x - ca.x, dy = cb.y - ca.y, g = hueco
        let p1: CGPoint, p2: CGPoint
        if abs(dx) > abs(dy) {
            p1 = CGPoint(x: dx > 0 ? A.maxX + g : A.minX - g, y: ca.y)
            p2 = CGPoint(x: dx > 0 ? B.minX - g : B.maxX + g, y: cb.y)
        } else {
            p1 = CGPoint(x: ca.x, y: dy > 0 ? A.maxY + g : A.minY - g)
            p2 = CGPoint(x: cb.x, y: dy > 0 ? B.minY - g : B.maxY + g)
        }
        let L = hypot(p2.x - p1.x, p2.y - p1.y), k = min(curva, L * 0.2), d = max(L, 0.001)
        var nx = -(p2.y - p1.y) / d, ny = (p2.x - p1.x) / d
        if ny > 0 { nx = -nx; ny = -ny }
        return (p1, CGPoint(x: (p1.x + p2.x) / 2 + nx * k, y: (p1.y + p2.y) / 2 + ny * k), p2, L)
    }

    /// Por dónde pasa la flecha: cajitas de 4 a lo largo de su curva, de punta a punta, cada 3 puntos o menos (según su
    /// largo): ni un subrayado de 4 se cuela entre dos.
    static func camino(_ f: (p1: CGPoint, c: CGPoint, p2: CGPoint, largo: CGFloat)) -> [CGRect] {
        let n = max(muestras, Int((2 * max(hypot(f.c.x - f.p1.x, f.c.y - f.p1.y), hypot(f.p2.x - f.c.x, f.p2.y - f.c.y)) / 3).rounded(.up)))
        return (0...n).map { i -> CGRect in
            let t = CGFloat(i) / CGFloat(n), u = 1 - t
            let x = u * u * f.p1.x + 2 * u * t * f.c.x + t * t * f.p2.x, y = u * u * f.p1.y + 2 * u * t * f.c.y + t * t * f.p2.y
            return CGRect(x: x - 2, y: y - 2, width: 4, height: 4)
        }
    }

    /// El paso entero, en su orden fijo: marcas → números → etiquetas → flecha. Cada pieza busca su lugar sin tapar lo de
    /// antes (ni lo que nunca se tapa: `lienzo.ocupados`). `entrada`: las de antes primero (tenues) y luego las de ahora.
    static func acomodar(_ entrada: [EntradaMarca], flecha par: ParFlecha?, en s: Lienzo) -> Dibujo {
        var d = Dibujo()
        var ocup = s.ocupados
        // 1 · las marcas: donde está su control. La que quedaría detrás del Compañero o fuera de la pantalla no se dibuja.
        for m in entrada {
            let r = m.tipo.caja(m.control)
            if !cruza(r, s.pantalla) { d.notas.append("la marca \(m.n) quedó fuera de la pantalla"); continue }
            if s.ocupados.contains(where: { cruza(r, $0) }) { d.notas.append("la marca \(m.n) quedaba detrás del Compañero"); continue }
            d.marcas.append(PiezaMarca(n: m.n, tipo: m.tipo, r: r, tenue: m.tenue))
            ocup.append(r)
        }
        // 2 · los números: en una esquina de su marca (o a un lado), el primer lugar libre. Si ninguno lo está, el primero
        //     que, metido a la pantalla, no tape nada; si tampoco hay, no se pinta (y se dice): nunca tapa otra marca.
        let k = numero / 2
        for p in d.marcas {
            let r = p.r
            let cands: [(String, CGRect)] = [
                ("arriba-izq", CGRect(x: r.minX - k, y: r.minY - k, width: numero, height: numero)),
                ("arriba-der", CGRect(x: r.maxX - k, y: r.minY - k, width: numero, height: numero)),
                ("izquierda", CGRect(x: r.minX - numero - 4, y: r.midY - k, width: numero, height: numero)),
                ("derecha", CGRect(x: r.maxX + 4, y: r.midY - k, width: numero, height: numero)),
                ("abajo-izq", CGRect(x: r.minX - k, y: r.maxY - k, width: numero, height: numero)),
                ("abajo-der", CGRect(x: r.maxX - k, y: r.maxY - k, width: numero, height: numero)),
            ]
            let otros = ocup.filter { $0 != r }
            let libre = cands.first { c in dentro(c.1, s.pantalla, 0) && !otros.contains { cruza(c.1, $0, 2) } }
                ?? cands.map { ($0.0, acotar($0.1, s.pantalla)) }.first { c in !otros.contains { cruza(c.1, $0) } }
            guard let (lado, nr) = libre else {
                d.notas.append("el número de la marca \(p.n) no tenía lugar libre: no se pintó")
                continue
            }
            d.numeros.append(PiezaNumero(n: p.n, r: nr, tenue: p.tenue, lado: lado))
            ocup.append(nr)
        }
        // 3 · las etiquetas (solo las del paso de ahora): abajo, arriba, derecha o izquierda, la primera libre. Libre
        //     también del camino que tendría la flecha (sus dos marcas ya están): si ninguna lo deja libre, la primera
        //     libre de lo demás, y entonces la flecha no se dibuja
        let pasillo: [CGRect] = {
            guard let par = par, let A = d.marcas.first(where: { $0.n == par.desde })?.r,
                  let B = d.marcas.first(where: { $0.n == par.hasta })?.r, !cruza(A, B, 2) else { return [] }
            let f = puntos(A, B)
            return f.largo >= flechaMin && f.largo <= flechaMax ? camino(f) : []
        }()
        for p in d.marcas where !p.tenue {
            guard let m = entrada.first(where: { $0.n == p.n }), let t = m.etiqueta, !t.isEmpty else { continue }
            let w = max(m.ancho, altoEtiqueta), h = altoEtiqueta, r = p.r
            let cands: [(String, CGRect)] = [
                ("abajo", CGRect(x: r.minX, y: r.maxY + sepAbajo, width: w, height: h)),
                ("arriba", CGRect(x: r.minX + despegue, y: r.minY - h - sepAbajo, width: w, height: h)),
                ("derecha", CGRect(x: r.maxX + sepLado, y: r.midY - h / 2, width: w, height: h)),
                ("izquierda", CGRect(x: r.minX - w - despegue, y: r.midY - h / 2, width: w, height: h)),
            ]
            let libre = { (c: CGRect) -> Bool in cabe(c, s) && !ocup.contains { cruza(c, $0, 4) } }
            let fuera = { (c: CGRect) -> Bool in !pasillo.contains { cruza(c, $0) } }
            if let c = cands.first(where: { libre($0.1) && fuera($0.1) }) ?? cands.first(where: { libre($0.1) }) {
                d.etiquetas.append(PiezaEtiqueta(n: p.n, texto: t, r: c.1, lado: c.0))
                ocup.append(c.1)
            } else {
                d.notas.append("la etiqueta de la marca \(p.n) no tenía lugar libre")
            }
        }
        // 4 · la flecha: de borde a borde, hasta 360 y sin cruzar otra marca, un número, una etiqueta (tampoco las de sus
        //     marcas) ni al Compañero. Si cruzaría, no se dibuja (y se dice)
        if let par = par {
            let A = d.marcas.first { $0.n == par.desde }?.r, B = d.marcas.first { $0.n == par.hasta }?.r
            if let A = A, let B = B, !cruza(A, B, 2) {
                let f = puntos(A, B)
                if f.largo > flechaMax {
                    d.notas.append("la flecha era muy larga (más de \(Int(flechaMax))): no se dibujó")
                } else if f.largo >= flechaMin {
                    // lo único que no estorba son sus dos marcas y los números pegados a ellas (en su esquina); todo lo
                    // demás sí, también las etiquetas de sus propias marcas (como en la referencia: _gen_companero_bocetos_v6)
                    let propios: Set<Int> = [par.desde, par.hasta]
                    let pegado = { (n: PiezaNumero) -> Bool in propios.contains(n.n) && cruza(n.r, n.n == par.desde ? A : B, 2) }
                    let otros = s.ocupados + d.marcas.filter { !propios.contains($0.n) }.map { $0.r }
                        + d.numeros.filter { !pegado($0) }.map { $0.r }
                        + d.etiquetas.map { $0.r }
                    if camino(f).contains(where: { q in !dentro(q, s.pantalla, 0) || otros.contains { cruza(q, $0) } }) {
                        d.notas.append("la flecha cruzaría otra marca, una etiqueta o al Compañero: no se dibujó")
                    } else {
                        d.flecha = Flecha(desde: par.desde, hasta: par.hasta, p1: f.p1, c: f.c, p2: f.p2, largo: f.largo)
                    }
                }
            }
        }
        return d
    }
}

// MARK: medir con la pantalla quieta

enum Quieta {
    /// Lo que se mide se vuelve a medir a los 320 ms (lo que tarda una app en quedarse quieta: su panel entra deslizándose).
    static let espera: TimeInterval = 0.32
    /// Si sigue cambiando, se vuelve a esperar; a la tercera se dibuja con lo último.
    static let intentos = 3
    /// Siguiendo a un control que se mueve (un desplazamiento largo), se espera más: hasta 12 veces (unos 4 s).
    static let intentosSiguiendo = 12
    /// Mientras un paso está a la vista, cada cuánto se mira si su control se movió o desapareció.
    static let cada: TimeInterval = 0.25
    static let tolerancia: CGFloat = 1

    enum Vistazo: Equatable {
        /// nada cambió
        case igual
        /// solo desapareció algo o cambió lo que ocupa el Compañero: se acomoda ya con lo medido
        case reacomodar
        /// algo se movió o reapareció: se apagan las marcas y se mide otra vez con la pantalla quieta
        case esperar
    }

    /// Mientras el paso está a la vista, cada 250 ms: ¿qué se hace con lo que se midió ahora? Nunca se dibuja a medio
    /// desplazamiento (las marcas irían detrás y las etiquetas cambiarían de lado a medio camino).
    static func vistazo(antes: [CGRect?], ahora: [CGRect?], zonasIguales: Bool) -> Vistazo {
        if igual(antes, ahora) { return zonasIguales ? .igual : .reacomodar }
        guard antes.count == ahora.count else { return .esperar }
        for (x, y) in zip(antes, ahora) {
            if let q = y, !igual([x], [q]) { return .esperar }          // se movió, o reapareció
        }
        return .reacomodar                                               // solo desapareció algo
    }

    /// Una marca tomada del texto de una foto vale mientras no se haya desplazado nada desde la foto (`desdeFoto`: hace
    /// cuánto se tomó; `ultimoDesplazamiento`: hace cuánto fue el último desplazamiento, de la rueda o del trackpad).
    static func fotoVigente(desdeFoto: TimeInterval, ultimoDesplazamiento: TimeInterval) -> Bool {
        ultimoDesplazamiento >= desdeFoto
    }

    /// ¿Lo de ahora es lo mismo que lo de antes? (nil: no está; hasta un punto de diferencia es lo mismo)
    static func igual(_ a: [CGRect?], _ b: [CGRect?]) -> Bool {
        guard a.count == b.count else { return false }
        for (x, y) in zip(a, b) {
            switch (x, y) {
            case (nil, nil): continue
            case let (p?, q?):
                if abs(p.minX - q.minX) > tolerancia || abs(p.minY - q.minY) > tolerancia || abs(p.width - q.width) > tolerancia
                    || abs(p.height - q.height) > tolerancia { return false }
            default: return false
            }
        }
        return true
    }
}
