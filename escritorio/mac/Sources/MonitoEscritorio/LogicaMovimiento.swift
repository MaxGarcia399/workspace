// El lenguaje de movimiento del Compañero en la Mac: el MISMO de su burbuja (escritorio/web/src/10_escritorio.css).
//
//   · Entra con un ease-out suave (sin rebote que brinque), más la opacidad, y crece desde el nido: el punto fijo de la
//     escala es el de la ventana más cercano al nido.
//   · Sale más corto, con ease-in, hacia el nido.
//   · Solo se anima la opacidad de la ventana y la escala de su capa (compositor): nunca el marco de la ventana, que
//     haría que su página se volviera a acomodar en cada cuadro.
//   · Con «Reducir movimiento» del sistema: un fundido corto, sin escala.
// Aquí solo los números y la geometría (Foundation): se prueba suelta (Pruebas/PruebasMovimiento.swift). Lo de AppKit
// (las ventanas, sus capas y sus turnos) vive en Movimiento.swift.
import CoreGraphics
import Foundation

enum Movimiento {
    /// Los cuatro pasos del lenguaje: lo grande (una ventana, la ficha, la pizarra, el nido al volver) y lo chico (las
    /// cabecitas, «+N», la siguiente ficha, la cajita de un dato).
    enum Paso: String, CaseIterable {
        case entra, entraChica, sale, saleChica
    }

    // MARK: duraciones (en segundos; las de la burbuja, --wsm-entra / --wsm-entra-chica / --wsm-sale / --wsm-sale-chica)
    static let entra: Double = 0.24
    static let entraChica: Double = 0.20
    static let sale: Double = 0.16
    static let saleChica: Double = 0.14
    /// «Reducir movimiento»: todo es un fundido así de corto, sin escala.
    static let fundidoQuieto: Double = 0.10

    // MARK: escalas
    /// De dónde crece lo que entra y hasta dónde se encoge lo que sale (desde el nido).
    static let escalaEntra: Double = 0.96
    static let escalaSale: Double = 0.97
    /// La ventana grande se escala menos: en puntos, lo mismo que una ficha (4 % de 980 serían 39 pt).
    static let escalaVentana: Double = 0.985
    /// Una cabecita que llega a la columna.
    static let escalaCabecita: Double = 0.8
    /// Lo que entra viene de este tanto hacia el nido (y lo que sale se va este tanto hacia él), en puntos: los de la
    /// burbuja (+8 px al entrar, +6 al salir).
    static let desplazaEntra: Double = 8
    static let desplazaSale: Double = 6

    // MARK: curvas (los puntos de control de una cúbica, como en CSS: x1, y1, x2, y2)
    /// Ease-out con un resorte apenas (se pasa menos de 1 %: no brinca), --wsm-resorte de la burbuja.
    static let curvaEntra: [Double] = [0.2, 0.9, 0.3, 1.04]
    /// Ease-in: se va acelerando, --wsm-cae de la burbuja.
    static let curvaSale: [Double] = [0.4, 0.0, 1.0, 1.0]

    static func entrando(_ p: Paso) -> Bool { p == .entra || p == .entraChica }

    static func duracion(_ p: Paso, quieto: Bool = false) -> Double {
        if quieto { return fundidoQuieto }
        switch p {
        case .entra: return entra
        case .entraChica: return entraChica
        case .sale: return sale
        case .saleChica: return saleChica
        }
    }

    static func curva(_ p: Paso) -> [Double] { entrando(p) ? curvaEntra : curvaSale }

    /// La escala de donde entra (o hacia donde sale). `grande`: la ventana grande. Quieto: ninguna (1).
    static func escala(_ p: Paso, grande: Bool = false, quieto: Bool = false) -> Double {
        if quieto { return 1 }
        if grande { return escalaVentana }
        return entrando(p) ? escalaEntra : escalaSale
    }

    /// El punto fijo de la escala, en coordenadas de la ventana (AppKit: desde abajo a la izquierda): el punto del
    /// marco más cercano al centro del nido. Una ficha junto al nido crece desde la esquina que le da; una ventana
    /// lejos, desde su orilla del lado del nido. Sin nido, desde el centro.
    static func ancla(marco: CGRect, nido: CGRect?) -> CGPoint {
        guard let n = nido, marco.width > 0, marco.height > 0, n.midX.isFinite, n.midY.isFinite else {
            return CGPoint(x: marco.width / 2, y: marco.height / 2)
        }
        let x = min(max(n.midX, marco.minX), marco.maxX) - marco.minX
        let y = min(max(n.midY, marco.minY), marco.maxY) - marco.minY
        return CGPoint(x: x, y: y)
    }

    /// Hacia dónde se recorre lo que entra (viene de ahí) o lo que sale (se va hacia ahí): hacia el nido cuando el nido
    /// queda fuera del marco (una ficha, una ventana); con el nido adentro (su propio panel), solo la escala: el nido
    /// aparece en su lugar. Quieto: nada.
    static func desplazamiento(_ p: Paso, marco: CGRect, nido: CGRect?, quieto: Bool = false) -> CGPoint {
        guard !quieto, let n = nido, n.midX.isFinite, n.midY.isFinite, marco.width > 0, marco.height > 0 else { return .zero }
        let d = entrando(p) ? desplazaEntra : desplazaSale
        let sx: Double = n.midX > marco.maxX ? 1 : (n.midX < marco.minX ? -1 : 0)
        let sy: Double = n.midY > marco.maxY ? 1 : (n.midY < marco.minY ? -1 : 0)
        if sx == 0 && sy == 0 { return .zero }
        let k = sx != 0 && sy != 0 ? d / 2.0.squareRoot() : d
        return CGPoint(x: sx * k, y: sy * k)
    }

    /// Escalar `s` alrededor de `p` es escalar alrededor del origen y recorrerse esto (x' = s·x + t): `p` no se mueve.
    static func traslado(ancla p: CGPoint, escala s: Double) -> CGPoint {
        CGPoint(x: p.x * (1 - s), y: p.y * (1 - s))
    }

    /// La cúbica (x1, y1, x2, y2) evaluada en x ∈ [0, 1] (como la evalúa el navegador): para probar que la curva de
    /// entrada se asienta sin pasarse de 1 y que la de salida empieza despacio.
    static func valor(_ c: [Double], en x: Double) -> Double {
        guard c.count == 4 else { return x }
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }
        func b(_ t: Double, _ p1: Double, _ p2: Double) -> Double {
            let u = 1 - t
            return 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t
        }
        var lo = 0.0, hi = 1.0, t = x
        for _ in 0..<60 {                                      // bisección: la x de la cúbica crece con t
            t = (lo + hi) / 2
            if b(t, c[0], c[2]) < x { lo = t } else { hi = t }
        }
        return b(t, c[1], c[3])
    }
}

/// La columna de cabecitas cuando cambia estando a la vista (Bandeja.swift · pintarCola y colocar).
enum ColaMovida {
    /// ¿Solo llegaron otras al final? Entonces las de antes se quedan donde estaban (la columna crece hacia afuera del
    /// nido) y solo las nuevas crecen y aparecen; si se fue una o cambió el orden, va un relevo (fundido).
    static func soloLlegaron(antes: [String], ahora: [String]) -> Bool {
        !antes.isEmpty && ahora.count > antes.count && Array(ahora.prefix(antes.count)) == antes
    }

    /// ¿La columna, ya a la vista, se recorre deslizándose? Solo si es del mismo tamaño (nada se vuelve a acomodar) y el
    /// salto es de verdad pero no de una pantalla a otra (eso va de una vez).
    static func desliza(de a: CGRect, a b: CGRect, tope: CGFloat = 480) -> Bool {
        guard abs(a.width - b.width) < 0.5, abs(a.height - b.height) < 0.5, a.width > 0 else { return false }
        let d = hypot(b.minX - a.minX, b.minY - a.minY)
        return d > 1 && d <= tope
    }
}
