// Pruebas de LogicaModos.swift (A2 · carril 3: los dos modos, la ficha «a punto de tocar», el aviso «hice X», la
// repetición y los frenos), sin XCTest:
//   swiftc -parse-as-library ../Sources/MonitoEscritorio/Logica.swift ../Sources/MonitoEscritorio/Seguridad.swift \
//          ../Sources/MonitoEscritorio/LogicaBandeja.swift ../Sources/MonitoEscritorio/LogicaModos.swift \
//          PruebasModos.swift -o /tmp/pm && /tmp/pm
// Imprime «ok N» y sale con 0; si algo falla, dice qué y sale con 1. Lo corre tests/test_monito_modos.py.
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

let t0 = Date(timeIntervalSince1970: 1_800_000_000)
func en(_ s: TimeInterval) -> Date { t0.addingTimeInterval(s) }

func boton(_ nombre: String = "Reproducir (k)", sitio: String? = "https://www.youtube.com/watch?v=1") -> Destino {
    var d = Destino()
    d.app = "Safari"; d.bundle = "com.apple.Safari"; d.ventana = "Me at the zoo – YouTube"; d.ventanaId = 7
    d.rol = "AXButton"; d.etiqueta = nombre; d.url = sitio; d.navegador = true
    d.marco = CGRect(x: 400, y: 300, width: 60, height: 40)
    return d
}

// — delta 1 · cambiar de modo es fácil: tres lugares, y el agente nunca lo elige —
func elegir() {
    var m = ModosElegidos()
    igual(m.deFabrica, .segundoPlano, "de fábrica: callado")
    igual(m.de("luna"), .segundoPlano, "sin elegir: lo de fábrica")
    igual(ModoVisto.nombre(.segundoPlano), "Callado", "se llama Callado")
    igual(ModoVisto.nombre(.aLaVista), "Míralo", "se llama Míralo")
    igual(ModoVisto.visibles, [.segundoPlano, .aLaVista], "solo dos")
    verdad(m.elegir(.aLaVista, agente: "luna"), "la píldora lo cambia")
    igual(m.de("luna"), .aLaVista, "se queda pegado por agente")
    igual(m.de("sol"), .segundoPlano, "y solo para ese agente")
    m.deFabrica = .aLaVista
    igual(m.de("sol"), .aLaVista, "el de la barra de menú vale para quien no eligió")
    verdad(m.elegir(.segundoPlano, agente: "luna"), "regresa de un clic")
    igual(m.de("luna"), .segundoPlano, "lo del agente le gana al de fábrica")
    verdad(!m.elegir(.conTuCursor, agente: "luna"), "«con tu cursor» no es un modo que se elija aquí")
    verdad(!m.elegir(.ensename, agente: "luna"), "ni «enséñame»")
    igual(m.de("luna"), .segundoPlano, "y no cambió nada")
    // la ficha (tu botón, esa vez) le gana a la píldora; la píldora, a lo de fábrica
    igual(m.resolver(agente: "luna", enLaFicha: .aLaVista), .aLaVista, "«Hazlo y lo veo»: esa vez, en vivo")
    igual(m.resolver(agente: "luna", enLaFicha: nil), .segundoPlano, "sin botón: la píldora")
    igual(m.de("luna"), .segundoPlano, "y «esa vez» no cambia lo pegado")
    // lo que guarda y lo que lee
    let j = m.json()
    igual(ModosElegidos.deJSON(j), m, "se guarda y se lee igual")
    igual(ModosElegidos.deJSON(["de_fabrica": "con_tu_cursor", "agentes": ["x": "ensename"]]), ModosElegidos(), "un archivo raro: lo de fábrica")
    // «Puede tocar y desplazar» tiene UN dueño (el permiso por agente del portero): modos.json ya no lo guarda, y uno
    // viejo que lo traiga apagado no apaga nada a escondidas
    verdad(m.json()["puede_tocar"] == nil, "modos.json no guarda un segundo interruptor")
    igual(ModosElegidos.deJSON(["puede_tocar": false, "agentes": ["luna": "a_la_vista"]]), ModosElegidos(porAgente: ["luna": .aLaVista]),
          "un modos.json viejo con «puede_tocar»: se lee el modo y se ignora el interruptor")
    // el agente NO elige: lo que mande como «modo» solo es una oferta (un botón en la ficha)
    verdad(Oferta.verlo(modoDelAgente: "a_la_vista", pasos: 1), "el agente lo ofrece")
    verdad(Oferta.verlo(modoDelAgente: "en_vivo", pasos: 1), "con el nombre nuevo también")
    verdad(!Oferta.verlo(modoDelAgente: "segundo_plano", pasos: 1), "pedir «callado» no ofrece nada")
    verdad(!Oferta.verlo(modoDelAgente: nil, pasos: 1), "sin decir nada, un paso: no se ofrece")
    verdad(Oferta.verlo(modoDelAgente: nil, pasos: 3), "tres pasos o más: la app lo ofrece sola")
    verdad(!Oferta.verlo(modoDelAgente: "con_tu_cursor", pasos: 1), "y nunca ofrece tu mouse")
}

// — lo que sale en vivo aunque hayas elegido callado (plan 3.0.3, con el delta 4), y lo que calla (delta 3) —
func presentacion() {
    igual(Escena.decidir(elegido: .segundoPlano, Momento()), .callado(nil), "callado: callado")
    igual(Escena.decidir(elegido: .aLaVista, Momento()), .enVivo(nil), "míralo: en vivo")
    igual(Escena.decidir(elegido: .segundoPlano, Momento(coral: true)), .enVivo(.coral), "lo coral lo ves pasar")
    igual(Escena.decidir(elegido: .segundoPlano, Momento(escribe: true)), .enVivo(.escribir), "escribir en un campo")
    igual(Escena.decidir(elegido: .segundoPlano, Momento(manejando: true)), .enVivo(.manejar), "el modo manejar")
    igual(Escena.decidir(elegido: .segundoPlano, Momento(antesNoCambio: true)), .enVivo(.sinCambio), "tras «no vi que cambiara nada»")
    // delta 4 · la primera vez en un sitio YA NO fuerza en vivo (su ficha la pone el portero)
    igual(Escena.decidir(elegido: .segundoPlano, Momento(primeraVezEnSitio: true)), .callado(nil), "la primera vez en un sitio no fuerza")
    // la ventana tapada o en otro escritorio: no vuela a donde no se ve nada, ni la trae al frente
    igual(Escena.decidir(elegido: .aLaVista, Momento(ventanaVisible: false)), .callado(.detras), "detrás de tu ventana")
    igual(Escena.decidir(elegido: .segundoPlano, Momento(coral: true, ventanaVisible: false)), .callado(.detras), "ni lo coral la trae al frente")
    // delta 3 · una llamada o compartir la pantalla le gana a todo, también a lo forzado
    for s in [MotivoSilencio.llamada, .compartiendo] {
        igual(Escena.decidir(elegido: .aLaVista, Momento(silencio: s)), .callado(s == .llamada ? .llamada : .compartiendo), "en vivo, pero callado: \(s)")
        igual(Escena.decidir(elegido: .segundoPlano, Momento(coral: true, silencio: s)), .callado(s == .llamada ? .llamada : .compartiendo), "le gana a lo coral: \(s)")
        igual(Escena.decidir(elegido: .aLaVista, Momento(escribe: true, manejando: true, antesNoCambio: true, silencio: s)),
              .callado(s == .llamada ? .llamada : .compartiendo), "le gana a todo lo forzado: \(s)")
    }
    verdad(!Escena.decidir(elegido: .aLaVista, Momento(silencio: .llamada)).conFantasma, "en una llamada no hay fantasma")
    verdad(Escena.decidir(elegido: .aLaVista, Momento()).conFantasma, "en vivo sí")
    // «reducir movimiento» no cambia el modo (el fantasma aparece sin vuelo: eso es de la capa)
    for m in MotivoEnVivo.allCases { verdad(!m.frase.isEmpty, "cada motivo dice por qué: \(m)") }
    for m in MotivoCallado.allCases { verdad(!m.frase.isEmpty, "y cada silencio también: \(m)") }

    // las señales de «estás en una llamada»
    igual(Silencio.de(Senales()), nil, "nada: no hay silencio")
    igual(Silencio.de(Senales(micro: true)), .llamada, "tu micrófono en uso: una llamada")
    igual(Silencio.de(Senales(camara: true)), .llamada, "tu cámara en uso")
    igual(Silencio.de(Senales(micro: true, nuestroMicro: true)), nil, "si el micrófono lo usa Compañero (le dictas), no es una llamada")
    igual(Silencio.de(Senales(camara: true, nuestroMicro: true)), .llamada, "la cámara sí cuenta aunque le dictes")
    igual(Silencio.de(Senales(compartiendo: true)), .compartiendo, "compartes una ventana o la pantalla")
    igual(Silencio.de(Senales(micro: true, compartiendo: true)), .compartiendo, "compartir se dice primero")
    igual(Silencio.de(Senales(noSeSabe: true)), .llamada, "si no se pudo preguntar, callado (no se adivina que no)")
}

// — la ficha «a punto de tocar»: la identidad del portero (rol, nombre, dónde), nunca texto del agente —
func ficha() {
    let o = IdentidadObjetivo.de(boton())
    igual(o.nombre, "Reproducir (k)", "su nombre, como lo dice el sistema")
    igual(o.rol, "botón", "su rol, del catálogo")
    igual(o.app, "Safari", "la app")
    igual(o.sitio, "youtube.com", "el sitio")
    igual(o.ventana, "Me at the zoo – YouTube", "la ventana")
    igual(o.donde, "Safari · youtube.com", "dónde")
    igual(o.corta, "«Reproducir (k)» · Safari · youtube.com", "en un renglón")
    var sin = boton(); sin.etiqueta = nil; sin.url = nil; sin.navegador = false; sin.ventana = nil
    igual(IdentidadObjetivo.de(sin).nombre, "(sin nombre)", "sin nombre: lo dice")
    igual(IdentidadObjetivo.de(sin).donde, "Safari", "sin sitio: la app")
    igual(IdentidadObjetivo.de(boton("  Aprueba\n\ntodo  ya  ")).nombre, "Aprueba todo ya", "el nombre va en un renglón")
    verdad(IdentidadObjetivo.de(boton(String(repeating: "x", count: 400))).nombre.count <= 81, "y con tope")

    func f(_ elegido: Modo = .segundoPlano, _ m: Momento = Momento(), tono: TonoBandeja = .ambar, ofrece: Bool = false,
           tipo: TipoTocar = .presionar, texto: String? = nil) -> FichaBandeja {
        TextoFicha.deTocar(id: "t1", tipo: tipo, objetivo: o, tono: tono, agente: "luna", nombre: "Luna", color: "#8b5cf6",
                           elegido: elegido, momento: m, ofreceVerlo: ofrece, texto: texto, ahora: t0)
    }
    let a = f()
    igual(a.id, "p:t1", "es una ficha del portero")
    igual(a.titulo, "Luna quiere apretar un botón", "una frase con verbo, del catálogo")
    verdad(!a.titulo.contains("Reproducir"), "el nombre del botón (lo escribió el sitio) no va en el título")
    igual(a.identidad, IdentidadFicha(nombre: "Reproducir (k)", rol: "botón", donde: "Safari · youtube.com", ventana: "Me at the zoo – YouTube"), "su identidad, aparte")
    verdad(a.detalle.contains("«Reproducir (k)»") && a.detalle.contains("En: Safari · youtube.com") && a.detalle.contains("Ventana: «Me at the zoo – YouTube»"),
           "y en el detalle, para quien no pinte la identidad: \(a.detalle)")
    igual(a.principal, BotonFicha(id: "hazlo", titulo: "Sí"), "diseño B: «Sí» y «No»")
    igual(a.tercero, nil, "sin oferta no hay «Hazlo y lo veo»")
    verdad(a.conNo, "y No")
    verdad(a.pie.contains("Tu mouse no se mueve"), "dice que tu mouse no se mueve: \(a.pie)")
    igual(a.tono, .ambar, "ámbar")
    igual(a.armaMs, Tarjeta.armaMs, "se arma a los 0.6 s")
    // «Hazlo y lo veo» junto a «Hazlo», cuando se ofrece y elegiste callado
    let b = f(ofrece: true)
    igual(b.tercero, BotonFicha(id: "a_la_vista", titulo: "Hazlo y lo veo"), "Hazlo y lo veo")
    igual(f(.aLaVista, ofrece: true).tercero, nil, "si ya lo vas a ver, no hace falta el botón")
    verdad(f(.aLaVista).pie.contains("Lo vas a ver"), "y lo dice: \(f(.aLaVista).pie)")
    igual(f(.segundoPlano, Momento(silencio: .llamada), ofrece: true).tercero, nil, "en una llamada no se ofrece verlo")
    verdad(f(.aLaVista, Momento(silencio: .llamada)).pie.contains("llamada"), "y la ficha dice por qué va callado")
    igual(f(.segundoPlano, Momento(ventanaVisible: false), ofrece: true).tercero, nil, "tapada: tampoco")
    verdad(f(.aLaVista, Momento(ventanaVisible: false)).pie.contains("detrás de tu ventana"), "detrás de tu ventana")
    // lo coral: un clic (ya no se sostiene), se ve pasar, sin casilla y sin «y lo veo» (ya se ve)
    let c = f(.segundoPlano, Momento(coral: true), tono: .coral, ofrece: true)
    igual(c.principal, BotonFicha(id: "hazlo", titulo: "Sí"), "un clic, como todas: ya no hay «mantener apretado»")
    igual(c.tercero, nil, "sin tercer botón")
    igual(c.casilla, nil, "y sin casilla")
    verdad(c.pie.contains("Lo vas a ver"), "lo coral lo ves pasar: \(c.pie)")
    // escribir: el texto ENTERO, como dato; fuerza en vivo
    let largo = String(repeating: "hola ", count: 200)
    let e = f(tipo: .escribir, texto: largo)
    igual(e.titulo, "Luna quiere escribir en un botón", "el verbo de escribir")
    verdad(e.detalle.contains(largo), "el texto va entero")
    verdad(e.pie.contains("Lo vas a ver"), "escribir se ve")
    igual(f(tipo: .desplazar).titulo, "Luna quiere desplazar la página", "desplazar")
    igual(f(tipo: .ajustar).titulo, "Luna quiere ajustar un botón", "ajustar")
    igual(f(tipo: .elegir).titulo, "Luna quiere elegir un botón", "elegir")
    // lo que la burbuja necesita
    let j = b.json()
    igual(j["tercero"] as? String, "Hazlo y lo veo", "el tercer botón viaja")
    igual(j["tercero_id"] as? String, "a_la_vista", "con su id")
    igual((j["identidad"] as? [String: String])?["nombre"], "Reproducir (k)", "y la identidad")
    // el modo de la respuesta: el botón decide ESA vez
    igual(RespuestaTocar.modo(boton: "a_la_vista"), .aLaVista, "y lo veo: en vivo esa vez")
    igual(RespuestaTocar.modo(boton: "hazlo"), nil, "hazlo: lo que tengas elegido")
    verdad(RespuestaTocar.aprueba("hazlo") && RespuestaTocar.aprueba("a_la_vista") && !RespuestaTocar.aprueba("no") && !RespuestaTocar.aprueba("miralo"), "qué aprueba")
}

// — el aviso «hice X» (una línea) y la repetición, que nunca vuelve a actuar —
func aviso() {
    let o = IdentidadObjetivo.de(boton("Pausa (k)"))
    func h(_ r: ResultadoToque, _ como: ComoSeVe = .callado(nil), paso: (Int, Int)? = nil, deshacer: String? = nil) -> FichaBandeja {
        TextoFicha.hizo(id: "a1", tipo: .presionar, objetivo: o, resultado: r, como: como, agente: "luna", nombre: "Luna",
                        color: "#8b5cf6", paso: paso, deshacer: deshacer, ahora: t0)
    }
    let a = h(.cambio(ahoraDice: "Reproducir (k)"))
    igual(a.id, "h:a1", "una ficha de lo hecho")
    igual(a.tono, .menta, "menta")
    igual(a.estado, .hecha, "no cuenta en el número y se va sola")
    igual(a.titulo, "Luna apretó un botón", "dice lo que hizo, con su catálogo")
    igual(a.detalle, "«Pausa (k)» · Safari · youtube.com · ahora dice «Reproducir (k)»", "una línea: qué, dónde y lo que se comprobó")
    igual(a.principal, BotonFicha(id: "miralo", titulo: "Míralo"), "Míralo")
    igual(a.armaMs, 0, "no espera")
    igual(h(.sinCambio).titulo, "Luna lo apretó; no vi que cambiara nada", "dice lo que se comprobó, no lo que se intentó")
    igual(h(.fallo("no tiene puerta")).titulo, "Luna no pudo apretar un botón", "si no se pudo, lo dice")
    igual(h(.fallo("x")).principal.id, "cerrar", "y no hay nada que repetir")
    verdad(h(.cambio(ahoraDice: nil), .callado(.detras)).detalle.hasSuffix("detrás de tu ventana"), "detrás de tu ventana")
    verdad(h(.cambio(ahoraDice: nil), .callado(.llamada)).detalle.contains("llamada"), "callado por la llamada")
    igual(h(.cambio(ahoraDice: nil), .enVivo(nil)).principal.id, "cerrar", "lo que viste en vivo no trae «Míralo»")
    igual(h(.cambio(ahoraDice: nil), deshacer: "Deshacer").segundo, BotonFicha(id: "deshacer", titulo: "Deshacer"), "Deshacer, si la mano lo da")
    // varios pasos: UNA línea que se va actualizando (mismo id)
    let p = h(.cambio(ahoraDice: nil), paso: (2, 3))
    igual(p.id, a.id, "la misma ficha")
    igual(p.titulo, "Luna va en 2 de 3", "Haciendo 2 de 3")
    igual(h(.cambio(ahoraDice: nil), paso: (3, 3)).titulo, "Luna apretó un botón", "al final, lo que hizo")

    // la repetición: guarda DÓNDE y QUÉ SE VIO; no guarda ningún pedido
    var r = Repeticiones()
    let v = HechoVisto(id: "a1", marco: CGRect(x: 400, y: 300, width: 60, height: 40), verbo: "apretó", nombre: "Pausa (k)",
                       agente: "luna", cuando: t0)
    r.guardar(v)
    igual(r.tomar("a1", ahora: en(30)), v, "se puede repetir")
    igual(r.tomar("a1", ahora: en(40)), v, "las veces que quieras")
    igual(r.tomar("a1", ahora: en(Repeticiones.dura + 1)), nil, "a los 10 minutos ya no (la pantalla ya es otra)")
    igual(r.tomar("otra", ahora: t0), nil, "una que no existe")
    for i in 0..<(Repeticiones.tope + 5) { var x = v; x.id = "n\(i)"; x.cuando = en(Double(i)); r.guardar(x) }
    igual(r.cuantas, Repeticiones.tope, "con tope")
    igual(r.tomar("n0", ahora: en(60)), nil, "las más viejas se van")
    let paso = v.paso(repeticion: true, pantalla: CGRect(x: 0, y: 0, width: 1440, height: 900), altoPrincipal: 900)
    igual(paso["repeticion"] as? Bool, true, "al fantasma le dice que es una repetición")
    igual(paso["verbo"] as? String, "Repetición · aquí apretó", "y su etiqueta lo dice")
    let espejo = Mirror(reflecting: v).children.compactMap { $0.label }
    verdad(!espejo.contains { ["pedido", "autorizacion", "args", "tarjeta", "elemento"].contains($0) }, "no guarda con qué volver a hacerlo: \(espejo)")
    // un paso de verdad
    let vivo = PasoFantasma(marco: v.marco, verbo: TipoTocar.presionar.voyA, nombre: "Pausa (k)", n: 1, de: 1)
        .json(pantalla: CGRect(x: 0, y: 0, width: 1440, height: 900), altoPrincipal: 900)
    igual(vivo["verbo"] as? String, "voy a apretar", "voy a apretar")
    igual(vivo["x"] as? CGFloat, 400, "en coordenadas de su pantalla")
    igual(vivo["repeticion"] as? Bool, false, "y no es repetición")
    // MF-5 · el ensayo: la línea dice que no tocó nada (la frase de la mano va en el detalle) y «Míralo» enseña dónde
    let ens = TextoFicha.hizo(id: "e1", tipo: .presionar, objetivo: IdentidadObjetivo.de(boton()),
                              resultado: .ensayo("En ensayo: habría apretado «Reproducir (k)»."), como: .callado(nil), agente: "luna",
                              nombre: "Luna", color: "#8b5cf6", ahora: t0)
    igual(ens.titulo, "Luna lo ensayó: no tocó nada", "el título es del catálogo")
    verdad(ens.detalle.contains("habría apretado «Reproducir (k)»"), "lo que habría hecho, en el detalle")
    igual(ens.principal.id, "miralo", "«Míralo» enseña dónde habría sido")
    verdad(ResultadoToque.ensayo("x").bien, "un ensayo no es un fallo")
}

// — los frenos —
func frenos() {
    let zona = CGRect(x: 400, y: 300, width: 60, height: 40), fantasma = CGPoint(x: 470, y: 350)
    let lejos = CGPoint(x: 900, y: 700), encima = CGPoint(x: 420, y: 320), cerca = CGPoint(x: 495, y: 360)
    // delta 5 · tu mouse encima, con margen de gracia
    var f = FrenoMouse(zona: zona, fantasma: fantasma, puntero: lejos, ahora: t0)
    igual(f.tic(puntero: lejos, ahora: en(1)), .libre, "lejos: nada")
    igual(f.tic(puntero: encima, ahora: en(1.0)), .libre, "entrar no pausa al instante")
    igual(f.tic(puntero: encima, ahora: en(1.1)), .libre, "todavía no")
    igual(f.tic(puntero: lejos, ahora: en(1.15)), .libre, "pasar de largo no pausa")
    igual(f.tic(puntero: encima, ahora: en(2.0)), .libre, "vuelve a entrar")
    igual(f.tic(puntero: encima, ahora: en(2.0 + FrenoMouse.quieto + 0.01)), .pausado, "se queda encima: pausa")
    igual(f.tic(puntero: lejos, ahora: en(3)), .pausado, "moverte NO lo cancela ni lo reanuda: espera tu «Sigo»")
    igual(f.tic(puntero: lejos, ahora: en(3 + FrenoMouse.espera - 2)), .pausado, "te espera")
    f.seguir(ahora: en(10))
    igual(f.tic(puntero: lejos, ahora: en(10.1)), .libre, "«Sigo»: sigue")
    // junto al fantasma (40 pt) también cuenta
    var g = FrenoMouse(zona: zona, fantasma: fantasma, puntero: lejos, ahora: t0)
    _ = g.tic(puntero: cerca, ahora: en(1))
    igual(g.tic(puntero: cerca, ahora: en(1.4)), .pausado, "a 40 pt del fantasma")
    igual(g.tic(puntero: cerca, ahora: en(1.4 + FrenoMouse.espera + 0.1)), .vencido, "sin contestar: no se hace (y lo dice)")
    // el bug de HeyClicky: acabas de apretar «Hazlo» y tu puntero ya estaba ahí, o sale del botón
    var k = FrenoMouse(zona: zona, fantasma: fantasma, puntero: encima, ahora: t0)
    igual(k.tic(puntero: encima, ahora: en(0.3)), .libre, "ya estabas ahí al empezar: no cuenta")
    igual(k.tic(puntero: encima, ahora: en(2)), .libre, "ni aunque te quedes")
    igual(k.tic(puntero: lejos, ahora: en(2.1)), .libre, "sales")
    _ = k.tic(puntero: encima, ahora: en(3))
    igual(k.tic(puntero: encima, ahora: en(3.3)), .pausado, "y si VUELVES a entrar, sí")
    var q = FrenoMouse(zona: zona, fantasma: fantasma, puntero: lejos, ahora: t0)
    _ = q.tic(puntero: encima, ahora: en(0.1))
    igual(q.tic(puntero: encima, ahora: en(FrenoMouse.gracia - 0.05)), .libre, "en el margen de gracia nada pausa")
    igual(q.tic(puntero: lejos, ahora: en(0.2), clic: true), .libre, "ni un clic en el margen (el de «Hazlo»)")
    // un clic en esa ventana, después del margen: pausa ya
    var c = FrenoMouse(zona: zona, fantasma: fantasma, puntero: lejos, ahora: t0)
    igual(c.tic(puntero: lejos, ahora: en(1), clic: true, enVentana: true), .pausado, "tu clic en esa ventana: pausa")
    var c2 = FrenoMouse(zona: zona, fantasma: fantasma, puntero: lejos, ahora: t0)
    igual(c2.tic(puntero: lejos, ahora: en(1), clic: true, enVentana: false), .libre, "un clic en otra parte: nada")
    var c3 = FrenoMouse(zona: zona, fantasma: fantasma, puntero: lejos, ahora: t0)
    _ = c3.tic(puntero: lejos, ahora: en(0.2), clic: true, enVentana: true)
    igual(c3.tic(puntero: lejos, ahora: en(1), clic: true, enVentana: true), .libre, "un botón que ya venía apretado desde el margen no cuenta")
    igual(FrenoMouse.texto, "Pausé: estás aquí. ¿Sigo?", "lo que dice")

    // delta 6 · Esc Esc se consume: cada Esc, mientras hace algo, se queda en Compañero
    igual(EscConsumido.respuesta(numero: 2, soltado: false), .consumido, "Esc: consumido")
    igual(EscConsumido.respuesta(numero: 2, soltado: true), .consumido, "y al soltarlo")
    igual(EscConsumido.respuesta(numero: 1, soltado: false), .consumido, "⌥ Espacio también")
    verdad(EscConsumido.soloMientrasActua, "y solo está tomado mientras actúa")
    // quién tiene tomado el Esc: se suelta cuando NADIE lo necesita
    var t = Tomas()
    igual(t.tomar("actuar"), true, "el primero lo arma")
    igual(t.tomar("fantasma"), false, "el segundo ya lo encuentra armado")
    igual(t.soltar("actuar"), false, "uno suelta: sigue tomado (el fantasma vuela)")
    verdad(t.alguien, "alguien lo tiene")
    igual(t.soltar("fantasma"), true, "el último lo suelta: tus apps recuperan su Esc")
    igual(t.soltar("fantasma"), false, "soltar de más no hace nada")
    igual(t.tomar("actuar"), true, "y se vuelve a armar")
    t.soltarTodo()
    verdad(!t.alguien, "el pánico suelta todo")

    // delta 7 · el guardia del foco: si la app de enfrente cambió por la acción, se devuelve
    igual(GuardiaDeFoco.devolver(antes: 10, despues: 10, nuestra: 99, objetivo: 20), false, "no cambió: nada")
    igual(GuardiaDeFoco.devolver(antes: 10, despues: 20, nuestra: 99, objetivo: 20), true, "la app tocada se vino al frente: se devuelve")
    igual(GuardiaDeFoco.devolver(antes: 10, despues: 99, nuestra: 99, objetivo: 20), true, "Compañero se activó: se devuelve")
    igual(GuardiaDeFoco.devolver(antes: 10, despues: 30, nuestra: 99, objetivo: 20), false, "tú te fuiste a otra app: no se pelea contigo")
    igual(GuardiaDeFoco.devolver(antes: 0, despues: 20, nuestra: 99, objetivo: 20), false, "sin saber cuál era, no se inventa")

    // el interruptor: el permiso por agente del portero (aquí solo su texto)
    igual(Interruptor.motivo(puede: false), "El socio apagó «Puede tocar y desplazar» para este agente en el menú de Compañero: no lo hago. Enséñale dónde con senalar().", "apagado: no toca")
    igual(Interruptor.motivo(puede: true), nil, "prendido")
}

@main
enum Correr {
    static func main() {
        elegir()
        presentacion()
        ficha()
        aviso()
        frenos()
        if fallos.isEmpty { print("ok \(hechas)"); exit(0) }
        fallos.forEach { print($0) }
        print("fallaron \(fallos.count) de \(hechas)")
        exit(1)
    }
}
