// Pruebas de LogicaMovimiento.swift (el lenguaje de movimiento del Compañero en la Mac), sin XCTest:
//   swiftc -parse-as-library ../Sources/MonitoEscritorio/LogicaMovimiento.swift PruebasMovimiento.swift -o /tmp/pm && /tmp/pm
// Imprime «ok N» y sale con 0; si algo falla, dice qué y sale con 1. Lo corre tests/test_monito_movimiento_mac.py.
import CoreGraphics
import Foundation

var fallos: [String] = []
var hechas = 0

func verdad(_ c: Bool, _ que: String, linea: Int = #line) {
    hechas += 1
    if !c { fallos.append("línea \(linea) · \(que)") }
}

func cerca(_ a: Double, _ b: Double, _ que: String, tol: Double = 1e-6, linea: Int = #line) {
    hechas += 1
    if abs(a - b) > tol { fallos.append("línea \(linea) · \(que): \(a) ≠ \(b)") }
}

/// Las duraciones: las de la burbuja, entradas de 200–280 ms y salidas más cortas, de 140–180 ms.
func duraciones() {
    cerca(Movimiento.entra, 0.24, "entrada grande: 240 ms (--wsm-entra)")
    cerca(Movimiento.entraChica, 0.20, "entrada chica: 200 ms (--wsm-entra-chica)")
    cerca(Movimiento.sale, 0.16, "salida grande: 160 ms (--wsm-sale)")
    cerca(Movimiento.saleChica, 0.14, "salida chica: 140 ms (--wsm-sale-chica)")
    for p in Movimiento.Paso.allCases {
        let d = Movimiento.duracion(p)
        if Movimiento.entrando(p) { verdad(d >= 0.20 && d <= 0.28, "\(p): una entrada dura 200–280 ms (\(d))") }
        else { verdad(d >= 0.14 && d <= 0.18, "\(p): una salida dura 140–180 ms (\(d))") }
    }
    verdad(Movimiento.sale < Movimiento.entra, "la salida grande, más corta que su entrada")
    verdad(Movimiento.saleChica < Movimiento.entraChica, "la salida chica, más corta que su entrada")
    verdad(Movimiento.entraChica < Movimiento.entra && Movimiento.saleChica < Movimiento.sale, "lo chico, más corto que lo grande")
}

/// Las curvas: la entrada arranca rápido y se asienta sin pasarse (nada brinca); la salida arranca despacio (ease-in).
func curvas() {
    verdad(Movimiento.curva(.entra) == Movimiento.curvaEntra && Movimiento.curva(.entraChica) == Movimiento.curvaEntra, "las entradas, con su curva")
    verdad(Movimiento.curva(.sale) == Movimiento.curvaSale && Movimiento.curva(.saleChica) == Movimiento.curvaSale, "las salidas, con la suya")
    for c in [Movimiento.curvaEntra, Movimiento.curvaSale] {
        verdad(c.count == 4 && c[0] >= 0 && c[0] <= 1 && c[2] >= 0 && c[2] <= 1, "una cúbica válida (x1, x2 en 0…1): \(c)")
    }
    var maximo = 0.0, crece = true
    for i in 0...100 {
        let y = Movimiento.valor(Movimiento.curvaEntra, en: Double(i) / 100)
        if y < maximo - 0.01 { crece = false }              // avanza; al final, a lo más se asienta 1 % de regreso
        maximo = max(maximo, y)
    }
    verdad(maximo <= 1.01, "la entrada se pasa a lo más 1 % (un resorte apenas: no brinca): \(maximo)")
    verdad(Movimiento.curvaEntra == [0.2, 0.9, 0.3, 1.04], "la de la burbuja (--wsm-resorte)")
    verdad(Movimiento.curvaSale == [0.4, 0.0, 1.0, 1.0], "la de la burbuja (--wsm-cae)")
    verdad(crece, "la entrada avanza y se asienta sin regresar más de 1 %")
    verdad(Movimiento.valor(Movimiento.curvaEntra, en: 0.25) > 0.5, "ease-out: a un cuarto del tiempo ya va más de la mitad")
    verdad(Movimiento.valor(Movimiento.curvaSale, en: 0.25) < 0.15, "ease-in: a un cuarto del tiempo casi no se ha ido")
    cerca(Movimiento.valor(Movimiento.curvaSale, en: 1), 1, "la salida termina")
    cerca(Movimiento.valor(Movimiento.curvaEntra, en: 0), 0, "la entrada empieza en 0")
}

/// La escala: sutil, desde el nido; con «Reducir movimiento», ninguna y un fundido corto.
func escalas() {
    cerca(Movimiento.escala(.entra), 0.96, "entra desde 0.96")
    cerca(Movimiento.escala(.entraChica), 0.96, "la chica también")
    cerca(Movimiento.escala(.sale), 0.97, "sale hacia 0.97")
    verdad(Movimiento.escala(.entra, grande: true) > Movimiento.escala(.entra), "la ventana grande se escala menos")
    verdad(Movimiento.escalaCabecita >= 0.75 && Movimiento.escalaCabecita < 1, "una cabecita llega creciendo, sin exagerar")
    for p in Movimiento.Paso.allCases {
        cerca(Movimiento.escala(p, quieto: true), 1, "\(p) quieto: sin escala")
        cerca(Movimiento.escala(p, grande: true, quieto: true), 1, "\(p) quieto (grande): sin escala")
        verdad(Movimiento.duracion(p, quieto: true) <= 0.12, "\(p) quieto: un fundido corto")
    }
}

/// El punto fijo: el del marco más cercano al nido (coordenadas de la ventana, desde abajo a la izquierda).
func anclas() {
    let nido = CGRect(x: 1300, y: 20, width: 100, height: 118)            // abajo a la derecha
    // una ficha a la izquierda del nido y más arriba: crece desde su esquina de abajo a la derecha (la que da al nido)
    let ficha = CGRect(x: 1000, y: 60, width: 290, height: 200)
    let a = Movimiento.ancla(marco: ficha, nido: nido)
    cerca(Double(a.x), 290, "ficha: su orilla derecha (la del nido)")
    cerca(Double(a.y), Double(nido.midY - ficha.minY), "ficha: a la altura del nido")
    // el panel del nido lo contiene: el punto fijo es el nido mismo
    let panel = CGRect(x: 900, y: 6, width: 514, height: 860)
    let b = Movimiento.ancla(marco: panel, nido: nido)
    cerca(Double(b.x), Double(nido.midX - panel.minX), "panel: el centro del nido (x)")
    cerca(Double(b.y), Double(nido.midY - panel.minY), "panel: el centro del nido (y)")
    // una ventana lejos, arriba a la izquierda: su esquina de abajo a la derecha
    let lejos = CGRect(x: 100, y: 300, width: 900, height: 600)
    let c = Movimiento.ancla(marco: lejos, nido: nido)
    cerca(Double(c.x), 900, "lejos: su orilla derecha")
    cerca(Double(c.y), 0, "lejos: su orilla de abajo")
    // el nido arriba a la izquierda (abre hacia abajo)
    let arriba = CGRect(x: 14, y: 760, width: 100, height: 118)
    let d = Movimiento.ancla(marco: CGRect(x: 120, y: 500, width: 290, height: 200), nido: arriba)
    cerca(Double(d.x), 0, "nido a la izquierda: su orilla izquierda")
    cerca(Double(d.y), 200, "nido arriba: su orilla de arriba")
    // sin nido (o un marco vacío): desde el centro
    let e = Movimiento.ancla(marco: lejos, nido: nil)
    cerca(Double(e.x), 450, "sin nido: el centro (x)")
    cerca(Double(e.y), 300, "sin nido: el centro (y)")
    // de dónde viene: hacia el nido, si el nido queda afuera; con el nido adentro (su panel), solo la escala
    let df = Movimiento.desplazamiento(.entra, marco: ficha, nido: nido)
    verdad(df.x == 8 && df.y == 0, "la ficha (nido a su derecha) viene 8 pt desde el nido: \(df)")
    let ds = Movimiento.desplazamiento(.sale, marco: ficha, nido: nido)
    verdad(ds.x == 6 && ds.y == 0, "y se va 6 pt hacia él: \(ds)")
    let dp = Movimiento.desplazamiento(.entra, marco: panel, nido: nido)
    verdad(dp == .zero, "el panel del nido: sin recorrerse (el nido aparece en su lugar)")
    let dl = Movimiento.desplazamiento(.entra, marco: lejos, nido: nido)
    cerca(Double(hypot(dl.x, dl.y)), 8, "en diagonal: 8 pt en total")
    verdad(dl.x > 0 && dl.y < 0, "hacia el nido (abajo a la derecha)")
    verdad(Movimiento.desplazamiento(.entra, marco: ficha, nido: nido, quieto: true) == .zero, "quieto: nada")
    verdad(Movimiento.desplazamiento(.entra, marco: ficha, nido: nil) == .zero, "sin nido: nada")
    let f = Movimiento.ancla(marco: lejos, nido: CGRect(x: CGFloat.nan, y: 0, width: 1, height: 1))
    cerca(Double(f.x), 450, "un nido raro: el centro")
    // escalar alrededor del ancla la deja quieta
    for s in [0.96, 0.97, 0.985, 0.5] {
        let t = Movimiento.traslado(ancla: a, escala: s)
        cerca(Double(a.x) * s + Double(t.x), Double(a.x), "el ancla no se mueve (x, \(s))")
        cerca(Double(a.y) * s + Double(t.y), Double(a.y), "el ancla no se mueve (y, \(s))")
    }
}

/// La columna de cabecitas: cuándo solo crecen las nuevas y cuándo se desliza.
func cola() {
    verdad(ColaMovida.soloLlegaron(antes: ["a", "b"], ahora: ["a", "b", "c"]), "llegó una al final: solo ella")
    verdad(!ColaMovida.soloLlegaron(antes: ["a", "b"], ahora: ["b", "c"]), "se fue la primera: relevo")
    verdad(!ColaMovida.soloLlegaron(antes: ["a", "b"], ahora: ["a", "b"]), "las mismas (cambió la elegida o «+N»): relevo")
    verdad(!ColaMovida.soloLlegaron(antes: [], ahora: ["a"]), "la primera vez: entra la columna entera")
    verdad(!ColaMovida.soloLlegaron(antes: ["a", "b"], ahora: ["b", "a", "c"]), "otro orden: relevo")
    let r = CGRect(x: 100, y: 100, width: 56, height: 170)
    verdad(ColaMovida.desliza(de: r, a: r.offsetBy(dx: -120, dy: 40)), "mismo tamaño, otro lugar: se desliza")
    verdad(!ColaMovida.desliza(de: r, a: r), "en su lugar: nada")
    verdad(!ColaMovida.desliza(de: r, a: CGRect(x: 100, y: 100, width: 56, height: 227)), "otro tamaño: de una vez (se rearmó)")
    verdad(!ColaMovida.desliza(de: r, a: r.offsetBy(dx: 1500, dy: 0)), "a otra pantalla: de una vez")
    verdad(!ColaMovida.desliza(de: .zero, a: r), "sin marco de antes: de una vez")
}

@main
struct Pruebas {
    static func main() {
        duraciones()
        curvas()
        escalas()
        anclas()
        cola()
        if fallos.isEmpty {
            print("ok \(hechas)")
            exit(0)
        }
        print("FALLAN \(fallos.count) de \(hechas):")
        fallos.forEach { print("  " + $0) }
        exit(1)
    }
}
