// Pruebas de LogicaRecorrido.swift (los recorridos guiados: su forma, su historial y el acomodador), sin XCTest:
//   swiftc -parse-as-library ../Sources/MonitoEscritorio/Logica.swift ../Sources/MonitoEscritorio/LogicaRecorrido.swift \
//          PruebasRecorrido.swift -o /tmp/pr && /tmp/pr
// Imprime «ok N» y sale con 0; si algo falla, dice qué y sale con 1. Lo corre tests/test_monito_recorrido.py.
// La regla que más importa: el acomodador es determinista (misma entrada, mismo dibujo) y nada tapa una marca ni el globo.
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

func marca(_ lugar: Any, _ tipo: String = "anillo", _ etiqueta: String? = nil) -> [String: Any] {
    var m: [String: Any] = ["lugar": lugar, "tipo": tipo]
    if let e = etiqueta { m["etiqueta"] = e }
    return m
}

func paso(_ texto: String, _ marcas: [[String: Any]]) -> [String: Any] { ["texto": texto, "marcas": marcas] }

/// Lo que pinta un recorrido de 3 pasos (el de la tabla dinámica), para el historial y la flecha.
let tres: [PasoGuiado] = [
    PasoGuiado(texto: "Selecciona tus datos [1].", marcas: [MarcaPedida(lugar: .numero(4), tipo: .area, etiqueta: "Tus datos")]),
    PasoGuiado(texto: "Abre «Insertar».", marcas: [MarcaPedida(lugar: .texto("Insertar"), tipo: .anillo, etiqueta: "Insertar")]),
    PasoGuiado(texto: "Arrastra [1] a [2].", marcas: [MarcaPedida(lugar: .texto("Sucursal"), tipo: .circulo, etiqueta: "Sucursal"),
                                                      MarcaPedida(lugar: .texto("Filas"), tipo: .subrayado, etiqueta: "Filas")]),
]

func forma() {
    let (r, e) = Recorrido.leer(["titulo": "Tabla dinámica",
                                 "pasos": [paso("Primero  selecciona\n tus datos.", [marca(4, "area", "Tus datos")]),
                                           paso("Luego «Insertar».", [marca("Insertar")])]])
    igual(e, nil, "un recorrido bueno no trae error")
    igual(r?.titulo, "Tabla dinámica", "su título")
    igual(r?.segundos, 7, "de fábrica, 7 s por paso")
    igual(r?.pasos.count, 2, "dos pasos")
    igual(r?.pasos[0].texto, "Primero selecciona tus datos.", "el texto, en un renglón limpio")
    igual(r?.pasos[0].marcas[0], MarcaPedida(lugar: .numero(4), tipo: .area, etiqueta: "Tus datos"), "por número de leer_ventana")
    igual(r?.pasos[1].marcas[0], MarcaPedida(lugar: .texto("Insertar"), tipo: .anillo, etiqueta: nil), "por texto, sin etiqueta")
    igual(Recorrido.leer(["pasos": [paso("a", [marca(1)])]]).0?.titulo, Recorrido.titulo, "sin título: el de fábrica")
    igual(Recorrido.leer(["pasos": [paso("a", [marca(1)])], "segundos_por_paso": 12]).0?.segundos, 12, "12 s vale")
    igual(Recorrido.leer(["pasos": [paso("a", [marca(1)])], "segundos_por_paso": 5.0]).0?.segundos, 5, "5.0 es 5")
    let largo = "Todos tus datos, de la fila 1 a la 10"
    let et = Recorrido.leer(["pasos": [paso("a", [marca(1, "area", largo)])]]).0?.pasos[0].marcas[0].etiqueta
    igual(et?.count, 24, "la etiqueta, de hasta 24 letras")
    igual(et, String(largo.prefix(23)) + "…", "cortada con «…»")

    // lo que no vale: un error en una frase, y nada que dibujar
    let malos: [([String: Any], String)] = [
        ([:], "pasos"),
        (["pasos": []], "pasos"),
        (["pasos": Array(repeating: paso("a", [marca(1)]), count: 7)], "de 1 a 6"),
        (["pasos": [paso("  ", [marca(1)])]], "paso 1 está vacío"),
        (["pasos": [paso("a", [])]], "paso 1 está vacío"),
        (["pasos": [["texto": "a"]]], "paso 1 está vacío"),
        (["pasos": [paso("a", [marca(1), marca(2), marca(3)])]], "1 o 2 marcas"),
        (["pasos": [paso("a", [marca(1, "flecha")])]], "anillo, area, circulo o subrayado"),
        (["pasos": [paso("a", [marca(""), ])]], "lugar"),
        (["pasos": [paso("a", [marca(0)])]], "lugar"),
        (["pasos": [paso("a", [marca(true)])]], "lugar"),
        (["pasos": [paso("a", [marca(2.5)])]], "lugar"),
        (["pasos": [paso("a", [["lugar": 2, "tipo": "anillo", "x": 10, "y": 20]])]], "coordenadas"),
        (["pasos": [paso("a", [["lugar": 2, "tipo": "anillo", "color": "#f00"]])]], "colores"),
        (["pasos": [paso("a", [marca(1)])], "segundos_por_paso": 4], "de 5 a 12"),
        (["pasos": [paso("a", [marca(1)])], "segundos_por_paso": 13], "de 5 a 12"),
        (["pasos": [paso(String(repeating: "a", count: Recorrido.topeTexto + 1), [marca(1)])]], "4 renglones"),
    ]
    for (args, dice) in malos {
        let (r, e) = Recorrido.leer(args)
        igual(r, nil, "no vale: \(args)")
        verdad((e ?? "").contains(dice), "el error dice «\(dice)»: \(e ?? "—")")
    }
}

func historial() {
    igual(Recorrido.numeros(tres), [[1], [2], [3, 4]], "los números siguen de paso en paso")
    let v0 = Recorrido.visibles(tres, paso: 0)
    igual(v0, [Recorrido.Visible(paso: 0, marca: 0, n: 1, tenue: false)], "el primer paso: solo lo suyo")
    let v1 = Recorrido.visibles(tres, paso: 1)
    igual(v1.map { $0.n }, [1, 2], "el segundo: la de antes y la suya")
    igual(v1.map { $0.tenue }, [true, false], "la de antes, tenue")
    let v2 = Recorrido.visibles(tres, paso: 2)
    igual(v2.map { $0.n }, [2, 3, 4], "máximo 3 a la vista")
    igual(v2.map { $0.tenue }, [true, false, false], "la del paso anterior, tenue")
    // Atrás: el historial es el del paso al que vuelves (nunca lo de un paso más adelante)
    igual(Recorrido.visibles(tres, paso: 1), v1, "volver atrás pinta lo mismo")
    // dos marcas en el paso y dos en el anterior: se queda la última de antes (tenue) y las dos de ahora
    let dobles = [tres[2], tres[2]]
    igual(Recorrido.visibles(dobles, paso: 1).map { $0.n }, [2, 3, 4], "de 4 posibles, las 3 últimas")
    igual(Recorrido.visibles(tres, paso: 9), [], "un paso que no existe: nada")
    // la flecha: entre las dos marcas del paso, o de la anterior a la de ahora
    igual(Recorrido.flecha(v0), nil, "un paso con una marca y sin anterior: sin flecha")
    igual(Recorrido.flecha(v1), ParFlecha(desde: 1, hasta: 2), "de la del paso anterior a la de ahora")
    igual(Recorrido.flecha(v2), ParFlecha(desde: 3, hasta: 4), "entre las dos marcas del paso")
}

// una pantalla como la de una laptop (puntos, arriba-izquierda), con la barra de menús y el Compañero abajo a la derecha
let pantalla = CGRect(x: 0, y: 0, width: 1470, height: 956)
let nido = CGRect(x: 1340, y: 818, width: 100, height: 118)
let globo = CGRect(x: 1100, y: 640, width: 320, height: 170)
let escena = Lienzo(pantalla: pantalla, arriba: 24, ocupados: [nido, globo])

func e(_ n: Int, _ t: TipoMarca, _ r: CGRect, tenue: Bool = false, _ etiqueta: String? = nil) -> EntradaMarca {
    EntradaMarca(n: n, tipo: t, control: r, tenue: tenue, etiqueta: etiqueta, ancho: etiqueta.map { CGFloat($0.count) * 7 + 20 } ?? 0)
}

func cruzan(_ a: CGRect, _ b: CGRect) -> Bool { a.intersects(b) && !a.intersection(b).isEmpty && a.intersection(b).width > 0.01 && a.intersection(b).height > 0.01 }

func acomodador() {
    igual(Acomodador.trazo, 2.5, "trazo de 2.5")
    igual(Acomodador.numero, 24, "número de 24")
    igual(Acomodador.punta, 8, "punta de 8")
    igual(Acomodador.flechaMax, 360, "flecha de hasta 360")

    // las marcas: cada tipo con su holgura; el subrayado, pegado abajo
    let boton = CGRect(x: 300, y: 120, width: 80, height: 28)
    igual(TipoMarca.anillo.caja(boton), boton.insetBy(dx: -5, dy: -5), "anillo: 5 de holgura")
    igual(TipoMarca.area.caja(boton), boton.insetBy(dx: -3, dy: -3), "área: 3")
    igual(TipoMarca.circulo.caja(boton), boton.insetBy(dx: -7, dy: -7), "círculo: 7")
    igual(TipoMarca.subrayado.caja(boton), CGRect(x: 300, y: 147, width: 80, height: 4), "subrayado: una raya bajo el texto")

    // un paso sencillo: marca, número en su esquina, etiqueta abajo
    let d = Acomodador.acomodar([e(1, .anillo, boton, "Insertar")], flecha: nil, en: escena)
    igual(d.marcas.map { $0.n }, [1], "su marca")
    igual(d.marcas.first?.r, boton.insetBy(dx: -5, dy: -5), "donde está el control")
    igual(d.numeros.first?.r, CGRect(x: 295 - 12, y: 115 - 12, width: 24, height: 24), "el número en la esquina de arriba a la izquierda")
    igual(d.etiquetas.first?.lado, "abajo", "la etiqueta, primero abajo")
    igual(d.etiquetas.first?.r.minY, 153 + 8, "a 8 de la marca")
    igual(d.etiquetas.first?.texto, "Insertar", "su texto")
    igual(d.flecha, nil, "una marca: sin flecha")

    // determinista: misma entrada, mismo dibujo (y su JSON también)
    let entrada = [e(2, .area, CGRect(x: 120, y: 300, width: 420, height: 240), tenue: true),
                   e(3, .circulo, CGRect(x: 700, y: 340, width: 90, height: 24), "Sucursal"),
                   e(4, .subrayado, CGRect(x: 820, y: 520, width: 120, height: 20), "Filas")]
    let a = Acomodador.acomodar(entrada, flecha: ParFlecha(desde: 3, hasta: 4), en: escena)
    let b = Acomodador.acomodar(entrada, flecha: ParFlecha(desde: 3, hasta: 4), en: escena)
    igual(a, b, "mismo pedido, mismo dibujo")
    let ja = try? JSONSerialization.data(withJSONObject: a.json(color: "#ffd28d"), options: [.sortedKeys])
    let jb = try? JSONSerialization.data(withJSONObject: b.json(color: "#ffd28d"), options: [.sortedKeys])
    igual(ja, jb, "y el mismo JSON")
    verdad(ja != nil, "el JSON se arma")
    igual(a.marcas.map { $0.tenue }, [true, false, false], "la de antes, tenue")
    igual(a.etiquetas.map { $0.n }, [3, 4], "etiquetas solo para las de ahora")
    verdad(a.flecha != nil, "la flecha entre las dos marcas del paso")
    if let f = a.flecha {
        igual(f.desde, 3, "desde la primera")
        igual(f.hasta, 4, "hasta la segunda")
        verdad(f.largo <= 360, "de hasta 360")
        let A = TipoMarca.circulo.caja(entrada[1].control), B = TipoMarca.subrayado.caja(entrada[2].control)
        verdad(!A.contains(f.p1) && !B.contains(f.p2), "de borde a borde (no sale del centro)")
    }

    // nada tapa una marca ni el globo: números, etiquetas y flecha nunca encima de otra marca ni del Compañero
    for x in [a, d] {
        let marcas = x.marcas.map { $0.r }
        for n in x.numeros {
            let propia = x.marcas.first { $0.n == n.n }!.r
            for m in marcas where m != propia { verdad(!cruzan(n.r, m), "el número \(n.n) no tapa otra marca") }
            for o in escena.ocupados { verdad(!cruzan(n.r, o), "el número \(n.n) no tapa al Compañero") }
        }
        for l in x.etiquetas {
            for m in marcas { verdad(!cruzan(l.r, m), "la etiqueta \(l.n) no tapa una marca") }
            for o in escena.ocupados { verdad(!cruzan(l.r, o), "la etiqueta \(l.n) no tapa al Compañero") }
            verdad(pantalla.insetBy(dx: Acomodador.margen, dy: Acomodador.margen).contains(l.r), "la etiqueta \(l.n), dentro de la pantalla")
        }
    }

    // lugares en orden de preferencia: si abajo no cabe (el borde de la pantalla), arriba; si tampoco, derecha; luego izquierda
    let alPie = Acomodador.acomodar([e(1, .anillo, CGRect(x: 200, y: 920, width: 80, height: 24), "Guardar")], flecha: nil, en: escena)
    igual(alPie.etiquetas.first?.lado, "arriba", "al pie de la pantalla: arriba")
    let enLaBarra = Acomodador.acomodar([e(1, .anillo, CGRect(x: 200, y: 2, width: 60, height: 20), "Formato")], flecha: nil, en: escena)
    igual(enLaBarra.etiquetas.first?.lado, "abajo", "en la barra de menús: abajo")
    verdad(pantalla.contains(enLaBarra.numeros.first?.r ?? .null), "el número, dentro de la pantalla (a un lado: arriba no cabe)")
    igual(enLaBarra.numeros.first?.lado, "izquierda", "arriba no cabe: a su izquierda")
    // abajo y arriba tapados por otras marcas: derecha
    let entre = Acomodador.acomodar([e(1, .area, CGRect(x: 400, y: 380, width: 200, height: 30)),
                                     e(2, .area, CGRect(x: 400, y: 450, width: 200, height: 30), "Ventas"),
                                     e(3, .area, CGRect(x: 400, y: 520, width: 200, height: 30))], flecha: nil, en: escena)
    igual(entre.etiquetas.first?.lado, "derecha", "abajo y arriba ocupados: a la derecha")
    let pegada = Acomodador.acomodar([e(1, .area, CGRect(x: 1250, y: 380, width: 200, height: 30)),
                                      e(2, .area, CGRect(x: 1250, y: 450, width: 200, height: 30), "Ventas"),
                                      e(3, .area, CGRect(x: 1250, y: 520, width: 200, height: 30))], flecha: nil, en: escena)
    igual(pegada.etiquetas.first?.lado, "izquierda", "y si a la derecha no cabe, a la izquierda")
    // la que está detrás del Compañero no se dibuja (lo dice en sus notas)
    let tapada = Acomodador.acomodar([e(1, .anillo, CGRect(x: 1360, y: 850, width: 40, height: 30), "Atrás")], flecha: nil, en: escena)
    igual(tapada.marcas.count, 0, "detrás del Compañero: no se dibuja")
    verdad(!tapada.notas.isEmpty, "y lo dice")

    // la flecha: si es de más de 360, no se dibuja
    let lejos = Acomodador.acomodar([e(1, .anillo, CGRect(x: 40, y: 100, width: 60, height: 24), tenue: true),
                                     e(2, .anillo, CGRect(x: 900, y: 600, width: 60, height: 24))],
                                    flecha: ParFlecha(desde: 1, hasta: 2), en: escena)
    igual(lejos.flecha, nil, "muy larga: no se dibuja")
    verdad(lejos.notas.contains { $0.contains("larga") }, "y lo dice")
    // si cruzaría otra marca, no se dibuja
    let cruza = Acomodador.acomodar([e(1, .anillo, CGRect(x: 100, y: 400, width: 60, height: 24), tenue: true),
                                     e(5, .area, CGRect(x: 230, y: 360, width: 40, height: 110)),
                                     e(2, .anillo, CGRect(x: 360, y: 400, width: 60, height: 24))],
                                    flecha: ParFlecha(desde: 1, hasta: 2), en: escena)
    igual(cruza.flecha, nil, "cruzaría otra marca: no se dibuja")
    verdad(cruza.notas.contains { $0.contains("cruzaría") }, "y lo dice")
    // una que sí: corta, sin nada en medio, con su curva suave fija (hacia arriba de la línea)
    let bien = Acomodador.acomodar([e(1, .anillo, CGRect(x: 100, y: 400, width: 60, height: 24), tenue: true),
                                    e(2, .anillo, CGRect(x: 360, y: 400, width: 60, height: 24))],
                                   flecha: ParFlecha(desde: 1, hasta: 2), en: escena)
    if let f = bien.flecha {
        verdad(f.c.y < min(f.p1.y, f.p2.y), "la curva va hacia arriba")
        igual(f.p1.x, 165 + Acomodador.hueco, "sale del borde derecho de la primera")
        igual(f.p2.x, 355 - Acomodador.hueco, "llega al borde izquierdo de la segunda")
    } else { verdad(false, "la flecha corta se dibuja") }
    // la flecha entre marcas que ya no están (se ocultaron): no se dibuja
    igual(Acomodador.acomodar([e(2, .anillo, boton)], flecha: ParFlecha(desde: 1, hasta: 2), en: escena).flecha, nil, "sin su otra marca, sin flecha")

    // un menú y su opción de abajo («Insertar» → «Tabla dinámica»): «abajo», la etiqueta de la primera quedaría en el
    // camino de la flecha. Se va al siguiente lugar libre (arriba) y la flecha sale sin cruzar ninguna etiqueta
    let apiladas = Acomodador.acomodar([e(1, .anillo, CGRect(x: 400, y: 314, width: 90, height: 14), "Insertar"),
                                        e(2, .anillo, CGRect(x: 400, y: 420, width: 90, height: 14), "Tabla dinámica")],
                                       flecha: ParFlecha(desde: 1, hasta: 2), en: escena)
    igual(apiladas.etiquetas.first { $0.n == 1 }?.lado, "arriba", "la etiqueta de la primera deja libre el camino de la flecha")
    igual(apiladas.etiquetas.first { $0.n == 2 }?.lado, "abajo", "la de la segunda, abajo (no estorba)")
    if let f = apiladas.flecha {
        for l in apiladas.etiquetas {
            for q in Acomodador.camino((f.p1, f.c, f.p2, f.largo)) { verdad(!cruzan(q, l.r), "la flecha no cruza la etiqueta \(l.n)") }
        }
    } else { verdad(false, "con la etiqueta fuera del camino, la flecha sale: \(apiladas.notas)") }
    // y si su etiqueta no tiene otro lugar (arriba, la barra de menús; a la derecha, otra marca; a la izquierda, la
    // orilla), queda abajo: su propia etiqueta también estorba (como en la referencia), así que la flecha no se dibuja
    let sinLugar = Acomodador.acomodar([e(1, .area, CGRect(x: 130, y: 30, width: 60, height: 20), tenue: true),
                                        e(2, .anillo, CGRect(x: 20, y: 36, width: 90, height: 14), "Insertar"),
                                        e(3, .anillo, CGRect(x: 20, y: 140, width: 90, height: 14), "Tabla dinámica")],
                                       flecha: ParFlecha(desde: 2, hasta: 3), en: escena)
    igual(sinLugar.etiquetas.first { $0.n == 2 }?.r, CGRect(x: 15, y: 63, width: 76, height: 24), "su etiqueta, abajo (no había otro lugar)")
    igual(sinLugar.flecha, nil, "cruzaría la etiqueta de su propia marca: no se dibuja")
    verdad(sinLugar.notas.contains { $0.contains("cruzaría") }, "y lo dice: \(sinLugar.notas)")

    // un subrayado de 4 de alto atravesado en el camino de una flecha larga, justo entre dos de las 24 muestras de antes:
    // no se cuela (se muestrea según el largo)
    let delgado = Acomodador.acomodar([e(1, .subrayado, CGRect(x: 380, y: 251.5, width: 90, height: 20), tenue: true),
                                       e(2, .anillo, CGRect(x: 400, y: 100, width: 90, height: 14)),
                                       e(3, .anillo, CGRect(x: 400, y: 420, width: 90, height: 14))],
                                      flecha: ParFlecha(desde: 2, hasta: 3), en: escena)
    igual(delgado.marcas.count, 3, "las tres marcas se dibujan")
    igual(delgado.flecha, nil, "cruzaría el subrayado: no se dibuja")

    // un anillo dentro de un área (una celda de la tabla que se marcó antes): ninguno de los 6 lugares de su número está
    // libre. El número no cae encima del área: si no hay lugar, no se pinta (y se dice)
    let adentro = Acomodador.acomodar([e(1, .area, CGRect(x: 200, y: 200, width: 400, height: 300), tenue: true),
                                       e(2, .anillo, CGRect(x: 380, y: 340, width: 40, height: 16), "Esta celda")],
                                      flecha: nil, en: escena)
    let area = adentro.marcas.first { $0.n == 1 }!.r
    for n in adentro.numeros where n.n == 2 { verdad(!cruzan(n.r, area), "el número 2 no tapa el área: \(n.r)") }
    verdad(adentro.numeros.contains { $0.n == 1 }, "el número del área sí tiene su esquina")
    verdad(!adentro.numeros.contains { $0.n == 2 } && adentro.notas.contains { $0.contains("número de la marca 2") },
           "sin lugar, el número 2 no se pinta y se dice: \(adentro.notas)")
}

// La sonda, como la de la revisión del advisor: miles de casos al azar con una semilla fija (siempre los mismos). En
// cada uno: misma entrada, mismo dibujo, y lo que prometen las reglas, medido con cuidado: ningún número ni etiqueta tapa
// otra marca, otro número, otra etiqueta ni al Compañero; todo dentro de la pantalla; y la flecha, de hasta 360, no
// cruza nada (ni la etiqueta de su propia marca ni un subrayado delgado), punto por punto.
struct Semilla {
    var s: UInt64
    mutating func sig() -> UInt64 {                                     // splitmix64
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func real(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * CGFloat(Double(sig() >> 11) / Double(UInt64(1) << 53)) }
    mutating func entero(_ n: Int) -> Int { Int(sig() % UInt64(n)) }
}

var resumenSonda = ""

func adentroDe(_ p: CGPoint, _ r: CGRect) -> Bool { r.minX < p.x && p.x < r.maxX && r.minY < p.y && p.y < r.maxY }

func sonda() {
    var g = Semilla(s: 20_261_129)
    var flechas = 0, numeros = 0, etiquetas = 0
    var malos: [String] = []
    func mal(_ s: String) { if malos.count < 10 { malos.append(s) } }
    let tipos = TipoMarca.allCases
    let casos = 20_000
    for caso in 0..<casos {
        // una pantalla y el Compañero (el nido y, a veces, su globo) en la esquina de abajo a la derecha
        let W = g.real(900, 1800).rounded(), H = g.real(600, 1100).rounded()
        let pant = CGRect(x: 0, y: 0, width: W, height: H)
        let nidoS = CGRect(x: W - 130, y: H - 138, width: 100, height: 118)
        let ocupados = g.entero(2) == 0 ? [nidoS] : [nidoS, CGRect(x: W - 380, y: H - 330, width: 320, height: 180)]
        let lienzo = Lienzo(pantalla: pant, arriba: 24, ocupados: ocupados)
        let cuantas = 1 + g.entero(3)
        var entrada: [EntradaMarca] = []
        var antes: CGRect? = nil
        for k in 0..<cuantas {
            let t = tipos[g.entero(tipos.count)]
            let w = g.real(14, 320).rounded(), h = g.real(12, t == .subrayado ? 24 : 80).rounded()
            var x = g.real(-20, W - w + 20).rounded(), y = g.real(0, H - h).rounded()
            if let p = antes, g.entero(3) != 0 {                       // juntas: apiladas (un menú y su opción) o lado a lado
                if g.entero(2) == 0 { x = p.minX + g.real(-30, 30).rounded(); y = p.maxY + g.real(4, 90).rounded() }
                else { x = p.maxX + g.real(4, 200).rounded(); y = p.minY + g.real(-30, 30).rounded() }
            }
            let c = CGRect(x: x, y: y, width: w, height: h)
            antes = c
            let tenue = k == 0 && (cuantas == 3 || (cuantas == 2 && g.entero(2) == 0))
            let et: String? = tenue || g.entero(4) == 0 ? nil : String(repeating: "a", count: 1 + g.entero(24))
            entrada.append(e(k + 1, t, c, tenue: tenue, et))
        }
        let par: ParFlecha? = cuantas >= 2 ? ParFlecha(desde: cuantas - 1, hasta: cuantas) : nil
        let a = Acomodador.acomodar(entrada, flecha: par, en: lienzo)
        if a != Acomodador.acomodar(entrada, flecha: par, en: lienzo) { mal("caso \(caso): misma entrada, otro dibujo") }
        let marcas = a.marcas
        numeros += a.numeros.count
        etiquetas += a.etiquetas.count
        for m in marcas where ocupados.contains(where: { cruzan(m.r, $0) }) { mal("caso \(caso): la marca \(m.n), sobre el Compañero") }
        for (i, n) in a.numeros.enumerated() {
            for m in marcas where m.n != n.n && cruzan(n.r, m.r) { mal("caso \(caso): el número \(n.n) tapa la marca \(m.n)") }
            for o in ocupados where cruzan(n.r, o) { mal("caso \(caso): el número \(n.n) tapa al Compañero") }
            for o in a.numeros[(i + 1)...] where cruzan(n.r, o.r) { mal("caso \(caso): los números \(n.n) y \(o.n), encimados") }
            if !pant.contains(n.r) { mal("caso \(caso): el número \(n.n), fuera de la pantalla") }
        }
        for (i, l) in a.etiquetas.enumerated() {
            for m in marcas where cruzan(l.r, m.r) { mal("caso \(caso): la etiqueta \(l.n) tapa la marca \(m.n)") }
            for n in a.numeros where cruzan(l.r, n.r) { mal("caso \(caso): la etiqueta \(l.n) tapa el número \(n.n)") }
            for o in ocupados where cruzan(l.r, o) { mal("caso \(caso): la etiqueta \(l.n) tapa al Compañero") }
            for o in a.etiquetas[(i + 1)...] where cruzan(l.r, o.r) { mal("caso \(caso): las etiquetas \(l.n) y \(o.n), encimadas") }
            if !pant.insetBy(dx: Acomodador.margen, dy: Acomodador.margen).contains(l.r) { mal("caso \(caso): la etiqueta \(l.n), fuera") }
        }
        if let f = a.flecha {
            flechas += 1
            if f.largo > Acomodador.flechaMax { mal("caso \(caso): flecha de \(f.largo)") }
            guard let A = marcas.first(where: { $0.n == f.desde })?.r, let B = marcas.first(where: { $0.n == f.hasta })?.r else {
                mal("caso \(caso): una flecha sin sus dos marcas"); continue
            }
            // lo único que no estorba: sus dos marcas y los números pegados a ellas (su esquina)
            var estorba = ocupados + marcas.filter { $0.n != f.desde && $0.n != f.hasta }.map { $0.r } + a.etiquetas.map { $0.r }
            estorba += a.numeros.filter { n in
                !((n.n == f.desde && Acomodador.cruza(n.r, A, 2)) || (n.n == f.hasta && Acomodador.cruza(n.r, B, 2)))
            }.map { $0.r }
            let pasos = Int(f.largo * 2) + 8
            for i in 0...pasos {
                let t = CGFloat(i) / CGFloat(pasos), u = 1 - t
                let p = CGPoint(x: u * u * f.p1.x + 2 * u * t * f.c.x + t * t * f.p2.x, y: u * u * f.p1.y + 2 * u * t * f.c.y + t * t * f.p2.y)
                if let o = estorba.first(where: { adentroDe(p, $0) }) { mal("caso \(caso): la flecha \(f.desde)→\(f.hasta) cruza \(o) en \(p)"); break }
                if !pant.contains(p) { mal("caso \(caso): la flecha sale de la pantalla"); break }
            }
        }
    }
    resumenSonda = "sonda: \(casos) casos, \(flechas) flechas, \(numeros) números, \(etiquetas) etiquetas, \(malos.count) fallas"
    verdad(malos.isEmpty, "la sonda (\(casos) casos, \(flechas) flechas, \(numeros) números, \(etiquetas) etiquetas): "
           + malos.joined(separator: " · "))
    verdad(flechas > 1500 && numeros > 20_000 && etiquetas > 10_000, "la sonda dibuja de verdad: \(flechas) flechas, \(numeros) números, \(etiquetas) etiquetas")
}

// Las otras ventanas del Compañero (la ficha de permiso y su columna de cabecitas, la ventana grande, la pizarra) cuentan
// como ocupadas, igual que la burbuja y el nido: ninguna marca de un recorrido se pinta encima de ellas.
func ventanasPropias() {
    let h0: CGFloat = 956
    let fichaAK = CGRect(x: 1010, y: 26, width: 320, height: 230)              // AppKit (y hacia arriba): junto al nido
    let fichaG = CGRect(x: 1010, y: 956 - 26 - 230, width: 320, height: 230)    // la misma, en la pantalla
    let z = ZonasCompanero.juntar(burbuja: [nido], ventanas: [fichaAK, .zero], altoPrincipal: h0)
    igual(z.count, 2, "el nido y la ficha (lo vacío no cuenta)")
    verdad(z.contains(fichaG.insetBy(dx: -ZonasCompanero.aire, dy: -ZonasCompanero.aire)), "la ficha, en la pantalla y con su aire: \(z)")
    verdad(z.contains(nido.insetBy(dx: -ZonasCompanero.aire, dy: -ZonasCompanero.aire)), "y el nido, con el mismo aire")
    let lienzo = Lienzo(pantalla: pantalla, arriba: 24, ocupados: z)
    // un botón que quedó debajo de la ficha: su marca no se pinta encima (ni su etiqueta «Solo lectura») y se dice
    let debajo = Acomodador.acomodar([e(1, .anillo, CGRect(x: 1100, y: 760, width: 80, height: 24), "Solo lectura")], flecha: nil, en: lienzo)
    igual(debajo.marcas.count, 0, "debajo de la ficha: no se dibuja")
    igual(debajo.etiquetas.count + debajo.numeros.count, 0, "ni su número ni su etiqueta")
    verdad(debajo.notas.contains { $0.contains("detrás del Compañero") }, "y lo dice: \(debajo.notas)")
    // uno junto a la ficha: se dibuja, pero su etiqueta larga no cae encima de ella (abajo la taparía: va arriba)
    let junto = Acomodador.acomodar([e(1, .anillo, CGRect(x: 930, y: 690, width: 70, height: 24), "Solo lectura, sin riesgo")],
                                    flecha: nil, en: lienzo)
    igual(junto.marcas.count, 1, "junto a la ficha sí se dibuja")
    igual(junto.etiquetas.first?.lado, "arriba", "abajo taparía la ficha: arriba")
    for p in junto.numeros.map({ $0.r }) + junto.etiquetas.map({ $0.r }) + junto.marcas.map({ $0.r }) {
        verdad(!cruzan(p, fichaG), "nada encima de la ficha: \(p)")
    }
    // y lo que dejó de verse, el agente lo sabe al terminar
    verdad(Recorrido.alTerminar(.termino, titulo: "x", paso: 0, de: 1, ocultas: ["«Solo lectura» (paso 1)"]).contains("«Solo lectura» (paso 1)"),
           "lo que no se pintó se le dice al agente")
}

func quieta() {
    igual(Quieta.espera, 0.32, "se vuelve a medir a los 320 ms")
    let a: [CGRect?] = [CGRect(x: 10, y: 10, width: 50, height: 20), nil]
    verdad(Quieta.igual(a, a), "lo mismo: quieta")
    verdad(Quieta.igual(a, [CGRect(x: 10.6, y: 9.5, width: 50, height: 20), nil]), "menos de un punto: quieta")
    verdad(!Quieta.igual(a, [CGRect(x: 30, y: 10, width: 50, height: 20), nil]), "se movió: no")
    verdad(!Quieta.igual(a, [CGRect(x: 10, y: 10, width: 50, height: 20), CGRect(x: 0, y: 0, width: 5, height: 5)]), "apareció: no")
    verdad(!Quieta.igual(a, [nil, nil]), "desapareció: no")
    verdad(!Quieta.igual(a, [nil]), "otra cantidad: no")

    // mientras el paso está a la vista: si algo se movió (o reapareció), no se dibuja a medio desplazamiento: se apaga
    // y se espera a la pantalla quieta; si solo desapareció algo o cambió lo del Compañero, se acomoda ya
    let b: [CGRect?] = [CGRect(x: 10, y: 10, width: 50, height: 20), CGRect(x: 100, y: 200, width: 40, height: 20)]
    igual(Quieta.vistazo(antes: b, ahora: b, zonasIguales: true), .igual, "nada cambió: nada")
    igual(Quieta.vistazo(antes: b, ahora: b, zonasIguales: false), .reacomodar, "salió una ficha: se acomoda ya")
    igual(Quieta.vistazo(antes: b, ahora: [b[0], nil], zonasIguales: true), .reacomodar, "desapareció: se oculta ya")
    igual(Quieta.vistazo(antes: b, ahora: [b[0], CGRect(x: 100, y: 260, width: 40, height: 20)], zonasIguales: true), .esperar,
          "se movió: se apaga y se espera a la pantalla quieta")
    igual(Quieta.vistazo(antes: [b[0], nil], ahora: b, zonasIguales: true), .esperar, "reapareció: también se espera")
    igual(Quieta.vistazo(antes: b, ahora: [b[0], b[1]!.offsetBy(dx: 0.5, dy: 0)], zonasIguales: true), .igual, "menos de un punto: quieta")
    verdad(Quieta.intentosSiguiendo > Quieta.intentos, "siguiendo un control, se espera más a que quede quieto")
    // una marca tomada del texto de una foto vale mientras no se haya desplazado nada desde la foto
    verdad(Quieta.fotoVigente(desdeFoto: 5, ultimoDesplazamiento: 30), "se desplazó antes de la foto: vale")
    verdad(!Quieta.fotoVigente(desdeFoto: 5, ultimoDesplazamiento: 1), "se desplazó después de la foto: se oculta")
}

func candado() {
    verdad(Candado.conTurno.contains("recorrido"), "el recorrido va con turno, como senalar")
    verdad(Candado.revisar("recorrido", turno: nil, pedido: nil, ahora: Date()) != nil, "sin turno abierto no se enseña nada")
    let t = TurnoAbierto(id: String(repeating: "t", count: 32), desde: Date(), agente: "luna")
    igual(Candado.revisar("recorrido", turno: t, pedido: t.id, ahora: Date()), nil, "con su turno, sí")
}

func textos() {
    let fin = Recorrido.alTerminar(.termino, titulo: "Tabla dinámica", paso: 2, de: 3, ocultas: [])
    verdad(fin.contains("terminó") && fin.contains("No hizo clic"), "terminó: lo dice y que no hizo clic: \(fin)")
    let tope = Recorrido.alTerminar(.sigue(pausa: true), titulo: "Tabla dinámica", paso: 1, de: 3, ocultas: [])
    verdad(tope.contains("sigue a la vista") && tope.contains("paso 2 de 3") && tope.contains("pausa"), "el tope: sigue, en qué paso y en pausa: \(tope)")
    let cortado = Recorrido.alTerminar(.cortado, titulo: "x", paso: 0, de: 3, ocultas: [])
    verdad(cortado.contains("interrumpió") && cortado.contains("paso 1 de 3"), "cortado: hasta dónde llegó: \(cortado)")
    let oculta = Recorrido.alTerminar(.termino, titulo: "x", paso: 2, de: 3, ocultas: ["«Filas» (paso 3)"])
    verdad(oculta.contains("«Filas» (paso 3)"), "lo que se ocultó, se dice: \(oculta)")
    // lo quitó el socio (✕, «Parar todo»), escondió al Compañero o empezó una llamada: se dice por qué y cómo seguir
    let esc = Recorrido.alTerminar(.quitado(.escondido), titulo: "Tabla dinámica", paso: 1, de: 3, ocultas: [])
    verdad(esc.contains("escondió al Compañero") && esc.contains("chat") && esc.contains("paso 2 de 3") && esc.contains("No hizo clic"), esc)
    verdad(!FinRecorrido.quitado(.escondido).ok && FinRecorrido.termino.ok && !FinRecorrido.cortado.ok, "escondido no es «ok»")
    igual(FinRecorrido.quitado(.escondido).clave, "escondido", "la bitácora dice por qué")
    let llamada = Recorrido.alTerminar(.quitado(.llamada), titulo: "Tabla dinámica", paso: 0, de: 3, ocultas: [])
    verdad(llamada.contains("llamada") && llamada.contains("quité el recorrido") && llamada.contains("chat"), llamada)
    verdad(!FinRecorrido.quitado(.llamada).ok, "quitado por una llamada no es «ok»")
    let cerrado = Recorrido.alTerminar(.quitado(.cerrado), titulo: "Tabla dinámica", paso: 1, de: 6, ocultas: [])
    verdad(cerrado.contains("cerró el recorrido") && cerrado.contains("paso 2 de 6") && cerrado.contains("No lo repitas"), cerrado)
    verdad(FinRecorrido.quitado(.cerrado).ok, "cerrarlo el socio es «ok»: sí lo enseñó")
    let parar = Recorrido.alTerminar(.quitado(.parar), titulo: "Tabla dinámica", paso: 0, de: 3, ocultas: [])
    verdad(parar.contains("paró todo") && !FinRecorrido.quitado(.parar).ok, parar)
    // con el Compañero escondido (o en una llamada) no se dibuja nada y se le dice al agente que lo explique en el chat
    verdad(Recorrido.callado(oculto: true, silencio: nil)?.contains("escondido") == true, "escondido: no se dibuja")
    verdad(Recorrido.callado(oculto: true, silencio: nil)?.contains("chat") == true, "y se explica en el chat")
    verdad(Recorrido.callado(oculto: false, silencio: "llamada")?.contains("llamada") == true, "en una llamada, tampoco")
    igual(Recorrido.callado(oculto: false, silencio: nil), nil, "a la vista y sin llamada: sí se dibuja")
    let no = Recorrido.noEncontrados([(2, "«Insertar»"), (3, "el 14")])
    verdad(no.contains("Paso 2: no encontré «Insertar»") && no.contains("Paso 3: no encontré el 14") && no.contains("No dibujé nada"), "los que no se encuentran: \(no)")
}

@main
struct Pruebas {
    static func main() {
        forma()
        historial()
        acomodador()
        sonda()
        ventanasPropias()
        quieta()
        textos()
        candado()
        if fallos.isEmpty {
            print("ok \(hechas)")
            print(resumenSonda)
            exit(0)
        }
        print("FALLAN \(fallos.count) de \(hechas):")
        fallos.forEach { print("  " + $0) }
        exit(1)
    }
}
