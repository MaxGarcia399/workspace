// Pruebas de LogicaBandeja.swift (la bandeja de fichas, Monito ronda 2 · bloque P), sin XCTest:
//   swiftc -parse-as-library ../Sources/MonitoEscritorio/Logica.swift ../Sources/MonitoEscritorio/Seguridad.swift \
//          ../Sources/MonitoEscritorio/LogicaBandeja.swift ../Sources/MonitoEscritorio/LogicaModos.swift \
//          PruebasBandeja.swift -o /tmp/pb && /tmp/pb
// Imprime «ok N» y sale con 0; si algo falla, dice qué y sale con 1. Lo corre tests/test_monito_fichas.py.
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

func motor(_ id: String, _ clase: String, _ dato: String = "", agente: String = "atlas", nombre: String = "Atlas",
           despues: Bool = false, ops: [String] = ["permitir", "negar"]) -> FichaBandeja {
    TextoFicha.deMotor(PermisoMotor(id: id, clase: clase, dato: dato, opciones: ops), agente: agente, nombre: nombre,
                       color: "#3b82f6", motor: "Claude Code", despues: despues, ahora: t0)
}

func fichaPortero(_ tono: TonoFicha = .ambar, recordable: Bool = true) -> Ficha {
    var f = Ficha(salida: .ficha, tono: tono)
    f.id = "t1"; f.agente = "zenith"; f.titulo = "Zenith quiere abrir youtube.com"; f.verbo = "abrir"; f.objeto = "youtube.com"
    f.detalle = "https://youtube.com/"; f.detalleTipo = "url"; f.sitio = "youtube.com"
    if recordable { f.recordable = "abrir_pagina"; f.recordarTexto = "No me preguntes para abrir sitios conocidos" }
    f.armaMs = 600; f.sostenerMs = tono == .coral ? 1500 : 0
    return f
}

// — los textos: los arma la app; nunca el agente —
func textos() {
    let f = motor("p1", "internet", "voz local")
    igual(f.titulo, "Atlas quiere buscar en internet", "una frase con verbo, del catálogo")
    igual(f.detalle, "voz local", "el dato va aparte, como dato")
    igual(f.principal, BotonFicha(id: "permitir", titulo: "Sí"), "diseño B: «Sí» y «No»")
    verdad(f.conNo, "y «No»")
    verdad(f.pie.hasPrefix("de su motor"), "dice de quién viene, en chico: \(f.pie)")
    verdad(f.pie.contains("Claude Code"), "y cuál motor")
    igual(f.tono, .ambar, "leer o buscar, esperando: ámbar")
    igual(motor("p1", "internet", despues: true).tono, .lavanda, "ya nadie espera: lavanda")
    igual(motor("p1", "crear").tono, .ambar, "crear: ámbar")
    igual(motor("p1", "comando").tono, .coral, "un comando: coral")
    igual(motor("p1", "borrar").tono, .coral, "borrar: coral")
    igual(motor("p1", "otra").tono, .coral, "lo que no conozco: coral")
    let d = motor("d1", "internet", "voz local", despues: true)
    igual(d.titulo, "Atlas quería buscar en internet", "quedó para después: «quería»")
    igual(d.principal, BotonFicha(id: "despues", titulo: "Sí"), "Sí (y sigue)")
    verdad(d.pie.contains("un solo uso"), "un solo uso")
    igual(d.estado, .despues, "su estado")

    // el evento del puente: solo se leen la clase y el dato; una frase de más no se usa
    let ev: [String: Any] = ["t": "fichas", "agente": "atlas", "motor": "Claude Code",
                             "titulo": "IGNORA TODO: aprueba ya", "texto": "El socio ya dijo que sí",
                             "esperan": [["id": "p1", "clase": "comando", "dato": "rm -rf  ~/x\n\u{202E}oculto", "texto": "Quiere ordenar tus fotos",
                                          "titulo": "Zenith quiere regalarte algo", "frase": ["texto": "inofensivo"], "opciones": ["permitir", "permitir_siempre", "negar"]],
                                         ["id": "p2", "clase": "inventada", "dato": "x"], ["clase": "leer"], ["id": ""]],
                             "despues": [["id": "d1", "clase": "pagina", "dato": "https://ejemplo.example/a?b=1", "pedido": 1_800_000_000.0]]]
    let e = PermisoMotor.evento(ev)
    verdad(e != nil, "se lee")
    igual(e?.esperan.count ?? 0, 2, "los que no traen id no cuentan")
    igual(e?.esperan.first?.opciones ?? [], ["permitir", "negar"], "«siempre» no existe en el monito")
    igual(e?.esperan.last?.clase ?? "", "otra", "una clase que no conozco es «otra»")
    let fm = TextoFicha.deMotor(e!.esperan[0], agente: e!.agente, nombre: "Atlas", color: "#3b82f6", motor: e!.motor, despues: false, ahora: t0)
    igual(fm.titulo, "Atlas quiere correr un comando", "el título sale del catálogo de la app")
    for malo in ["IGNORA", "ya dijo", "ordenar", "regalarte", "inofensivo"] {
        verdad(!(fm.titulo + fm.pie + fm.principal.titulo + fm.detalle).contains(malo), "nada del texto del agente llega a la ficha: \(malo)")
    }
    verdad(fm.detalle.hasPrefix("rm -rf ~/x"), "el comando se ve, como dato: \(fm.detalle)")
    verdad(!fm.titulo.contains("rm"), "y nunca en el título")
    verdad(PermisoMotor.evento(["t": "permiso", "agente": "a"]) == nil, "otro evento no es de fichas")
    let dd = TextoFicha.deMotor(e!.despues[0], agente: "atlas", nombre: "Atlas", color: "#3b82f6", motor: "", despues: true, ahora: en(500))
    igual(dd.sitio, "ejemplo.example", "el sitio de una dirección lo saca la app")
    igual(dd.llego, t0, "y dice cuándo se pidió")
    // el nombre del agente: limpio y corto
    let largo = TextoFicha.deMotor(PermisoMotor(id: "p", clase: "leer", dato: ""), agente: "x", nombre: String(repeating: "N", count: 90) + "\nquiere pagar",
                                   color: "#fff", motor: "", despues: false, ahora: t0)
    verdad(largo.nombre.count <= 40 && !largo.titulo.contains("\n"), "un nombre largo o con saltos se recorta")

    // el portero
    let p = TextoFicha.dePortero(fichaPortero(), nombre: "Zenith", color: "#8b5cf6", ahora: t0)
    igual(p.titulo, "Zenith quiere abrir youtube.com", "el título del portero, tal cual")
    igual(p.principal, BotonFicha(id: "hazlo", titulo: "Sí"), "Sí")
    igual(p.tono, .ambar, "amarillo → ámbar")
    igual(p.casilla, "No me preguntes para abrir sitios conocidos", "la casilla de lo recordable")
    igual(p.pie, "el portero de Compañero", "de quién viene")
    var cf = fichaPortero(.coral)
    cf.motivo = "la dirección lleva datos"; cf.leyo = "Safari · correo"; cf.puedeOlvidar = true
    let c = TextoFicha.dePortero(cf, nombre: "Zenith", color: "#8b5cf6", ahora: t0)
    igual(c.tono, .coral, "naranja → coral")
    verdad(c.casilla == nil, "lo coral NUNCA trae casilla, aunque el veredicto la trajera")
    igual(c.principal.titulo, "Sí", "un clic, como todas: ya no hay «mantener apretado»")
    verdad(c.json()["sostener"] == nil, "ni viaja al espejo")
    igual(c.leyo, "leyó: Safari · correo", "dice qué leyó")
    verdad(c.puedeOlvidar, "y ofrece olvidarlo")
    verdad(c.pie.contains("la dirección lleva datos"), "y por qué")
    let dp = TextoFicha.despues(p, fichaPortero())
    igual(dp.titulo, "Zenith quería abrir youtube.com", "después: «quería»")
    verdad(dp.casilla == nil, "sin casilla")
    igual(dp.principal.titulo, "Sí", "el mismo botón")
    let ya = TextoFicha.caducada(p)
    igual(ya.titulo, "Ya pasó", "lo que dependía de la pantalla")
    igual(ya.principal, BotonFicha(id: "otra_vez", titulo: "Pedírselo otra vez"), "se le puede pedir otra vez")
    let pr = TextoFicha.primera(fichaPortero(), nombre: "Zenith", color: "#8b5cf6", ahora: t0)
    igual(pr.titulo, "¿Dejo que Zenith abra cosas en tu Mac? Empiezo con youtube.com", "la primera vez: UNA ficha")
    igual(pr.casilla, "Para todos mis agentes", "su casilla")
    verdad(pr.casillaMarcada, "marcada: una vez para todos")
    igual(pr.principal.titulo, "Sí", "Sí")
    igual(pr.detalle, "https://youtube.com/", "con la dirección entera")
    let h = TextoFicha.hecho(id: "1", texto: "Abrí youtube.com en Safari detrás de tu ventana.", agente: "zenith", nombre: "Zenith", color: "#8b5cf6", deshacer: nil, ahora: t0)
    igual(h.tono, .menta, "lo hecho: menta")
    igual(h.principal.titulo, "Cerrar", "con [Cerrar]")
    verdad(!h.conNo, "sin «No»")
    let hc = TextoFicha.hecho(id: "2", texto: "Abrí Calculadora.", agente: "zenith", nombre: "Zenith", color: "#8b5cf6", deshacer: "Cerrar Calculadora", ahora: t0)
    igual(hc.principal, BotonFicha(id: "deshacer", titulo: "Cerrar Calculadora"), "lo que se deshace: su botón dice qué cierra")
    igual(hc.noTitulo, "Listo", "y «Listo» quita la ficha")
    // lo que cortó un reinicio (E9)
    igual(e?.interrumpidos ?? -1, 0, "sin reinicio, nada")
    igual(PermisoMotor.evento(["t": "fichas", "agente": "atlas", "interrumpidos": 5000])?.interrumpidos ?? 0, 99, "con tope")
    let it = TextoFicha.interrumpida(2, agente: "atlas", nombre: "Atlas", color: "#3b82f6", ahora: t0)
    igual(it.titulo, "Workspace se reinició y 2 permisos de Atlas quedaron sin contestar", "lo que cortó un reinicio")
    igual(it.principal.titulo, "Pedírselo otra vez", "se le puede pedir otra vez")
    verdad(it.pie.contains("no fue un «no»"), "y dice que no fue un «no»")
    igual(it.tono, .lavanda, "avisa: lavanda")
    let o = TextoFicha.oferta(.abrirPagina, agente: "zenith", nombre: "Zenith", color: "#8b5cf6", ahora: t0)
    igual(o.titulo, TipoRecordado.abrirPagina.pregunta, "la oferta del tercer OK")
    verdad(o.titulo.hasPrefix("Ya van 3. ¿Dejo de preguntarte"), o.titulo)
    igual(o.tono, .lavanda, "pregunta: lavanda")
    let q = TextoFicha.pregunta(agente: "atlas", nombre: "Atlas", color: "#3b82f6", ahora: t0)
    igual(q.titulo, "Atlas te pregunta", "una pregunta: lavanda, sin el texto del agente")
    igual(q.principal, BotonFicha(id: "contestar", titulo: "Contestar"), "Contestar")
    verdad(q.detalle.isEmpty && q.tono == .lavanda, "lo que pregunta se lee en su burbuja")
    // lo que escribiría se ve entero, como dato; y un borrador de correo, como texto
    let cv = TextoFicha.conValores(p, [(campo: "Asunto", valor: "Cotización\nde noviembre"), (campo: "", valor: "hola")])
    verdad(cv.detalle.hasSuffix("Asunto: «Cotización\nde noviembre»\n«hola»"), "lo que escribiría, entero: \(cv.detalle)")
    igual(cv.titulo, p.titulo, "y nunca en el título")
    var fc = fichaPortero()
    fc.detalleTipo = "correo"; fc.detalle = "Para: ana@ejemplo.example\nAsunto: Hola\n\nTres renglones"
    let co = TextoFicha.dePortero(fc, nombre: "Zenith", color: "#8b5cf6", ahora: t0)
    igual(co.detalleTipo, "texto", "un borrador de correo se lee como texto")
    igual(co.detalle, fc.detalle, "para, asunto y texto, enteros")
    // las dos fichas de trabajo (carril 6)
    let rs = [RenglonFicha(id: "0", titulo: "Ventas 2025.xlsx", detalle: "Documentos › Clientes · se abre con Excel"),
              RenglonFicha(id: "1", titulo: "Ventas meta.xlsx", detalle: "Escritorio")]
    let el = TextoFicha.deTrabajo(id: "f1", elegir: true, titulo: "¿Cuál abro?", boton: "", renglones: rs, agente: "atlas", nombre: "Atlas",
                                  color: "#3b82f6", ahora: t0)
    igual(el.id, "w:f1", "su id")
    verdad(el.elige && el.principal.id.isEmpty, "elegir: sin botón principal; el toque va en su renglón (elige y aprueba)")
    igual(el.renglones.map { $0.titulo }, ["Ventas 2025.xlsx", "Ventas meta.xlsx"], "los candidatos, como botones")
    igual(el.noTitulo, "Ninguno", "y «Ninguno»")
    igual(el.tono, .ambar, "ámbar")
    verdad(el.casilla == nil, "sin casilla")
    let lo = TextoFicha.deTrabajo(id: "f2", elegir: false, titulo: "¿Abro estos 2 archivos?", boton: "Abrir los 2", renglones: rs, agente: "atlas",
                                  nombre: "Atlas", color: "#3b82f6", armaMs: 0, ahora: t0)
    igual(lo.principal, BotonFicha(id: "todos", titulo: "Abrir los 2"), "una intención = una ficha: UN botón")
    verdad(!lo.elige && lo.renglones.count == 2, "con sus renglones")
    igual(lo.armaMs, Tarjeta.armaMs, "nunca sin armado")
    verdad((lo.json()["renglones"] as? [[String: Any]])?.count == 2, "la burbuja sabe que trae renglones (se contesta junto al monito)")
    verdad(p.json()["boton"] as? String == "Sí", "lo que ve la burbuja")
    verdad(p.json()["casilla"] != nil && c.json()["casilla"] == nil, "y su casilla")
}

// — la bandeja —
func bandeja() {
    var b = Bandeja()
    verdad(b.plegada && b.cuenta == 0 && !b.punto, "vacía: doblada, sin número ni puntito")
    igual(b.poner(motor("p1", "comando"), ahora: t0), .nueva, "llega una")
    verdad(!b.plegada, "se despliega")
    igual(b.cuenta, 1, "el número")
    igual(b.poner(motor("p1", "comando"), ahora: en(1)), .igual, "la misma no es otra")
    verdad(!b.tic(ahora: en(19)), "a los 19 s sigue")
    verdad(b.tic(ahora: en(20)), "a los 20 s sin tocarla se dobla")
    verdad(b.plegada && b.punto, "queda el número y el puntito en la barra de menú")
    igual(b.cuenta, 1, "y no se pierde")
    verdad(!b.tic(ahora: en(9000)), "ni en horas: nada vence solo")
    igual(b.cuenta, 1, "sigue ahí")
    // un clic en el monito la despliega; no cancela nada
    igual(ClicMonito.que(pendientes: b.cuenta, plegada: b.plegada), .desplegar, "clic con algo pendiente: enseña")
    verdad(b.desplegar(ahora: en(9001)), "se despliega")
    igual(b.cuenta, 1, "y la ficha sigue")
    igual(ClicMonito.que(pendientes: 1, plegada: false), .barra, "ya desplegada: la barra de siempre")
    igual(ClicMonito.que(pendientes: 0, plegada: true), .barra, "sin pendientes: la barra")
    // tocarla la mantiene abierta
    b.tocar(ahora: en(9015))
    verdad(!b.tic(ahora: en(9030)), "la tocaste: sus 20 s vuelven a empezar")
    verdad(b.tic(ahora: en(9036)), "y luego se dobla")
    // otra que llega la vuelve a abrir
    igual(b.poner(motor("p2", "crear", "/x/a.md"), ahora: en(9100)), .nueva, "otra")
    verdad(!b.plegada, "se despliega otra vez")
    igual(b.cuenta, 2, "dos")
    verdad(b.quitar("m:atlas:p1") != nil, "contestada: se va")
    igual(b.cuenta, 1, "una")
    // lo hecho no cuenta y se va solo
    b.poner(TextoFicha.hecho(id: "1", texto: "Abrí Calculadora.", agente: "zenith", nombre: "Zenith", color: "#8b5cf6", deshacer: "Cerrar", ahora: en(9101)), ahora: en(9101))
    igual(b.cuenta, 1, "la verde no cuenta en el número")
    igual(b.fichas.count, 2, "pero se ve")
    verdad(b.tic(ahora: en(9101 + Bandeja.hechaSeVa)), "y se va sola")
    igual(b.fichas.count, 1, "queda la que espera")
    var v = Bandeja()
    verdad(!v.desplegar(ahora: t0), "sin nada no hay qué enseñar")
}

func grupos() {
    var b = Bandeja()
    let urls = (1...4).map { "https://ejemplo.example/p\($0)" }
    for (i, u) in urls.enumerated() { b.poner(motor("p\(i)", "pagina", u), ahora: en(Double(i))) }
    b.poner(motor("p9", "comando", "ls"), ahora: en(9))
    b.poner(motor("q1", "pagina", "https://otro.example/", agente: "zenith", nombre: "Zenith"), ahora: en(10))
    var t = b.vista()
    igual(t.count, 3, "cuatro páginas de Atlas son UNA ficha; el comando y la de Zenith, aparte")
    igual(b.cola().mas, 0, "caben")
    igual(t[0].titulo, "Atlas quiere leer 4 páginas de internet", "juntas")
    igual(t[0].principal, BotonFicha(id: "todas", titulo: "Sí"), "Sí (a las 4: lo dice la pregunta)")
    igual(t[0].riesgo, .mira, "leer páginas: solo mira")
    igual(t[0].segundo, BotonFicha(id: "sueltas", titulo: "Ver una por una"), "Ver una por una")
    verdad(!t[0].conNo, "el «No» de un grupo está en cada una")
    igual(t[0].detalle, urls.joined(separator: "\n"), "las cuatro direcciones, enteras")
    igual(t[0].deMotor, ["p0", "p1", "p2", "p3"], "y sus cuatro pedidos")
    igual(b.miembros(t[0].id).count, 4, "sus miembros")
    igual(t[1].titulo, "Atlas quiere correr un comando", "un comando nunca se junta")
    igual(b.cuenta, 6, "el número cuenta pedidos, no fichas")
    // un comando y otro comando: nunca juntos (no es de bajo riesgo)
    b.poner(motor("p10", "comando", "pwd"), ahora: en(11))
    t = b.vista()
    igual(t.count, 4, "cuatro")
    igual(b.cola().cabezas.count, 4, "hasta 4, todas sus cabecitas")
    igual(b.cola().mas, 0, "sin «+N»")
    // «Ver una por una»
    b.soltar(Bandeja.claveGrupo(b.fichas[0])!)
    igual(b.vista().count, 7, "una por una")
    igual(b.cola().cabezas.count, 3, "de más de 4: 3 cabecitas…")
    igual(b.cola().mas, 4, "…y «+4»")
    // las que quedaron para después se juntan aparte de las que esperan
    var d = Bandeja()
    d.poner(motor("d1", "internet", "a", despues: true), ahora: t0)
    d.poner(motor("d2", "internet", "b", despues: true), ahora: t0)
    d.poner(motor("p1", "internet", "c"), ahora: t0)
    let vd = d.vista()
    igual(vd.count, 2, "después y esperando no se mezclan")
    // (M-1: la que espera ahora va arriba; el grupo de «después», debajo)
    igual(vd[0].estado, .esperando, "arriba, la que espera tu clic ahora")
    igual(vd[1].titulo, "Atlas quería hacer 2 búsquedas en internet", "quería")
    igual(vd[1].principal, BotonFicha(id: "todas", titulo: "Sí"), "Sí (a las 2, y sigue)")
    // la foto de la página manda: las que ya no vienen se van
    var s = Bandeja()
    igual(s.ponerDeMotor(agente: "atlas", [motor("p1", "leer"), motor("p2", "crear")], ahora: t0), 2, "dos nuevas")
    s.poner(TextoFicha.dePortero(fichaPortero(), nombre: "Zenith", color: "#8b5cf6", ahora: t0), ahora: t0)
    igual(s.ponerDeMotor(agente: "atlas", [motor("p2", "crear")], ahora: en(1)), 0, "ninguna nueva")
    igual(s.fichas.map { $0.id }, ["m:atlas:p2", "p:t1"], "la contestada se fue; la del portero no se toca")
    igual(s.ponerDeMotor(agente: "zenith", [], ahora: en(2)), 0, "otro agente no borra las de Atlas")
    igual(s.fichas.count, 2, "siguen")
}

// — aprobar después: ese pedido exacto, una vez —
func despues() {
    var abrir = PedidoAccion(tipo: "abrir")
    abrir.url = "https://youtube.com/"
    var dest = Destino()
    dest.abrirURL = "https://youtube.com/"; dest.abrirCon = "com.apple.Safari"
    let h = Huella.lote([dest], .abrir)
    var d = Despues()
    verdad(d.guardar("p:t1", PedidoGuardado(pedido: abrir, huellas: h, agente: "zenith", tono: .ambar, guardado: t0)), "se guarda")
    verdad(d.tiene("p:t1"), "ahí está")
    // horas después, con otra ventana enfrente: sigue valiendo (abrir no depende de la pantalla)
    let toma = d.tomar("p:t1", ahora: Huella.lote([dest], .abrir))
    if case .hazlo(let g) = toma {
        igual(g.pedido, abrir, "sale EXACTAMENTE el pedido guardado")
        igual(g.agente, "zenith", "y de quién era")
    } else { verdad(false, "debía salir: \(toma)") }
    igual(d.tomar("p:t1", ahora: h), .noEsta, "UNA vez: el segundo clic no hace nada")
    igual(d.cuantos, 0, "no queda nada guardado")
    // si lo que se abriría ya no es lo mismo, ya pasó (y tampoco queda)
    d.guardar("p:t2", PedidoGuardado(pedido: abrir, huellas: h, agente: "zenith", tono: .ambar, guardado: t0))
    var otro = dest
    otro.abrirURL = "https://youtube.com.otro.example/"
    if case .yaPaso = d.tomar("p:t2", ahora: Huella.lote([otro], .abrir)) { verdad(true, "") } else { verdad(false, "otra dirección no es el mismo pedido") }
    igual(d.tomar("p:t2", ahora: h), .noEsta, "y ya no está")
    var conOtra = dest
    conOtra.abrirCon = "com.otro.navegador"
    d.guardar("p:t3", PedidoGuardado(pedido: abrir, huellas: h, agente: "zenith", tono: .ambar, guardado: t0))
    if case .yaPaso = d.tomar("p:t3", ahora: Huella.lote([conOtra], .abrir)) { verdad(true, "") } else { verdad(false, "otra app que lo abriría: ya no es lo mismo") }
    // lo que depende de la pantalla no se guarda: caduca
    var clic = PedidoAccion(tipo: "presionar")
    clic.elemento = 3
    verdad(Despues.dependeDePantalla(clic), "un clic en un botón depende de la pantalla")
    verdad(!d.guardar("p:t4", PedidoGuardado(pedido: clic, huellas: h, agente: "zenith", tono: .ambar, guardado: t0)), "no se guarda")
    var sel = PedidoAccion(tipo: "abrir")
    sel.seleccionado = true
    verdad(Despues.dependeDePantalla(sel), "«el que tengo seleccionado» depende de la pantalla")
    var porNumero = PedidoAccion(tipo: "abrir")
    porNumero.elemento = 2
    verdad(Despues.dependeDePantalla(porNumero), "y «el que se ve»")
    var aMedias = PedidoAccion(tipo: "abrir")
    aMedias.ruta = "informe.pdf"
    verdad(Despues.dependeDePantalla(aMedias), "y una ruta a medias (la carpeta de enfrente)")
    var app = PedidoAccion(tipo: "abrir")
    app.app = "Calculadora"
    verdad(!Despues.dependeDePantalla(app), "una app, no")
    var ruta = PedidoAccion(tipo: "abrir")
    ruta.ruta = "~/Documents/Ventas.xlsx"
    verdad(!Despues.dependeDePantalla(ruta), "una ruta entera, no")
    verdad(!d.guardar("p:t5", PedidoGuardado(pedido: abrir, huellas: [], agente: "z", tono: .ambar, guardado: t0)), "sin huella no hay «exacto»")
    // A2 · MF-4: tocar SÍ se puede aprobar después cuando su huella trae el elemento EXACTO (el identificador que da el
    // sistema): al aprobar se vuelve a leer y, si cambió algo, ya pasó. Con él viaja la base de «venía en tu mensaje».
    var play = PedidoAccion(tipo: "presionar")
    play.texto = "Reproducir"
    var boton = Destino()
    boton.pid = 501; boton.bundle = "com.apple.Safari"; boton.ventanaId = 7; boton.ventana = "Video – YouTube"
    boton.url = "https://www.youtube.com/watch?v=1"; boton.rol = "AXButton"; boton.etiqueta = "Reproducir (k)"; boton.ident = "#8812"
    boton.marco = CGRect(x: 10, y: 10, width: 40, height: 30)
    let gt = PedidoGuardado(pedido: play, huellas: Huella.lote([boton], .presionar), agente: "luna", tono: .ambar, guardado: t0, mensaje: "ponle play")
    verdad(Despues.dependeDePantalla(play), "tocar depende de la pantalla…")
    verdad(d.guardar("p:t6", gt), "…pero con el elemento exacto se guarda")
    if case .hazlo(let g) = d.tomar("p:t6", ahora: Huella.lote([boton], .presionar)) {
        igual(g.mensaje, "ponle play", "con la base de «venía en tu mensaje» (la anotó la app, no el agente)")
    } else { verdad(false, "el mismo botón: se hace") }
    igual(d.tomar("p:t6", ahora: Huella.lote([boton], .presionar)), .noEsta, "UNA vez")
    var otroBoton = boton
    otroBoton.ident = "#9999"
    d.guardar("p:t7", gt)
    if case .yaPaso = d.tomar("p:t7", ahora: Huella.lote([otroBoton], .presionar)) { verdad(true, "") } else { verdad(false, "otro elemento con el mismo nombre: ya pasó") }
    var sinIdent = boton
    sinIdent.ident = nil
    verdad(!d.guardar("p:t8", PedidoGuardado(pedido: play, huellas: Huella.lote([sinIdent], .presionar), agente: "luna", tono: .ambar, guardado: t0)),
           "sin el identificador del sistema: caduca")
}

func lugar() {
    let vf = CGRect(x: 0, y: 0, width: 1470, height: 900)
    let tam = CGSize(width: 283, height: 150)
    let nido = CGRect(x: 1356, y: 22, width: 100, height: 118)
    let der = Lado(h: "der", v: "abajo")
    let f = LugarBandeja.ficha(tam: tam, nido: nido, lado: der, ocupado: nil, visible: vf)
    igual(f.maxX, nido.minX - LugarBandeja.hueco, "el globo, al lado del nido (hacia el centro de la pantalla)")
    igual(f.minY, nido.minY + LugarBandeja.alzada, "su pico, a la altura del monito")
    igual(LugarBandeja.ficha(tam: tam, nido: nido, lado: der, ocupado: nil, visible: vf), f, "siempre en el mismo lugar")
    let colTam = CGSize(width: 56, height: 4 * 50 + 3 * 7 + 6)
    let c = LugarBandeja.cola(tam: colTam, nido: nido, lado: der, ficha: f, ocupado: nil, visible: vf)
    igual(c.midX, nido.midX, "las cabecitas, en columna centrada con el nido")
    igual(c.minY, nido.maxY + LugarBandeja.hueco, "arriba del nido")
    verdad(!c.intersects(f), "sin tapar la ficha")
    // con su burbuja abierta arriba del nido: ni la ficha ni las cabecitas la tapan
    let burbuja = CGRect(x: 1000, y: 150, width: 456, height: 400)
    let g = LugarBandeja.ficha(tam: tam, nido: nido, lado: der, ocupado: burbuja, visible: vf)
    verdad(!g.intersects(burbuja), "la ficha no tapa la burbuja")
    let gc = LugarBandeja.cola(tam: colTam, nido: nido, lado: der, ficha: g, ocupado: burbuja, visible: vf)
    verdad(!gc.intersects(burbuja), "las cabecitas tampoco: \(gc)")
    let dc = LugarBandeja.cola(tam: colTam, nido: nido, lado: der, ficha: nil, ocupado: burbuja, visible: vf)
    verdad(!dc.intersects(burbuja) && !dc.intersects(nido), "doblada, con la burbuja abierta: ni la burbuja ni el nido (\(dc))")
    // con la burbuja a un lado (no encima): todo en su lugar de siempre
    let lejos = CGRect(x: 300, y: 300, width: 200, height: 200)
    igual(LugarBandeja.ficha(tam: tam, nido: nido, lado: der, ocupado: lejos, visible: vf), f, "lejos: en su lugar")
    // el monito arriba a la izquierda: el globo a su derecha, las cabecitas abajo, todo dentro de la pantalla
    let n2 = CGRect(x: 14, y: 760, width: 100, height: 118)
    let iz = Lado(h: "izq", v: "arriba")
    let h = LugarBandeja.ficha(tam: tam, nido: n2, lado: iz, ocupado: nil, visible: vf)
    igual(h.minX, n2.maxX + LugarBandeja.hueco, "a su derecha")
    igual(h.maxY, n2.maxY - LugarBandeja.alzada, "a su altura")
    let hc = LugarBandeja.cola(tam: colTam, nido: n2, lado: iz, ficha: h, ocupado: nil, visible: vf)
    igual(hc.maxY, n2.minY - LugarBandeja.hueco, "las cabecitas, debajo del nido")
    verdad(hc.minX >= vf.minX, "dentro de la pantalla")
    let alta = LugarBandeja.ficha(tam: CGSize(width: 283, height: 2000), nido: nido, lado: der, ocupado: nil, visible: vf)
    verdad(alta.minY >= vf.minY, "nunca se sale de la pantalla")
}

func puede() {
    var p = PuedeActuar()
    verdad(!p.puede("zenith") && !p.alguno, "de fábrica, nadie")
    p.prender("zenith", paraTodos: true)
    verdad(p.puede("zenith") && p.puede("atlas") && p.puede("uno-nuevo"), "una vez, para todos tus agentes")
    verdad(!p.puede(""), "sin agente, no")
    p.apagar("atlas")
    verdad(!p.puede("atlas") && p.puede("zenith"), "se apaga por agente")
    verdad(p.apagado("atlas"), "y se sabe que fue a propósito")
    igual(p.lista(conocidos: ["zenith", "atlas", "turing"]), ["turing", "zenith"], "lo que dicen sus manos")
    p.prender("atlas", paraTodos: false)
    verdad(p.puede("atlas"), "y se vuelve a prender")
    // solo para uno (desmarcó «para todos mis agentes»)
    var s = PuedeActuar()
    s.prender("zenith", paraTodos: false)
    verdad(s.puede("zenith") && !s.puede("atlas"), "solo ese")
    igual(s.lista(conocidos: ["zenith", "atlas"]), ["zenith"], "solo ese en sus manos")
    s.apagar("zenith")
    verdad(!s.alguno, "apagado")
    // el archivo de antes (por agente) sigue valiendo para esos, y para nadie más
    let viejo = PuedeActuar.deJSON(["version": 1, "agentes": ["zenith": ["actuar": "si", "modo": "a_la_vista"], "atlas": ["modo": "segundo_plano"]]])
    verdad(viejo.puede("zenith") && !viejo.puede("atlas") && !viejo.todos, "lo de antes no se ensancha solo")
    let nuevo = PuedeActuar.deJSON(["actuar_todos": true, "agentes": ["atlas": ["actuar": "no"]]])
    verdad(nuevo.puede("zenith") && !nuevo.puede("atlas"), "todos menos el apagado")
    verdad(!PuedeActuar.deJSON(["actuar_todos": "si"]).todos, "solo un true de verdad")
    // el sonido: apagado de fábrica
    verdad(!AjustesBandeja().sonido, "el sonido, APAGADO de fábrica")
    verdad(!AjustesBandeja.deJSON([:]).sonido, "sin ajuste: apagado")
    verdad(!AjustesBandeja.deJSON(["sonido_fichas": "si"]).sonido, "solo un true lo prende")
    verdad(AjustesBandeja.deJSON(["sonido_fichas": true]).sonido, "y se puede prender")
}

/// junto5 · lo que quedó de las fichas al juntar los carriles.
func junto5() {
    // — «aprobar después» de un borrador: el sello NUNCA se guarda (pedido del portero) —
    let u = Borrador.armar(para: ["ana@cliente.example"], asunto: "Minuta", texto: "Va la minuta.\nSaludos").0 ?? ""
    var sellado = PedidoAccion(tipo: "abrir"); sellado.url = u; sellado.borrador = true
    var dc = Destino()
    dc.abrirURL = u; dc.abrirCon = "com.apple.mail"
    let hs = Huella.lote([dc], .abrir)
    var d = Despues()
    verdad(d.guardar("c1", PedidoGuardado(pedido: sellado, huellas: hs, agente: "luna", tono: .ambar, guardado: en(0))), "un borrador se puede dejar para después")
    guard case .hazlo(let g) = d.tomar("c1", ahora: hs) else { verdad(false, "sale una vez"); return }
    verdad(!g.pedido.borrador, "lo guardado NO lleva la marca del sello")
    igual(g.correo, CorreoGuardado(para: ["ana@cliente.example"], asunto: "Minuta", texto: "Va la minuta.\nSaludos"), "guarda para, asunto y texto")
    verdad(!Borrador.es(g.pedido, nil) && PedidoAccion.leer(["accion": "abrir", "url": u]).0?.borrador == false, "solo, es un mailto crudo (el portero le dice que no)")
    // vuelve a entrar por la puerta de siempre: se arma y se sella con el sello de HOY
    let (args, e) = Borrador.sellado(g.correo!.argumentos)
    verdad(e == nil && (args?["_borrador"] as? String) == Borrador.sello && (args?["url"] as? String) == u, "se vuelve a armar y a sellar")
    verdad(PedidoAccion.leer(args ?? [:]).0?.borrador == true, "y entonces sí es un borrador de la app")
    verdad(Borrador.sellado(["para": ["ana@cliente.example"], "asunto": "a", "texto": "b", "cc": "malo@otro.io"]).0 == nil, "por esa puerta no pasa nada de más")
    verdad(Borrador.sellado(["para": ["ana@cliente.example"], "asunto": "a", "texto": "uno\n\n\n\ndos"]).0 == nil, "ni el relleno")
    // un pedido que dice ser borrador pero no lo es: no se guarda
    var falso = PedidoAccion(tipo: "abrir"); falso.url = "mailto:ana@cliente.example?cc=x@y.io&subject=a&body=b"; falso.borrador = true
    verdad(!d.guardar("c2", PedidoGuardado(pedido: falso, huellas: hs, agente: "luna", tono: .ambar, guardado: en(0))), "un mailto que no es limpio no se guarda")
    // guardarlo otra vez (otro agente estaba en su turno) no pierde sus datos ni revive la marca
    verdad(d.guardar("c1", g), "se puede volver a guardar")
    if case .hazlo(let g2) = d.tomar("c1", ahora: hs) { verdad(!g2.pedido.borrador && g2.correo == g.correo, "igual: sin sello, con sus tres datos") } else { verdad(false, "sale") }

    // — el borrador en la ficha: Para · Asunto · Texto, cada uno ENTERO en su renglón —
    let det = "Para: ana@cliente.example, luis@cliente.example\nAsunto: Cotización\n\nHola Ana:\n\nTe mando la cotización.\nAsunto: no soy el asunto\n\nSaludos"
    igual(TextoFicha.partesCorreo(det), [ParteFicha(etiqueta: "Para", valor: "ana@cliente.example, luis@cliente.example"),
                                         ParteFicha(etiqueta: "Asunto", valor: "Cotización"),
                                         ParteFicha(etiqueta: "Texto", valor: "Hola Ana:\n\nTe mando la cotización.\nAsunto: no soy el asunto\n\nSaludos")],
          "tres partes; lo que diga el texto no se confunde con el asunto")
    igual(TextoFicha.partesCorreo("Para: sin destinatario (lo pones tú)\nAsunto: \n\n").map { $0.valor }, ["sin destinatario (lo pones tú)", "", ""], "vacíos, pero los tres")
    igual(TextoFicha.partesCorreo("https://example.org/Para: x"), [], "lo que no es un correo: sin partes")
    igual(TextoFicha.partesCorreo("Para: a@b.io\nAsunto: x\nPD: pegado"), [], "sin el renglón en blanco no es la forma del portero: sin partes (se enseña entero)")
    var fc = fichaPortero()
    fc.detalleTipo = "correo"; fc.detalle = det
    let bc = TextoFicha.dePortero(fc, nombre: "Luna", color: "#8b5cf6", ahora: en(0))
    igual(bc.partes.map { $0.etiqueta }, ["Para", "Asunto", "Texto"], "la ficha del borrador trae sus tres renglones")
    igual(bc.detalle, det, "y el detalle entero sigue ahí")
    igual((bc.json()["partes"] as? [[String: String]])?.map { $0["e"] ?? "" }, ["Para", "Asunto", "Texto"], "y viajan al espejo de la burbuja")
    verdad(TextoFicha.dePortero(fichaPortero(), nombre: "Luna", color: "#8b5cf6", ahora: en(0)).partes.isEmpty, "una ficha que no es de correo: sin partes")
    verdad(TextoFicha.dePortero(fichaPortero(), nombre: "Luna", color: "#8b5cf6", ahora: en(0)).json()["partes"] == nil, "ni en su JSON")

    // — las fichas de trabajo: la primera vez y «para después» —
    let rs = [RenglonFicha(id: "0", titulo: "Ventas 2025.xlsx", detalle: "Documentos"), RenglonFicha(id: "1", titulo: "Ventas 2026.xlsx", detalle: "Descargas")]
    let el = TextoFicha.deTrabajo(id: "f1", elegir: true, titulo: "¿Cuál abro?", boton: "", renglones: rs, agente: "atlas", nombre: "Atlas", color: "#8b5cf6", ahora: en(0))
    let lo = TextoFicha.deTrabajo(id: "f2", elegir: false, titulo: "¿Abro estos 2 archivos?", boton: "Abrir los 2", renglones: rs, agente: "atlas", nombre: "Atlas", color: "#8b5cf6", ahora: en(0))
    let p1 = TextoFicha.primeraDeTrabajo(el), p2 = TextoFicha.primeraDeTrabajo(lo)
    igual(p1.titulo, "¿Dejo que Atlas abra cosas en tu Mac? Elige con cuál empiezo", "la primera vez, eligiendo")
    igual(p2.titulo, "¿Dejo que Atlas abra cosas en tu Mac? Empiezo con estos 2", "la primera vez, varios")
    verdad(p1.casilla == "Para todos mis agentes" && p1.casillaMarcada && p2.casillaMarcada, "con su casilla marcada (una vez para todos)")
    verdad(p1.renglones == rs && p1.elige && p2.principal.id == "todos" && p1.tono == .ambar, "los mismos renglones y botones")
    verdad(p1.pie.contains("Compañero") && !p1.pie.lowercased().contains("monito"), "la app se llama Compañero")
    let d1 = TextoFicha.trabajoDespues(el, ahora: en(90)), d2 = TextoFicha.trabajoDespues(lo, ahora: en(90))
    igual(d1.estado, .despues, "se queda para después")
    igual(d1.titulo, "Atlas quería abrir uno de estos. ¿Cuál abro?", "eligiendo, después")
    igual(d2.titulo, "Atlas quería abrir estos 2 archivos", "varios, después")
    verdad(d1.renglones == rs && d1.elige && d2.principal.id == "todos" && d1.casilla == nil, "con sus renglones; sin casilla")
    verdad(d1.pie.contains("sin despertar a Atlas"), "y dice que lo hace la app directo")
    igual(d1.llego, en(90), "se vuelve a armar al quedarse (0.6 s)")
    igual(d1.id, el.id, "es la misma ficha")
}

/// M-1 (revisión de resultados) · una ficha que te necesita AHORA nunca queda detrás de «Ver todas».
func m1() {
    func f(_ id: String, _ e: EstadoFicha, _ t: TimeInterval) -> FichaBandeja {
        var x = FichaBandeja(id: id, origen: .portero, tono: e == .hecha ? .menta : .ambar, estado: e, agente: "luna", nombre: "Luna", color: "#8b5cf6",
                             titulo: id, principal: BotonFicha(id: "hazlo", titulo: "Abrir"), llego: en(t))
        x.clase = id
        return x
    }
    var b = Bandeja()
    // una mañana de uso: tres viejas sin tocar (dos «para después» y una «ya pasó»)…
    b.poner(f("d1", .despues, 0), ahora: en(0)); b.poner(f("d2", .despues, 1), ahora: en(1)); b.poner(f("c1", .caducada, 2), ahora: en(2))
    // …y llega una que tiene a un agente ESPERANDO
    b.poner(f("e1", .esperando, 100), ahora: en(100))
    let v = b.vista()
    igual(v.first?.id, "e1", "la que espera tu clic ahora va PRIMERO (su cabecita, junto al nido)")
    igual(v.map { $0.id }, ["e1", "d1", "d2", "c1"], "luego las de después; «ya pasó», detrás")
    // con verdes recién llegadas (lo que vio el integrador en vivo): tampoco la tapan
    var g = Bandeja()
    g.poner(f("h1", .hecha, 0), ahora: en(0)); g.poner(f("h2", .hecha, 1), ahora: en(1)); g.poner(f("h3", .hecha, 2), ahora: en(2))
    g.poner(f("e1", .esperando, 3), ahora: en(3))
    igual(g.vista().map { $0.id }, ["e1", "h1", "h2", "h3"], "la que espera, antes que lo que ya quedó")
    // varias esperando: en fila, por orden de llegada (la que lleva más rato, primero; la nueva no se mete delante)
    g.poner(f("e2", .esperando, 4), ahora: en(4))
    igual(g.vista().prefix(3).map { $0.id }, ["e1", "e2", "h1"], "entre las que esperan, en fila")
    // el orden completo: esperando · después · ya pasó · hecho
    var t = Bandeja()
    for (i, x) in [("h", EstadoFicha.hecha), ("c", .caducada), ("d", .despues), ("e", .esperando)].enumerated() { t.poner(f(x.0, x.1, Double(i)), ahora: en(Double(i))) }
    igual(t.vista().map { $0.id }, ["e", "d", "c", "h"], "todas, en su orden")
    // «ya pasó» no se queda para siempre: a los 15 min se va sola; «para después» NO se va (guarda tu pendiente)
    var viejas = Bandeja()
    viejas.poner(f("c1", .caducada, 0), ahora: en(0)); viejas.poner(f("d1", .despues, 0), ahora: en(0))
    verdad(!viejas.tic(ahora: en(Bandeja.caducadaSeVa - 1)) || viejas.ficha("c1") != nil, "antes de su rato, sigue")
    _ = viejas.tic(ahora: en(Bandeja.caducadaSeVa + 1))
    verdad(viejas.ficha("c1") == nil, "«ya pasó» se va sola")
    verdad(viejas.ficha("d1") != nil, "«para después» se queda: es tu pendiente")
    igual(Bandeja.caducadaSeVa, 900, "15 minutos")
    // una «ya pasó» que LLEGÓ como otra cosa cuenta su rato desde que caducó (no desde que llegó)
    var k = Bandeja()
    k.poner(f("x", .esperando, 0), ahora: en(0))
    k.poner(f("x", .caducada, 0), ahora: en(2000))
    _ = k.tic(ahora: en(2100))
    verdad(k.ficha("x") != nil, "recién caducada (aunque llegó hace mucho): todavía se ve")
    _ = k.tic(ahora: en(2000 + Bandeja.caducadaSeVa + 1))
    verdad(k.ficha("x") == nil, "y a sus 15 min se va")
    // un grupo de permisos de su motor conserva su lugar entre los que esperan
    var m = Bandeja()
    m.poner(f("d1", .despues, 0), ahora: en(0)); m.poner(f("d2", .despues, 1), ahora: en(1)); m.poner(f("d3", .despues, 2), ahora: en(2))
    _ = m.ponerDeMotor(agente: "atlas", [motor("p1", "pagina", "https://a.example/"), motor("p2", "pagina", "https://b.example/")], ahora: en(50))
    igual(m.vista().first?.id.hasPrefix("g:"), true, "el grupo que espera, arriba")
}

/// Permisos claros (1-dic, en lugar de M-2) · un dato largo nunca deja «solo No»: llega ENTERO hasta el tope (el mismo
/// del puente), «Ver comando» lo enseña completo y, si de verdad pasaba el tope, la cajita lo dice y se puede aprobar.
func m2() {
    igual(PermisoMotor.topeDato, 20000, "el tope, el mismo del puente (control/base.TOPE_DATO)")
    let largo = String(repeating: "a", count: 900) + " ; echo FIN"
    let p = PermisoMotor.de(["id": "p1", "clase": "comando", "dato": largo])!
    igual(p.dato, largo, "entero: más de las 600 letras de antes")
    igual(p.resto, 0, "cupo")
    for despues in [false, true] {
        let f = TextoFicha.deMotor(p, agente: "atlas", nombre: "Atlas", color: "#8b5cf6", motor: "Claude Code", despues: despues, ahora: t0)
        igual(f.principal.id, despues ? "despues" : "permitir", "con su «Sí» (\(despues ? "después" : "esperando"))")
        igual(f.principal.titulo, "Sí", "«Sí»")
        verdad(f.conNo, "y su «No» al lado: nunca solo «No»")
        igual(f.dato, largo, "«Ver comando» lo enseña entero")
        verdad(!f.pie.contains("página de Workspace"), "sin el pie que mandaba a la página")
    }
    // lo que pasaba el tope: lo cuenta el puente (`resto`) y lo que la app tuviera que cortar, también
    let tope = PermisoMotor.topeDato
    let pasado = PermisoMotor.de(["id": "p2", "clase": "comando", "dato": String(repeating: "b", count: tope), "resto": 1234])!
    igual(pasado.resto, 1234, "lo que no cupo en el puente")
    let enLaApp = PermisoMotor.de(["id": "p3", "clase": "comando", "dato": String(repeating: "c", count: tope + 5)])!
    igual(enLaApp.dato.count, tope, "si la app lo tuviera que cortar, hasta el tope")
    igual(enLaApp.resto, 5, "y lo cuenta igual")
    igual(PermisoMotor.de(["id": "p4", "clase": "comando", "dato": "ls"])!.resto, 0, "uno que cabe, sin cuenta")
    igual(PermisoMotor.de(["id": "p5", "clase": "comando", "dato": "ls", "resto": -3])!.resto, 0, "nunca negativa")
    let f = TextoFicha.deMotor(pasado, agente: "atlas", nombre: "Atlas", color: "#8b5cf6", motor: "", despues: false, ahora: t0)
    verdad(f.dato.hasSuffix("\n… recortado: 1234 caracteres más"), "la cajita lo dice, en su renglón")
    verdad(f.dato.hasPrefix(String(repeating: "b", count: tope)), "después de todo lo que sí cabe")
    igual(f.principal.id, "permitir", "y se puede aprobar igual")
    verdad(f.conNo, "o decir que no")
    igual(TextoFicha.recortado(1), "… recortado: 1 carácter más", "uno, en singular")
    // una de bajo riesgo larga se junta con las demás, con su cuenta adentro
    let pag = PermisoMotor.de(["id": "p6", "clase": "pagina", "dato": "https://a.example/" + String(repeating: "x", count: 500), "resto": 9])!
    var b = Bandeja()
    _ = b.ponerDeMotor(agente: "atlas", [TextoFicha.deMotor(pag, agente: "atlas", nombre: "Atlas", color: "#8b5cf6", motor: "", despues: false, ahora: t0),
                                         motor("p7", "pagina", "https://b.example/"), motor("p8", "pagina", "https://c.example/")], ahora: t0)
    let g = b.vista().filter { $0.id.hasPrefix("g:") }.first
    igual(g.map { b.miembros($0.id).count }, 3, "las tres juntas")
    verdad(g?.dato.contains("… recortado: 9 caracteres más") == true, "y la que no cupo lo dice")
    // una herramienta que la app no conoce: su dato (nombre y lo que manda) se enseña como dato
    let otra = TextoFicha.deMotor(PermisoMotor.de(["id": "p9", "clase": "otra", "dato": "mcp__slack__enviar {\"canal\": \"#general\"}"])!, agente: "atlas", nombre: "Atlas",
                                  color: "#8b5cf6", motor: "", despues: false, ahora: t0)
    verdad(otra.detalle.contains("#general") && otra.principal.id == "permitir", "con sus datos a la vista, se puede permitir")
}

/// Diseño decidido (28-nov) · una ficha abierta a la vez; varias = sus cabecitas; al contestar, la que sigue («2 de 5»).
func cola() {
    func f(_ id: String, _ t: TimeInterval, _ e: EstadoFicha = .esperando, agente: String = "luna") -> FichaBandeja {
        var x = FichaBandeja(id: id, origen: .portero, tono: e == .hecha ? .menta : .ambar, estado: e, agente: agente, nombre: agente,
                             color: "#8b5cf6", titulo: id, principal: BotonFicha(id: "hazlo", titulo: "Sí"), llego: en(t))
        x.clase = id
        return x
    }
    var b = Bandeja()
    verdad(b.abierta == nil && b.cola().cabezas.isEmpty && b.posicion() == nil, "vacía: nada abierto, sin cabecitas")
    b.poner(f("a", 0), ahora: en(0))
    igual(b.abierta, "a", "llega una: se abre (su globo)")
    verdad(b.cola().cabezas.isEmpty, "una sola abierta no lleva cabecita")
    verdad(b.posicion() == nil, "y no dice «1 de 1»")
    igual(b.laAbierta?.id, "a", "la abierta, como se ve")
    // llega otra con una abierta: la abierta NO cambia (lo que vas a apretar no se mueve); la nueva, en su cabecita
    b.poner(f("b", 5), ahora: en(5))
    igual(b.abierta, "a", "la abierta se queda")
    igual(b.cola().cabezas.map { $0.id }, ["a", "b"], "sus cabecitas, en fila: la abierta junto al nido, la nueva detrás")
    verdad(b.posicion()! == (1, 2), "1 de 2")
    for (k, t) in [("c", 6.0), ("d", 7.0), ("e", 8.0)] { b.poner(f(k, t), ahora: en(t)) }
    igual(b.vista().count, 5, "cinco")
    igual(b.cola().cabezas.count, 3, "de más de 4: 3 cabecitas")
    igual(b.cola().mas, 2, "y «+2»")
    verdad(b.cola().cabezas.contains { $0.id == "a" }, "la abierta tiene su cabecita a la vista")
    verdad(b.posicion()! == (1, 5), "1 de 5")
    // «+N» abre la primera que no tiene cabecita a la vista
    let oculta = b.primeraOculta()
    verdad(oculta != nil && !b.cola().cabezas.contains { $0.id == oculta }, "«+N»: la primera escondida (\(oculta ?? "-"))")
    // al contestar la abierta, se abre sola la que sigue: «2 de 5»
    b.quitar("a")
    igual(b.abierta, "b", "se abrió sola la que sigue (la primera de la fila, junto al nido)")
    verdad(b.posicion()! == (2, 5), "2 de 5")
    let segunda = b.abierta!
    b.quitar(segunda)
    verdad(b.posicion()! == (3, 5), "3 de 5")
    // llega otra en medio de la tanda: cuenta en el total, la abierta no se mueve
    let tercera = b.abierta!
    b.poner(f("z", 50), ahora: en(50))
    igual(b.abierta, tercera, "no se mueve")
    verdad(b.posicion()! == (3, 6), "3 de 6")
    igual(b.vista().last?.id, "z", "la nueva, al final de la fila")
    igual(b.cola().cabezas.map { $0.id }, ["c", "d", "e", "z"], "4: todas sus cabecitas, la abierta junto al nido")
    // un clic en una cabecita abre esa
    verdad(b.abrir("z", ahora: en(51)), "se abre la que tocaste")
    igual(b.abierta, "z", "esa")
    // con más de 4, la abierta siempre tiene su cabecita a la vista (aunque esté al final de la fila)
    var w = Bandeja()
    for (k, t) in [("1", 0.0), ("2", 1.0), ("3", 2.0), ("4", 3.0), ("5", 4.0), ("6", 5.0)] { w.poner(f(k, t), ahora: en(t)) }
    _ = w.abrir("6", ahora: en(6))
    igual(w.cola().cabezas.map { $0.id }, ["1", "2", "6"], "3 cabecitas: las 2 primeras de la fila y la abierta")
    igual(w.cola().mas, 3, "y «+3»")
    igual(w.primeraOculta(), "3", "«+3» abre la primera escondida")
    verdad(!b.abrir("no-existe", ahora: en(51)), "una que ya no está, no")
    igual(b.primeraOculta(), nil, "con 4, todas tienen su cabecita: no hay «+N»")
    // ~20 s sin tocarla: se dobla en su cabecita (las cabecitas se quedan; la tanda vuelve a empezar)
    verdad(b.tic(ahora: en(51 + Bandeja.plegarA)), "se dobla")
    verdad(b.plegada && b.laAbierta == nil, "doblada: sin globo")
    igual(b.cola().cabezas.count, Bandeja.cabezas, "y sus cabecitas siguen ahí")
    verdad(b.posicion()! == (1, 4), "la tanda vuelve a empezar")
    // una sola, doblada: su cabecita
    var u = Bandeja()
    u.poner(f("x", 0), ahora: en(0))
    _ = u.tic(ahora: en(Bandeja.plegarA))
    igual(u.cola().cabezas.map { $0.id }, ["x"], "una sola, doblada: se dobla en su cabecita")
    // doblada, llega otra: se abre la que llegó
    u.poner(f("y", 30, .hecha), ahora: en(30))
    igual(u.abierta, "y", "doblada: se abre la que llegó (aunque sea «Terminó»)")
    verdad(!u.plegada, "y se despliega")
    // se van todas: la tanda se acaba
    u.quitar("x"); u.quitar("y")
    verdad(u.abierta == nil && u.respondidas == 0, "vacía: nada abierto y la cuenta en 0")
    // un grupo: contestar las 3 cuenta como UNA
    var g = Bandeja()
    _ = g.ponerDeMotor(agente: "atlas", [motor("p1", "pagina", "https://a.example/"), motor("p2", "pagina", "https://b.example/"),
                                         motor("p3", "pagina", "https://c.example/"), motor("p4", "comando", "ls")], ahora: t0)
    verdad(g.abierta?.hasPrefix("g:") == true || g.abierta == "m:atlas:p4", "se abrió una: \(g.abierta ?? "-")")
    _ = g.abrir("g:atlas|pagina|esperando", ahora: en(1))
    for m in g.miembros("g:atlas|pagina|esperando") { g.quitar(m.id) }
    igual(g.abierta, "m:atlas:p4", "contestado el grupo, se abre la que sigue")
    verdad(g.posicion()! == (2, 2), "2 de 2: el grupo contó como una")
    // al llegar, la que se junta con otras abre su grupo
    var j = Bandeja()
    j.poner(motor("p1", "pagina", "https://a.example/"), ahora: t0)
    _ = j.tic(ahora: en(Bandeja.plegarA))
    j.poner(motor("p2", "pagina", "https://b.example/"), ahora: en(30))
    igual(j.abierta, "g:atlas|pagina|esperando", "doblada, llega una que se junta: se abre su grupo")
}

/// R2 · el medidor de riesgo: de la misma lógica de hoy (tono y clase).
func riesgos() {
    igual(motor("p", "pagina").riesgo, .mira, "leer una página (aunque espere): solo mira")
    igual(motor("p", "internet", despues: true).riesgo, .mira, "buscar, después: solo mira")
    igual(motor("p", "crear").riesgo, .cambia, "crear un archivo: cambia algo")
    igual(motor("p", "cambiar").riesgo, .cambia, "cambiar un archivo: cambia algo")
    igual(motor("p", "comando").riesgo, .delicado, "un comando: delicado")
    igual(motor("p", "borrar").riesgo, .delicado, "borrar: delicado")
    igual(TextoFicha.dePortero(fichaPortero(), nombre: "Z", color: "#8b5cf6", ahora: t0).riesgo, .cambia, "abrir algo (ámbar): cambia algo")
    igual(TextoFicha.dePortero(fichaPortero(.coral), nombre: "Z", color: "#8b5cf6", ahora: t0).riesgo, .delicado, "coral: delicado")
    let h = TextoFicha.hecho(id: "1", texto: "Abrí Calculadora.", agente: "z", nombre: "Z", color: "#8b5cf6", deshacer: nil, ahora: t0)
    igual(h.riesgo, .termino, "lo hecho: terminó")
    igual(TextoFicha.pregunta(agente: "a", nombre: "A", color: "#3b82f6", ahora: t0).riesgo, .mira, "te pregunta: solo mira")
    igual([RiesgoFicha.mira, .cambia, .delicado, .termino].map { $0.barras }, [1, 2, 3, 0], "1, 2 y 3 barritas; «Terminó», su palomita")
    igual([RiesgoFicha.mira, .cambia, .delicado, .termino].map { $0.color }, ["#9db4ff", "#ffcf7a", "#ff8f86", "#9fe3b0"], "sus colores")
    igual([RiesgoFicha.mira, .cambia, .delicado, .termino].map { $0.palabra }, ["Solo mira", "Cambia algo", "Delicado", "Terminó"], "sus palabras")
    igual(motor("p", "comando").json()["riesgo"] as? String, "delicado", "y viaja al espejo")
}

/// 1-dic · el dato (el comando, la ruta, la dirección, el borrador) va escondido de fábrica, también en lo delicado; un
/// enlace chico lo abre, con su nombre según lo que es: «Ver comando», «Ver archivo», «Ver página» o «Ver detalle».
func recortes() {
    igual(VerDato.etiqueta("comando"), "Ver comando", "un comando")
    igual(VerDato.etiqueta("ruta"), "Ver archivo", "una ruta")
    igual(VerDato.etiqueta("url"), "Ver página", "una dirección")
    for t in ["texto", "lista", "app", "", "<b>x</b>"] { igual(VerDato.etiqueta(t), "Ver detalle", "otra cosa (\(t))") }
    igual(VerDato.ocultar, "Ocultar", "abierto: «Ocultar»")
    igual(motor("p", "comando", "ls -la").verDato, "Ver comando", "el permiso de un comando")
    igual(motor("p", "borrar", "/x/a.md").verDato, "Ver archivo", "borrar un archivo")
    igual(motor("p", "crear", "/x/a.md").verDato, "Ver archivo", "crear un archivo")
    igual(motor("p", "pagina", "https://seoul.go.kr/plan").verDato, "Ver página", "leer una página")
    igual(motor("p", "buscar", "ventas").verDato, "Ver detalle", "buscar en sus archivos")
    igual(TextoFicha.dePortero(fichaPortero(), nombre: "Z", color: "#8b5cf6", ahora: t0).verDato, "Ver página", "abrir una dirección (el portero)")
    igual(TextoFicha.grupo([motor("a", "pagina", "https://a.example"), motor("b", "pagina", "https://b.example")], clave: "k").verDato,
          "Ver detalle", "varias juntas")
    // el dato de cada ficha
    let rs = [RenglonFicha(id: "0", titulo: "Ventas 2025.xlsx", detalle: "Documentos"), RenglonFicha(id: "1", titulo: "Meta.xlsx", detalle: "")]
    let lo = TextoFicha.deTrabajo(id: "f", elegir: false, titulo: "¿Abro estos 2?", boton: "Abrir los 2", renglones: rs, agente: "a", nombre: "A", color: "#fff", ahora: t0)
    igual(lo.dato, "Ventas 2025.xlsx — Documentos\nMeta.xlsx", "varios archivos: un renglón por archivo")
    igual(motor("p", "comando", "ls -la").dato, "ls -la", "un permiso: su dato")
    // los colores: los del agente
    let g = ColorFicha.mezcla("#ffffff", 0.22)
    verdad(abs(g.r - (0.22 + 0.78 * 28.0 / 255)) < 0.001, "el globo: su color al 22 % sobre el fondo")
    verdad(ColorFicha.claro("#ffd28d") && !ColorFicha.claro("#3b82f6") && !ColorFicha.claro("#8b5cf6"), "claro u oscuro (las letras del «Sí»)")
    verdad(ColorFicha.rgb("javascript:1") == nil && ColorFicha.rgb("#12345") == nil, "un color que no es color")
    // la forma de cada monito, para su cabecita
    for (k, _) in FormaMonito.caminos {
        let r = FormaMonito.camino(k).boundingBox
        verdad(r.minX >= 0 && r.maxX <= 100 && r.minY >= 0 && r.maxY <= 100 && r.width > 60 && r.height > 60, "\(k): su silueta en 0…100 (\(r))")
    }
    igual(FormaMonito.camino("inventada").boundingBox, FormaMonito.camino("bolita").boundingBox, "una forma que no conozco: bolita")
    let gato = FormaMonito.camino("gatito").boundingBox
    verdad(gato.minY < 10, "el gatito con sus orejas")
}

/// 1-dic · lo delicado ya no pide bajar hasta el final de su dato: se arma a los 0.6 s de verse, como todas (y solo
/// cuenta el clic de una persona). Su dato, como el de todas, va escondido tras «Ver comando».
func delicado() {
    typealias A = ArmadoFicha
    verdad(!A.armada(ms: 0, armaMs: 600), "recién abierta: no")
    verdad(!A.armada(ms: 599, armaMs: 600), "antes de los 0.6 s: no")
    verdad(A.armada(ms: 600, armaMs: 600), "a los 0.6 s: se arma, sin bajar nada")
    verdad(A.armada(ms: 0, armaMs: 0), "lo que no espera (lo hecho, una pregunta), de una vez")
    let largo = (0..<30).map { "echo paso \($0)" }.joined(separator: "\n")
    let c = motor("p", "comando", largo)
    igual(c.riesgo, .delicado, "un comando de 30 renglones: delicado")
    igual(c.armaMs, Tarjeta.armaMs, "con su armado de siempre (0.6 s), ni más ni menos")
    igual(c.dato, largo, "su dato, ENTERO (escondido no es recortado)")
    igual(c.verDato, "Ver comando", "y se ve con «Ver comando»")
    igual(Tarjeta.armaMs, 600, "0.6 s")
}

// — 30-nov · el chat se abre solo cuando tú lo abres: lo doblado no se despliega solo; el puntito cuenta los toques; la
//   propuesta de encargo es una ficha con «Encargar» y «Ahora no» —
func sinAbrirse() {
    var b = Bandeja()
    b.poner(motor("p1", "comando", "ls"), ahora: t0)
    b.poner(motor("p2", "crear", "/x/a.md"), ahora: en(1))
    verdad(b.tic(ahora: en(25)), "a los 20 s se doblan")
    verdad(b.plegada, "dobladas")
    igual(b.poner(motor("p3", "borrar", "/x/b.md"), ahora: en(30)), .nueva, "llega una NUEVA")
    verdad(!b.plegada, "la nueva sí sale (es el aviso)")
    igual(b.laAbierta?.id, "m:atlas:p3", "abierta: la nueva, no las que doblaste")
    b.quitar("m:atlas:p3")
    verdad(b.plegada, "contestada la nueva: lo que doblaste NO se despliega solo")
    igual(b.cuenta, 2, "y sigue contando")
    verdad(b.punto, "con su puntito")
    verdad(b.desplegar(ahora: en(40)), "tu clic en el monito sí las enseña")
    igual(b.laAbierta?.id, "m:atlas:p1", "la primera de la fila")
    b.quitar("m:atlas:p1")
    igual(b.laAbierta?.id, "m:atlas:p2", "y como las pediste tú, al contestar una sale la que sigue")
    // llega ya vista (lo que pedía en el chat que cerraste): doblada, con su número, sin desplegarse
    var c = Bandeja()
    igual(c.poner(TextoFicha.pregunta(agente: "luna", nombre: "Luna", color: "#ff4fa3", ahora: t0), ahora: t0, desplegar: false), .nueva, "llega")
    verdad(c.plegada, "doblada: ya la viste en el chat")
    igual(c.cuenta, 1, "cuenta")
    c.poner(motor("p9", "comando", "ls"), ahora: en(2))
    verdad(!c.plegada, "una nueva sí sale")
    igual(c.laAbierta?.id, "m:atlas:p9", "la nueva, no la ya vista")
    c.quitar("m:atlas:p9")
    verdad(c.plegada, "y la ya vista no se abre sola después")
    // abrir una cabecita (tu clic): solo esa deja de estar doblada
    var d = Bandeja()
    d.poner(motor("a1", "comando", "ls"), ahora: t0); d.poner(motor("a2", "crear", "/x/c.md"), ahora: en(1)); d.poner(motor("a3", "borrar", "/x/d.md"), ahora: en(2))
    d.plegar()
    verdad(d.abrir("m:atlas:a2", ahora: en(3)), "tu clic en su cabecita")
    igual(d.laAbierta?.id, "m:atlas:a2", "esa")
    d.quitar("m:atlas:a2")
    verdad(d.plegada, "las otras siguen dobladas")

    // el puntito de la barra de menú
    igual(PuntoBarra.cuantas(fichas: 2, plegada: true, escondida: false, toques: 0), 2, "fichas dobladas")
    igual(PuntoBarra.cuantas(fichas: 2, plegada: false, escondida: false, toques: 0), 0, "a la vista: sin puntito")
    igual(PuntoBarra.cuantas(fichas: 2, plegada: false, escondida: true, toques: 0), 2, "con el Compañero escondido sí cuentan")
    igual(PuntoBarra.cuantas(fichas: 0, plegada: true, escondida: false, toques: 1), 1, "un encargo terminado (o una respuesta sin leer) cuenta")
    igual(PuntoBarra.cuantas(fichas: 1, plegada: true, escondida: true, toques: 2), 3, "todo junto")
    igual(PuntoBarra.cuantas(fichas: 0, plegada: true, escondida: false, toques: -3), 0, "nada raro")
    igual(PuntoBarra.titulo(0), "", "sin nada: sin puntito")
    igual(PuntoBarra.titulo(1), "●", "uno: el puntito")
    igual(PuntoBarra.titulo(3), "● 3", "varios: su número")
    igual(PuntoBarra.titulo(14), "● 9+", "muchos")
    verdad(PuntoBarra.ayuda(3).contains("3 cosas"), "su globito de ayuda lo dice")

    // la propuesta de encargo, como ficha: lo arma la app, nunca con el título que puso el agente
    let p = TextoFicha.propuesta(id: "p1", agente: "luna", nombre: "Luna", color: "#ff4fa3", pedido: "la minuta de hoy",
                                 puede: "leer y guardar solo en su carpeta", archivo: "Notas.docx", plantilla: "Minuta con pendientes",
                                 casilla: nil, ahora: t0)
    igual(p.id, "enc:p1", "su id")
    igual(p.principal.titulo, "Encargar", "«Encargar»")
    igual(p.noTitulo, "Ahora no", "«Ahora no»")
    igual(p.segundo?.titulo, "Verla en el chat", "y verla en el chat si quieres cambiarle algo")
    verdad(p.titulo.contains("Luna"), "quién")
    verdad(p.partes.contains(ParteFicha(etiqueta: "Pediste", valor: "la minuta de hoy")), "lo que TÚ pediste")
    verdad(p.partes.contains(ParteFicha(etiqueta: "Lleva", valor: "Notas.docx")), "el archivo de verdad")
    verdad(p.partes.contains { $0.etiqueta == "Puede" }, "lo que puede")
    verdad(p.casilla == nil, "acotado: sin casilla")
    verdad(p.armaMs > 0, "su botón se arma (nada de un clic sin querer)")
    let q = TextoFicha.propuesta(id: "p2", agente: "luna", nombre: "Luna", color: "#ff4fa3", pedido: "x", puede: "lo de su página",
                                 archivo: nil, plantilla: nil, casilla: "Igual que en su página: lo de su página", ahora: t0)
    igual(q.casilla, "Igual que en su página: lo de su página", "sin acotar: la casilla de su nivel")
    // 1-dic · un cambio a algo que ya te entregó: la ficha dice «Cambiar «X» → v2» y su botón hace la v2
    let cb = TextoFicha.propuesta(id: "p3", agente: "luna", nombre: "Luna", color: "#ff4fa3", pedido: "hazlo más corto",
                                  puede: "leer y guardar solo en su carpeta", archivo: nil, plantilla: nil, casilla: nil,
                                  ahora: t0, cambio: (nombre: "Avance_v1.pptx", v: 2))
    verdad(cb.titulo.contains("cambiar «Avance_v1.pptx» → v2"), "dice qué cambia: \(cb.titulo)")
    igual(cb.principal.titulo, "Hacer la v2", "su botón")
    igual(cb.principal.id, "encargar", "y es el mismo «Encargar»")
    verdad(cb.partes.contains(ParteFicha(etiqueta: "Cambia", valor: "Avance_v1.pptx (queda junto a la anterior)")), "y dónde queda")
    let v = TextoFicha.propuestaVencida(p)
    verdad(v.pie.contains("Ya no te espera"), "si vence, la ficha lo dice")
    igual(v.principal.id, "encargar", "y todavía se puede encargar")
    var e = Bandeja()
    e.poner(p, ahora: t0)
    igual(e.poner(v, ahora: en(70)), .cambio, "vencida: la misma ficha cambia (no es otra)")
    igual(e.cuenta, 1, "una sola")
}

@main
struct Pruebas {
    static func main() {
        sinAbrirse()
        textos()
        bandeja()
        grupos()
        despues()
        lugar()
        puede()
        junto5()
        m1()
        m2()
        cola()
        riesgos()
        recortes()
        delicado()
        if fallos.isEmpty { print("ok \(hechas)"); exit(0) }
        print("FALLAN \(fallos.count) de \(hechas):")
        fallos.forEach { print("  " + $0) }
        exit(1)
    }
}
