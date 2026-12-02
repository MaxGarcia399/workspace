// La pizarra de explicaciones (P4-a · P5-a · P3-c · P2-a): lo que se prueba suelto, sin AppKit ni WebKit
// (escritorio/mac/Pruebas/PruebasPizarra.swift). Lo usa Pizarra.swift.
//
//   · PedidoPizarra   la FORMA de lo que manda el agente (sus llaves y su tamaño; nada de posiciones, tamaños ni colores)
//                     y su llave (la misma pizarra, la misma llave: así «Retoma la pizarra» la encuentra). El contenido
//                     lo revisa la página con sus reglas (escritorio/web/pizarra/10_reglas.js).
//   · TamPizarra      el tamaño de su ventanita: de 360 a 520 de ancho (más el margen de su sombra), dentro de la pantalla
//   · LugarPizarra    dónde sale: cerca del monito, en un lugar libre, sin tapar el nido, la columna donde le salen sus
//                     globos (aunque ahora no haya ninguno), las fichas ni la ventana activa si cabe; si no cabe, encima
//                     de la ventana pero dentro de la pantalla, y si nada está libre, donde menos tapa. Mismo caso, mismo
//                     lugar.
//   · RecuerdoPizarra el paso donde iba cada una, SOLO en memoria (ni capturas ni archivos), mientras la plática siga
//   · RespuestaPizarra lo que se le contesta al agente («la partí en 3», «recorté…»)
//   · CandadoPizarra  el mismo candado de señalar: dentro del turno abierto, con su id, y solo de las manos
import CoreGraphics
import Foundation

enum PedidoPizarra {
    static let plantillas: Set<String> = ["pasos", "lista", "comparar", "antes_despues", "nota"]
    static let llaves: Set<String> = ["plantilla", "titulo", "pasos", "items", "izq", "der", "antes", "despues", "texto", "retomar"]
    /// Lo más que se acepta (una idea por pizarra; lo de más, la página lo recorta igual).
    static let tope = 16_000

    /// → (lo que va a la página, ¿es «retomar»?, o la frase de por qué no).
    static func leer(_ args: [String: Any]) -> (spec: [String: Any]?, retomar: Bool, error: String?) {
        if (args["retomar"] as? Bool) == true && args.count == 1 { return (nil, true, nil) }
        if args.isEmpty { return (nil, false, "No llegó una pizarra: falta la plantilla y su contenido. Mándalo como texto en el chat.") }
        var spec = args
        spec["retomar"] = nil
        let extra = Set(spec.keys).subtracting(llaves).sorted()
        if let x = extra.first {
            guard let p = spec["plantilla"] as? String, plantillas.contains(p) else {
                // una plantilla que no existe: la página dice que va como texto al chat (lo de más ni viaja)
                return (spec.filter { $0.key == "plantilla" || $0.key == "titulo" }, false, nil)
            }
            return (nil, false, "pizarra solo lleva plantilla, titulo y su contenido: «\(x)» no (la app acomoda, mide y colorea).")
        }
        guard let d = try? JSONSerialization.data(withJSONObject: spec), d.count <= tope else {
            return (nil, false, "La pizarra es demasiado larga para mandarla: una idea por pizarra, con textos cortos.")
        }
        return (spec, false, nil)
    }

    /// Su llave: el JSON con las llaves en orden. Sirve también para volver a armarla (deLlave): nada se guarda aparte.
    static func llave(_ spec: [String: Any]) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: spec, options: [.sortedKeys]),
              let s = String(data: d, encoding: .utf8) else { return "" }
        return s
    }

    static func deLlave(_ s: String) -> [String: Any]? {
        guard let d = s.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }

    /// El modo de Workspace como lo dice el puente: «claro», «oscuro» o, si no se sabe, «sistema».
    static func modo(_ s: String?) -> String { s == "claro" || s == "oscuro" ? s! : "sistema" }
}

enum TamPizarra {
    /// El margen de su sombra, alrededor de la pizarra (#wsp en pizarra.css · MARGEN en 30_pizarra.js).
    static let margen: CGFloat = 16
    static let anchoMin: CGFloat = 360
    static let anchoMax: CGFloat = 520

    /// Lo que pide la página (con su margen) → lo que mide la ventanita.
    static func ajustar(_ pide: CGSize, visible: CGRect) -> CGSize {
        let w = min(max(pide.width, anchoMin + 2 * margen), anchoMax + 2 * margen)
        let h = min(max(pide.height, 120), max(120, visible.height - 8))
        return CGSize(width: w.rounded(.up), height: h.rounded(.up))
    }
}

/// En coordenadas de AppKit (y hacia arriba), las de NSWindow.
enum LugarPizarra {
    static let separa: CGFloat = 10
    static let orilla: CGFloat = 6

    /// Dentro de `v` (corriéndolo lo necesario).
    static func meter(_ r: CGRect, en v: CGRect) -> CGRect {
        let a = v.insetBy(dx: orilla, dy: orilla)
        var o = r.origin
        o.x = min(max(o.x, a.minX), max(a.minX, a.maxX - r.width))
        o.y = min(max(o.y, a.minY), max(a.minY, a.maxY - r.height))
        return CGRect(origin: o, size: r.size)
    }

    /// Lo ancho del globo más ancho que le sale al nido (el de la respuesta: .wsm-globo en 10_escritorio.css).
    static let anchoGlobo: CGFloat = 356

    /// La columna donde le salen los globos al nido (la respuesta del agente, el del recorrido, la barra): del ancho del
    /// globo (con su aire), del lado del nido que da a su panel, y del nido hasta el borde del panel de la burbuja.
    /// Aunque ahora esté vacía, la respuesta sale ahí en cuanto el agente cierra su turno: la pizarra no se pone ahí.
    static func columnaGlobos(nido n: CGRect, panel p: CGRect) -> CGRect {
        let w = anchoGlobo + separa
        let x = n.midX >= p.midX ? n.maxX - w : n.minX
        let (y0, y1) = n.midY <= p.midY ? (n.minY, max(n.maxY, p.maxY)) : (min(n.minY, p.minY), n.maxY)
        return CGRect(x: x, y: y0, width: w, height: y1 - y0)
    }

    /// Los cuatro lugares junto a `c`: a su izquierda (alineada abajo), arriba, a su derecha, abajo.
    private static func junto(_ c: CGRect, _ t: CGSize) -> [CGRect] {
        let s = separa
        return [
            CGRect(x: c.minX - s - t.width, y: c.minY, width: t.width, height: t.height),
            CGRect(x: c.maxX - t.width, y: c.maxY + s, width: t.width, height: t.height),
            CGRect(x: c.maxX + s, y: c.minY, width: t.width, height: t.height),
            CGRect(x: c.maxX - t.width, y: c.minY - s - t.height, width: t.width, height: t.height),
        ]
    }

    /// `cerca`: lo que se ve del monito (el nido, o la burbuja abierta); `evitar`: lo que nunca tapa (el nido, la
    /// columna de sus globos, la burbuja, las fichas y sus cabecitas, el chat grande); `ventana`: la ventana activa (la
    /// que explica), que no tapa si cabe.
    static func elegir(tam t: CGSize, cerca c: CGRect, evitar: [CGRect], ventana: CGRect?, visible v: CGRect) -> CGRect {
        let s = separa
        let vale = evitar.filter { $0.width > 0 && $0.height > 0 }
        // junto al monito y, si ahí sale lo suyo (la columna de sus globos, una ficha), junto a todo eso
        let grupo = vale.filter { $0.insetBy(dx: -2 * s, dy: -2 * s).intersects(c) }.reduce(c) { $0.union($1) }
        var lugares = junto(c, t) + (grupo == c ? [] : junto(grupo, t))
        // en el espacio libre junto a la ventana activa: a su derecha, a su izquierda, arriba, abajo
        if let w = ventana {
            lugares += [
                CGRect(x: w.maxX + s, y: c.minY, width: t.width, height: t.height),
                CGRect(x: w.minX - s - t.width, y: c.minY, width: t.width, height: t.height),
                CGRect(x: c.maxX - t.width, y: w.maxY + s, width: t.width, height: t.height),
                CGRect(x: c.maxX - t.width, y: w.minY - s - t.height, width: t.width, height: t.height),
            ]
        }
        let dentro = lugares.map { meter($0, en: v) }
        let libreDe = { (r: CGRect, cosas: [CGRect]) -> Bool in !cosas.contains { $0.width > 0 && $0.height > 0 && r.intersects($0) } }
        if let w = ventana, let r = dentro.first(where: { libreDe($0, vale + [w]) }) { return r }
        if let r = dentro.first(where: { libreDe($0, vale) }) { return r }         // encima de la ventana, dentro de la pantalla
        // nada libre: el que menos tapa (el primero, si empatan)
        let tapa = { (r: CGRect) -> CGFloat in vale.reduce(0) { a, o in let x = r.intersection(o); return x.isNull ? a : a + x.width * x.height } }
        return dentro.dropFirst().reduce(dentro[0]) { tapa($1) < tapa($0) ? $1 : $0 }
    }

    /// Donde la dejaste (la arrastraste): si se sigue viendo, ahí (metida a su pantalla); si esa pantalla ya no está, nil.
    static func donde(origen: CGPoint, tam t: CGSize, visibles: [CGRect]) -> CGRect? {
        let r = CGRect(origin: origen, size: t)
        guard let v = visibles.max(by: { $0.intersection(r).width * $0.intersection(r).height < $1.intersection(r).width * $1.intersection(r).height }),
              !v.intersection(r).isNull, v.intersection(r).width * v.intersection(r).height >= 0.25 * t.width * t.height else { return nil }
        return meter(r, en: v)
    }
}

/// El paso donde iba cada pizarra, en memoria: con la app cerrada o pasada la plática, se olvida.
struct RecuerdoPizarra {
    struct Una: Equatable {
        var agente: String
        var llave: String
        var paso: Int
        var partes: Int
        /// ☀/☾ de ESA pizarra (nil: el de Workspace)
        var modo: String?
        /// donde la dejaste (si la arrastraste)
        var origen: CGPoint?
        var cuando: Date
    }
    /// «Mientras la plática siga abierta»: 2 horas desde la última vez que se vio o se tocó.
    static let vigencia: TimeInterval = 2 * 3600
    static let tope = 8
    private(set) var lista: [Una] = []

    private static func vale(_ u: Una, _ ahora: Date) -> Bool { ahora.timeIntervalSince(u.cuando) < vigencia }

    mutating func guardar(_ u: Una) {
        lista.removeAll { $0.agente == u.agente && $0.llave == u.llave }
        lista.append(u)
        lista.removeAll { !RecuerdoPizarra.vale($0, u.cuando) }
        if lista.count > RecuerdoPizarra.tope { lista.removeFirst(lista.count - RecuerdoPizarra.tope) }
    }

    func buscar(agente: String, llave: String, ahora: Date) -> Una? {
        lista.last { $0.agente == agente && $0.llave == llave && RecuerdoPizarra.vale($0, ahora) }
    }

    func ultima(agente: String, ahora: Date) -> Una? { lista.last { $0.agente == agente && RecuerdoPizarra.vale($0, ahora) } }

    private mutating func cambiar(_ agente: String, _ llave: String, _ ahora: Date, _ f: (inout Una) -> Void) {
        guard let i = lista.lastIndex(where: { $0.agente == agente && $0.llave == llave }) else { return }
        f(&lista[i])
        lista[i].cuando = ahora
    }
    mutating func paso(_ i: Int, agente: String, llave: String, ahora: Date) {
        cambiar(agente, llave, ahora) { $0.paso = max(0, min(i, $0.partes - 1)) }
    }
    mutating func modo(_ m: String?, agente: String, llave: String, ahora: Date) {
        cambiar(agente, llave, ahora) { $0.modo = m == "claro" || m == "oscuro" ? m : nil }
    }
    mutating func lugar(_ o: CGPoint, agente: String, llave: String, ahora: Date) {
        cambiar(agente, llave, ahora) { $0.origen = o }
    }
    mutating func olvidar(agente: String) { lista.removeAll { $0.agente == agente } }
}

enum RespuestaPizarra {
    static func puesta(titulo: String, partes: Int, paso: Int, avisos: [String], retomada: Bool) -> String {
        let cual = titulo.isEmpty ? "la pizarra" : "la pizarra «\(titulo)»"
        var t = retomada
            ? "Listo: volví a ponerle \(cual) donde iba: \(paso + 1) de \(max(1, partes))."
            : "Listo: le puse \(cual) junto al monito" + (partes > 1 ? ", en \(partes) pizarras con «Sigue»." : ".")
        if !avisos.isEmpty { t += " Lo que hizo la app: " + avisos.joined(separator: " ") }
        t += " No caduca: él la avanza con «Sigue» y la quita con «Cerrar»; no hace nada en su Mac. No le repitas en el chat lo que ya dice la pizarra."
        return t
    }
}

enum CandadoPizarra {
    /// El MISMO candado que señalar (Candado, en Logica.swift): solo dentro del turno abierto del escritorio, con su id, y
    /// solo si la pide el servidor de las manos (escritorio/manos_mcp.py). → nil si puede pasar; si no, la frase. (Su
    /// turno, aunque la app no traiga las manos de pantalla: Candado.turno.)
    static func revisar(turno: TurnoAbierto?, pedido: String?, comando: String, conPid: Bool, ahora: Date) -> String? {
        if let porque = Candado.turno(turno, pedido: pedido, ahora: ahora) { return porque }
        guard conPid, comando.contains("manos_mcp") else { return "Solo las manos del monito (su servidor MCP) pueden pedirle esto a la app." }
        return nil
    }
}
