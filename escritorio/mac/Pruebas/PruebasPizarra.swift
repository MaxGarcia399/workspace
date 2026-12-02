// Pruebas de LogicaPizarra.swift (la pizarra de explicaciones: P4-a · P5-a · P3-c · P2-a), sin XCTest:
//   swiftc -parse-as-library ../Sources/MonitoEscritorio/Logica.swift ../Sources/MonitoEscritorio/LogicaPizarra.swift \
//          PruebasPizarra.swift -o /tmp/ppz && /tmp/ppz
// Imprime «ok N» y sale con 0; si algo falla, dice qué y sale con 1. Lo corre tests/test_companero_pizarra.py.
import CoreGraphics
import Foundation

var fallos: [String] = []
var hechas = 0

func igual<T: Equatable>(_ a: T, _ b: T, _ que: String, linea: Int = #line) {
    hechas += 1
    if a != b { fallos.append("línea \(linea) · \(que): \(a) ≠ \(b)") }
}

func verdad(_ c: Bool, _ que: String, linea: Int = #line) {
    hechas += 1
    if !c { fallos.append("línea \(linea) · \(que)") }
}

// ── el pedido: solo su FORMA (el contenido lo revisa la página con sus reglas) ──
func pedido() {
    let ej: [String: Any] = ["plantilla": "pasos", "titulo": "Cómo queda tu reporte",
                             "pasos": [["t": "Excel", "d": "Ventas"], ["t": "Reporte", "d": "Total"]]]
    let (s, r, e) = PedidoPizarra.leer(ej)
    verdad(e == nil && !r, "un pedido bueno pasa")
    igual(s?["plantilla"] as? String, "pasos", "tal cual")
    let (_, _, e2) = PedidoPizarra.leer(["plantilla": "nota", "texto": "hola", "x": 10, "color": "#ff0000"])
    verdad(e2?.contains("«color»") == true, "nada de posiciones ni colores: se dice cuál sobra")
    let (s3, _, e3) = PedidoPizarra.leer(["plantilla": "grafica_3d", "titulo": "Ventas en 3D", "datos": [1, 2, 3]])
    verdad(e3 == nil, "una plantilla que no existe llega a la página (ella dice que va al chat)")
    igual(Set((s3 ?? [:]).keys), ["plantilla", "titulo"], "sin lo de más")
    let (_, r4, e4) = PedidoPizarra.leer(["retomar": true])
    verdad(r4 && e4 == nil, "retomar, solo")
    let (_, _, e5) = PedidoPizarra.leer(["plantilla": "nota", "texto": String(repeating: "a", count: 20000)])
    verdad(e5 != nil, "demasiado larga")
    let (_, _, e6) = PedidoPizarra.leer([:])
    verdad(e6 != nil, "vacío: se dice")
    // la misma pizarra, la misma llave (el orden de sus llaves no importa)
    let a: [String: Any] = ["titulo": "T", "plantilla": "lista", "items": ["uno", "dos"]]
    let b: [String: Any] = ["items": ["uno", "dos"], "plantilla": "lista", "titulo": "T"]
    igual(PedidoPizarra.llave(a), PedidoPizarra.llave(b), "misma pizarra, misma llave")
    verdad(PedidoPizarra.llave(a) != PedidoPizarra.llave(["plantilla": "lista", "items": ["uno", "tres"]]), "otra pizarra, otra llave")
    let vuelta = PedidoPizarra.deLlave(PedidoPizarra.llave(a))
    igual(vuelta?["titulo"] as? String, "T", "de la llave sale la pizarra otra vez (sin archivos)")
    igual(PedidoPizarra.modo("claro"), "claro", "el modo de Workspace")
    igual(PedidoPizarra.modo("oscuro"), "oscuro", "el modo de Workspace")
    igual(PedidoPizarra.modo("rosa"), "sistema", "lo que no se entiende: el del sistema")
    igual(PedidoPizarra.modo(nil), "sistema", "sin saberlo: el del sistema")
}

// ── el tamaño: de 360 a 520 de ancho (más su margen) y dentro de la pantalla ──
func tamano() {
    let v = CGRect(x: 0, y: 0, width: 1440, height: 875)
    let m = TamPizarra.margen
    igual(TamPizarra.ajustar(CGSize(width: 392, height: 300), visible: v), CGSize(width: 392, height: 300), "lo que pide la página")
    igual(TamPizarra.ajustar(CGSize(width: 200, height: 300), visible: v).width, 360 + 2 * m, "nunca menos de 360")
    igual(TamPizarra.ajustar(CGSize(width: 900, height: 300), visible: v).width, 520 + 2 * m, "nunca más de 520")
    verdad(TamPizarra.ajustar(CGSize(width: 400, height: 2000), visible: v).height <= v.height, "cabe de alto en la pantalla")
}

// ── dónde sale: cerca del monito, en un lugar libre; sin tapar el nido ni la ventana activa si cabe ──
func lugar() {
    let v = CGRect(x: 0, y: 0, width: 1440, height: 875)            // AppKit: y crece hacia arriba
    let nido = CGRect(x: 1340, y: 20, width: 80, height: 90)          // abajo a la derecha
    let t = CGSize(width: 432, height: 300)
    // sin ventana activa: a la izquierda del nido, alineada abajo
    let a = LugarPizarra.elegir(tam: t, cerca: nido, evitar: [nido], ventana: nil, visible: v)
    verdad(v.contains(a), "dentro de la pantalla")
    verdad(!a.intersects(nido), "no tapa el nido")
    verdad(a.maxX <= nido.minX && nido.minX - a.maxX < 40, "junto al nido, a su izquierda")
    igual(a, LugarPizarra.elegir(tam: t, cerca: nido, evitar: [nido], ventana: nil, visible: v), "mismo caso, mismo lugar")
    // con una ventana activa que deja libre la orilla derecha: ahí, sin taparla
    let ventana = CGRect(x: 100, y: 60, width: 860, height: 760)
    let b = LugarPizarra.elegir(tam: t, cerca: nido, evitar: [nido], ventana: ventana, visible: v)
    verdad(v.contains(b) && !b.intersects(nido) && !b.intersects(ventana), "libre: ni el nido ni la ventana")
    // una ventana que ocupa casi todo: va encima de la ventana, pero dentro de la pantalla y sin tapar el nido
    let grande = CGRect(x: 0, y: 0, width: 1440, height: 875)
    let c = LugarPizarra.elegir(tam: t, cerca: nido, evitar: [nido], ventana: grande, visible: v)
    verdad(v.contains(c) && !c.intersects(nido), "si no cabe, encima de la ventana pero dentro de la pantalla")
    // el nido arriba a la izquierda: sale a su derecha o abajo, dentro
    let nido2 = CGRect(x: 20, y: 760, width: 80, height: 90)
    let d = LugarPizarra.elegir(tam: t, cerca: nido2, evitar: [nido2], ventana: nil, visible: v)
    verdad(v.contains(d) && !d.intersects(nido2), "en la otra esquina, también")
    // la burbuja abierta (más grande que el nido): no la tapa
    let burbuja = CGRect(x: 960, y: 20, width: 470, height: 680)
    let e = LugarPizarra.elegir(tam: t, cerca: burbuja, evitar: [burbuja], ventana: nil, visible: v)
    verdad(v.contains(e) && !e.intersects(burbuja), "no tapa la burbuja abierta")
    // una pantalla chiquita: al menos dentro
    let chica = CGRect(x: 0, y: 0, width: 500, height: 400)
    let f = LugarPizarra.elegir(tam: t, cerca: CGRect(x: 410, y: 10, width: 80, height: 90), evitar: [], ventana: nil, visible: chica)
    verdad(chica.contains(f), "en una pantalla chica, adentro")
    // una segunda pantalla (con su propio origen)
    let otra = CGRect(x: 1440, y: -200, width: 1920, height: 1055)
    let nido3 = CGRect(x: 3240, y: -180, width: 80, height: 90)
    let g = LugarPizarra.elegir(tam: t, cerca: nido3, evitar: [nido3], ventana: nil, visible: otra)
    verdad(otra.contains(g) && !g.intersects(nido3), "en la segunda pantalla")
    // el globo de la respuesta sale arriba del nido, alineado a su derecha (y el del recorrido, en la misma columna):
    // aunque ahora no esté, la pizarra no se pone donde va a salir. Antes, con el nido en (1330…1430, 10…128) y una
    // pizarra de 392 × 300, quedaba en (928…1320, 10…310): encimada 246 × 172 con el globo
    let nidoR = CGRect(x: 1330, y: 10, width: 100, height: 118)
    let panelR = CGRect(x: 1430 + 14 - 470, y: 10 - 14, width: 470, height: 680)
    let col = LugarPizarra.columnaGlobos(nido: nidoR, panel: panelR)
    let globoResp = CGRect(x: 1074, y: 138, width: 356, height: 300)
    verdad(col.contains(globoResp), "la columna de los globos cubre donde sale la respuesta: \(col)")
    verdad(col.contains(CGRect(x: 1430 - 320, y: 138, width: 320, height: 200)), "y el globo del recorrido")
    let t2 = CGSize(width: 392, height: 300)
    let h = LugarPizarra.elegir(tam: t2, cerca: nidoR, evitar: [nidoR, col], ventana: nil, visible: v)
    verdad(v.contains(h) && !h.intersects(nidoR) && !h.intersects(globoResp) && !h.intersects(col), "ni el nido ni el globo: \(h)")
    verdad(h.minY <= nidoR.minY + 1 && col.minX - h.maxX <= 2 * LugarPizarra.separa, "junto a la columna, a la altura del nido: \(h)")
    igual(h, LugarPizarra.elegir(tam: t2, cerca: nidoR, evitar: [nidoR, col], ventana: nil, visible: v), "mismo caso, mismo lugar")
    // con una ficha de permiso a la vista junto al nido, tampoco la tapa
    let ficha = CGRect(x: 1330 - 10 - 320, y: 16, width: 320, height: 220)
    let i = LugarPizarra.elegir(tam: t2, cerca: nidoR, evitar: [nidoR, col, ficha], ventana: nil, visible: v)
    verdad(v.contains(i) && !i.intersects(ficha) && !i.intersects(col) && !i.intersects(nidoR), "ni la ficha: \(i)")
    // con la columna del otro lado (el nido arriba a la izquierda): la columna baja y va hacia la derecha
    let nidoI = CGRect(x: 20, y: 745, width: 100, height: 118)
    let panelI = CGRect(x: 6, y: 745 + 118 + 14 - 680, width: 470, height: 680)
    let colI = LugarPizarra.columnaGlobos(nido: nidoI, panel: panelI)
    verdad(colI.minX == nidoI.minX && colI.maxY == nidoI.maxY && colI.minY == panelI.minY, "del lado del panel: \(colI)")
    // sin ningún lugar libre: dentro de la pantalla, en el que menos tapa (no en el primero sin revisar)
    let chiquita = CGRect(x: 0, y: 0, width: 800, height: 500)
    let tapa = CGRect(x: 0, y: 0, width: 800, height: 260)
    let j = LugarPizarra.elegir(tam: t2, cerca: CGRect(x: 690, y: 10, width: 100, height: 118), evitar: [tapa], ventana: nil, visible: chiquita)
    verdad(chiquita.contains(j), "adentro")
    verdad(j.intersection(tapa).height < 100, "en el que menos tapa: \(j)")
    // donde la dejaste: si sigue a la vista, ahí; si esa pantalla ya no está, se vuelve a elegir
    igual(LugarPizarra.donde(origen: CGPoint(x: 300, y: 200), tam: t, visibles: [v]), CGRect(origin: CGPoint(x: 300, y: 200), size: t), "donde la dejaste")
    verdad(LugarPizarra.donde(origen: CGPoint(x: 5000, y: 200), tam: t, visibles: [v]) == nil, "fuera de toda pantalla: se elige de nuevo")
    let casi = LugarPizarra.donde(origen: CGPoint(x: 1200, y: 500), tam: t, visibles: [v])
    verdad(casi != nil && v.contains(casi!), "a medias fuera: se mete a la pantalla")
}

// ── «Retoma la pizarra»: el paso donde iba, en memoria, mientras la plática siga ──
func recuerdo() {
    var r = RecuerdoPizarra()
    let t0 = Date(timeIntervalSince1970: 1_000_000)
    r.guardar(.init(agente: "luna", llave: "A", paso: 0, partes: 3, modo: nil, origen: nil, cuando: t0))
    r.paso(2, agente: "luna", llave: "A", ahora: t0.addingTimeInterval(30))
    igual(r.buscar(agente: "luna", llave: "A", ahora: t0.addingTimeInterval(60))?.paso, 2, "la misma pizarra vuelve donde iba")
    verdad(r.buscar(agente: "eco", llave: "A", ahora: t0) == nil, "de otro agente, no")
    igual(r.ultima(agente: "luna", ahora: t0.addingTimeInterval(60))?.llave, "A", "«retoma la pizarra»: la última")
    r.modo("oscuro", agente: "luna", llave: "A", ahora: t0.addingTimeInterval(61))
    igual(r.buscar(agente: "luna", llave: "A", ahora: t0.addingTimeInterval(62))?.modo, "oscuro", "☀/☾ solo de esa pizarra, recordado")
    r.lugar(CGPoint(x: 10, y: 20), agente: "luna", llave: "A", ahora: t0.addingTimeInterval(63))
    igual(r.buscar(agente: "luna", llave: "A", ahora: t0.addingTimeInterval(64))?.origen, CGPoint(x: 10, y: 20), "donde la dejaste")
    verdad(r.buscar(agente: "luna", llave: "A", ahora: t0.addingTimeInterval(RecuerdoPizarra.vigencia + 120)) == nil, "pasada la plática, se olvida")
    for k in 0..<20 { r.guardar(.init(agente: "luna", llave: "K\(k)", paso: 0, partes: 1, modo: nil, origen: nil, cuando: t0)) }
    verdad(r.lista.count <= RecuerdoPizarra.tope, "unas cuantas, no todas")
    r.olvidar(agente: "luna")
    verdad(r.ultima(agente: "luna", ahora: t0) == nil, "olvidar las de un agente")
}

// ── lo que se le contesta al agente ──
func respuesta() {
    let a = RespuestaPizarra.puesta(titulo: "Cómo queda tu reporte", partes: 1, paso: 0, avisos: [], retomada: false)
    verdad(a.contains("«Cómo queda tu reporte»") && a.contains("Cerrar") && a.contains("no hace nada en su Mac"), a)
    let b = RespuestaPizarra.puesta(titulo: "Cierre", partes: 3, paso: 0, avisos: ["9 pasos no caben en una: los partí en 3 pizarras con «Sigue»."], retomada: false)
    verdad(b.contains("3 pizarras") && b.contains("Lo que hizo la app"), b)
    let c = RespuestaPizarra.puesta(titulo: "Cierre", partes: 3, paso: 1, avisos: [], retomada: true)
    verdad(c.contains("donde iba: 2 de 3"), c)
}

// ── el candado: el mismo de señalar (turno abierto, su id, y solo las manos) ──
func candado() {
    let ahora = Date()
    let t = TurnoAbierto(id: String(repeating: "t", count: 32), desde: ahora, agente: "luna")
    verdad(CandadoPizarra.revisar(turno: t, pedido: t.id, comando: "python3 /x/escritorio/manos_mcp.py", conPid: true, ahora: ahora) == nil, "su turno: pasa")
    verdad(CandadoPizarra.revisar(turno: nil, pedido: t.id, comando: "manos_mcp", conPid: true, ahora: ahora) != nil, "sin turno: no")
    verdad(CandadoPizarra.revisar(turno: t, pedido: "otro" + t.id, comando: "manos_mcp", conPid: true, ahora: ahora) != nil, "otro turno: no")
    verdad(CandadoPizarra.revisar(turno: t, pedido: t.id, comando: "curl", conPid: true, ahora: ahora) != nil, "otro programa: no")
    verdad(CandadoPizarra.revisar(turno: t, pedido: t.id, comando: "manos_mcp", conPid: false, ahora: ahora) != nil, "sin saber quién: no")
}

@main
struct Pruebas {
    static func main() {
        pedido()
        tamano()
        lugar()
        recuerdo()
        respuesta()
        candado()
        if fallos.isEmpty {
            print("ok \(hechas)")
            exit(0)
        }
        print(fallos.joined(separator: "\n"))
        exit(1)
    }
}
