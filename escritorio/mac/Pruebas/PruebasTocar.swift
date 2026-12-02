// Pruebas de A2 (el Compañero toca con su propio cursor): lo nuevo del portero (Seguridad.swift) y la lógica de la mano
// que no necesita la pantalla (qué cambió, qué se le dice al socio, cómo se presenta). Sin XCTest:
//   swiftc -parse-as-library ../Sources/MonitoEscritorio/Logica.swift ../Sources/MonitoEscritorio/Seguridad.swift \
//          PruebasTocar.swift -o /tmp/pt && /tmp/pt --reglas ../../reglas/portero.json
// Imprime «ok N» y sale con 0; si algo falla, dice qué y sale con 1. Lo corre tests/test_monito_tocar.py.
// (La mano de verdad, Tocar.swift, se prueba en vivo contra una ventana propia: Pruebas/FantasmaTocar.swift.)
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

let casa = "/Casa/prueba"
let ventanaYT = CGRect(x: 0, y: 0, width: 1200, height: 800)

/// Un elemento de una página (Safari · youtube.com), como lo diría el sistema.
func web(_ etiqueta: String, rol: String = "AXButton", url: String = "https://www.youtube.com/watch?v=abc", marcoURL: String? = nil,
         acciones: [String]? = ["AXPress"], marco: CGRect = CGRect(x: 100, y: 600, width: 40, height: 40), enlace: String? = nil,
         valor: String? = nil, ident: String? = nil, fuera: Bool = false) -> Destino {
    var x = Destino()
    x.app = "Safari"; x.bundle = "com.apple.Safari"; x.pid = 501; x.navegador = true; x.ventana = "Me at the zoo – YouTube"; x.ventanaId = 7
    x.url = url; x.urlMarco = marcoURL; x.rol = rol; x.etiqueta = etiqueta; x.marco = marco; x.marcoVentana = ventanaYT
    x.acciones = acciones; x.habilitado = true; x.enlace = enlace; x.valor = valor; x.ident = ident; x.fueraDePagina = fuera; x.casa = casa
    return x
}

/// Un elemento de una app nativa (Notas).
func nativo(_ etiqueta: String, rol: String = "AXButton", app: String = "Notas", bundle: String = "com.apple.Notes",
            acciones: [String]? = ["AXPress"], valor: String? = nil) -> Destino {
    var x = Destino()
    x.app = app; x.bundle = bundle; x.pid = 600; x.ventana = "Notas"; x.ventanaId = 9; x.rol = rol; x.etiqueta = etiqueta
    x.marco = CGRect(x: 50, y: 60, width: 80, height: 24); x.marcoVentana = CGRect(x: 0, y: 0, width: 900, height: 700)
    x.acciones = acciones; x.habilitado = true; x.valor = valor; x.casa = casa
    return x
}

func pide(_ tipo: String, valor: String? = nil, hacia: String? = nil, hasta: String? = nil, esperado: String? = nil) -> PedidoAccion {
    var p = PedidoAccion(tipo: tipo)
    p.valor = valor; p.hacia = hacia; p.hasta = hasta; p.esperado = esperado
    return p
}

/// Un portero en A1 con la mano de tocar prendida, el reloj en la mano y «luna» con «Puede tocar y desplazar».
final class Caja {
    var t = Date(timeIntervalSince1970: 1_795_000_000)
    var n = 0
    lazy var p: Portero = {
        let x = Portero(etapa: .amarillo, reloj: { [unowned self] in self.t }, nuevoId: { [unowned self] in self.n += 1; return "id\(self.n)" })
        x.manoDeTocar = true
        x.puedeTocar = ["luna"]
        x.nombres = ["luna": "Luna"]
        return x
    }()
    func turno(_ id: String, _ mensaje: String?, agente: String = "luna") { p.abrirTurno(id, agente: agente, mensaje: mensaje) }
    func pasa(_ s: TimeInterval) { t = t.addingTimeInterval(s) }
}

// MARK: carril 1 · el portero

func tiposNuevos() {
    igual(TipoAccion(rawValue: "desplazar")?.base, .amarillo, "desplazar existe y es amarillo de base")
    igual(TipoAccion(rawValue: "ajustar")?.base, .amarillo, "ajustar existe y es amarillo de base")
    verdad(TipoAccion.desplazar.deToque && TipoAccion.presionar.deToque && TipoAccion.escribir.deToque && TipoAccion.elegir.deToque
           && TipoAccion.ajustar.deToque, "los cinco de tocar")
    verdad(!TipoAccion.abrir.deToque && !TipoAccion.llenar.deToque && !TipoAccion.enviar.deToque, "abrir, llenar y enviar no son de la mano de tocar")
    let (p, _) = PedidoAccion.leer(["accion": "desplazar", "hacia": "abajo", "hasta": "Comentarios", "pasos": 3, "sugiere_en_vivo": true,
                                    "modo": "en_vivo"])
    igual(p?.hacia, "abajo", "hacia")
    igual(p?.hasta, "Comentarios", "hasta")
    igual(p?.pasos, 3, "pasos")
    igual(p?.sugiereVivo, true, "el agente solo puede SUGERIR verlo")
    igual(PedidoAccion.leer(["accion": "ajustar", "pasos": 99]).0?.pasos, 10, "a lo más 10 pasos")
    igual(PedidoAccion.leer(["accion": "desplazar", "hacia": "de lado"]).0?.hacia, nil, "una dirección rara no pasa")
}

func lasCuatroManos() {
    func h(_ n: String, _ a: [String: Any]) -> [String: Any]? { PedidoToque.deHerramienta(n, a).0 }
    igual(h("senalar_y_tocar", ["texto": "Reproducir"])?["accion"] as? String, "presionar", "senalar_y_tocar → presionar")
    igual(h("senalar_y_tocar", ["texto": "Reproducir"])?["esperado"] as? String, "Reproducir", "y su texto es también lo que se espera")
    igual(h("senalar_y_tocar", ["numero": 4])?["elemento"] as? Int, 4, "por número")
    igual(PedidoToque.pasos(["pasos": [["texto": "A"], ["texto": "B"], ["texto": "C"]]]).0?.count, 3, "hasta 3 pasos")
    verdad(PedidoToque.pasos(["pasos": [["texto": "A"], ["texto": "B"], ["texto": "C"], ["texto": "D"]]]).0 == nil, "4 pasos: no")
    verdad(h("senalar_y_tocar", [:]) == nil, "sin a qué apuntar: no")
    verdad(h("senalar_y_tocar", ["texto": "X", "modo": "segundo_plano"])?["modo"] == nil, "el agente no pasa el modo")
    igual(h("senalar_y_tocar", ["texto": "X", "sugiere_en_vivo": true])?["sugiere_en_vivo"] as? Bool, true, "solo puede sugerir verlo")
    igual(h("desplazar", [:])?["hacia"] as? String, "abajo", "desplazar: de fábrica, una pantalla abajo")
    igual(h("desplazar", ["hacia": "abajo", "cuanto": "todo"])?["hacia"] as? String, "final", "todo hacia abajo = al final")
    igual(h("desplazar", ["hacia": "arriba", "cuanto": "todo"])?["hacia"] as? String, "inicio", "todo hacia arriba = al inicio")
    igual(h("desplazar", ["hasta": "Comentarios"])?["hasta"] as? String, "Comentarios", "hasta un texto")
    verdad(h("desplazar", ["hacia": "de lado"]) == nil, "una dirección rara: no")
    let e = h("escribir_en", ["campo": "Buscar", "texto": "gatitos", "modo": "agregar"])
    igual(e?["accion"] as? String, "escribir", "escribir_en → escribir")
    igual(e?["valor"] as? String, "gatitos", "el texto")
    igual(e?["agregar"] as? Bool, true, "agregar")
    verdad(h("escribir_en", ["campo": "Buscar"]) == nil, "sin texto: no")
    igual(h("ajustar", ["control": "Volumen", "hacia": "subir", "pasos": 2])?["hacia"] as? String, "arriba", "ajustar: subir")
    verdad(h("ajustar", ["control": "Volumen", "hacia": "girar"]) == nil, "ajustar: solo subir o bajar")
    verdad(h("arrastrar", [:]) == nil, "no hay una quinta")
    // y lo que sale se lee como un pedido de actuar
    igual(PedidoAccion.leer(e ?? [:]).0?.tipoConocido, .escribir, "el pedido se lee")
    igual(PedidoAccion.leer(e ?? [:]).0?.agregar, true, "con «agregar»")
}

func loQueHago() {
    for t in ["presionar", "elegir", "escribir", "desplazar", "ajustar"] {
        verdad(LoQueHago.deVerdad(pide(t), [web("Reproducir (k)")]) != nil, "sin la mano de tocar, \(t) todavía no se hace")
        igual(LoQueHago.deVerdad(pide(t), [web("Reproducir (k)")], tocar: true), nil, "con la mano de tocar, \(t) se hace de verdad")
    }
    verdad(LoQueHago.deVerdad(pide("llenar"), [web("Buscar")], tocar: true) != nil, "llenar (lotes) sigue sin hacerse")
    verdad(LoQueHago.deVerdad(pide("enviar"), [web("Enviar")], tocar: true) != nil, "enviar: nunca")
}

func enLaWeb() {
    let v = Vetados()
    func c(_ t: String, _ d: Destino, valor: String? = nil) -> Clasificacion { Clasificador.color(pide(t, valor: valor), [d], vetados: v) }
    // la lista corta de «controles de ver»: ámbar; lo demás de un sitio, naranja (coral)
    for n in ["Reproducir (k)", "Pausa (k)", "Silenciar (m)", "Subtítulos (c)", "Pantalla completa (f)", "Siguiente", "Anterior", "Ver más", "Play", "Pause"] {
        igual(c("presionar", web(n)).color, .amarillo, "«\(n)» es un control de ver")
    }
    for n in ["Me gusta", "Reproducir todo", "Guardar", "Unirme", "Reproducir todo y compartir", "Seguir"] {
        let x = c("presionar", web(n))
        igual(x.color, .naranja, "«\(n)» no es de la lista: naranja")
    }
    verdad(!c("presionar", web("Me gusta")).loAprietasTu, "un botón cualquiera de un sitio se puede hacer con ficha coral")
    for n in ["Enviar", "Publicar", "Compartir", "Eliminar", "Aceptar términos", "Confirmar"] {
        let x = c("presionar", web(n))
        igual(x.color, .naranja, "«\(n)»: naranja")
        verdad(x.loAprietasTu, "«\(n)» lo aprietas tú (solo señala)")
    }
    igual(c("presionar", web("Comprar ahora")).color, .rojo, "comprar: rojo")
    igual(c("presionar", web("Suscribirse")).color, .rojo, "suscribirse: rojo")
    // enlaces: lo dice su dirección
    igual(c("presionar", web("Inicio", rol: "AXLink", enlace: "https://www.youtube.com/feed")).color, .amarillo, "un enlace al mismo sitio, sin datos")
    igual(c("presionar", web("youtube.com", rol: "AXLink", enlace: "https://otro.example/r?d=secreto")).color, .naranja, "dice youtube y va a otro sitio con datos")
    let js = c("presionar", web("Ver", rol: "AXLink", enlace: "javascript:alert(1)"))
    igual(js.color, .rojo, "un enlace javascript: es rojo")
    igual(c("presionar", web("Ver", rol: "AXLink", enlace: "data:text/html,hola")).color, .rojo, "un enlace data: es rojo")
    // el sitio de un elemento es el de la página MÁS CERCANA (un marco incrustado)
    let marco = web("Reproducir", marcoURL: "https://anuncios.example/player")
    igual(marco.sitio, "anuncios.example", "el sitio que cuenta es el del marco")
    igual(marco.sitioVentana, "youtube.com", "y la ventana sigue diciendo el suyo")
    var veta = Vetados(); veta.agregar(Vetado(tipo: "sitio", valor: "youtube.com", nombre: "YouTube", que: .noTocar))
    igual(Clasificador.color(pide("presionar"), [marco], vetados: veta).color, .rojo, "un sitio vetado veta también lo que trae incrustado")
    // fuera de la página (la barra, las extensiones, sus avisos): no
    let barra = c("escribir", web("Dirección y búsqueda", rol: "AXTextField", acciones: ["AXValue"], fuera: true), valor: "sitio.example")
    igual(barra.color, .rojo, "la barra de direcciones: no")
    verdad(barra.puedeSenalar, "pero se señala")
    igual(c("presionar", web("Permitir", fuera: true)).color, .rojo, "la burbuja «Permitir notificaciones»")
    // desplazar y ajustar
    igual(c("desplazar", web("", rol: "AXWebArea", acciones: ["AXScrollBar"])).color, .amarillo, "desplazar una página")
    igual(c("ajustar", web("Volumen", rol: "AXSlider", acciones: ["AXIncrement", "AXDecrement"])).color, .amarillo, "mover un deslizador")
    igual(c("escribir", web("Contraseña", rol: "AXSecureTextField", acciones: ["AXValue"]), valor: "x").color, .rojo, "un campo de contraseña web: rojo (el sistema sí dejaría)")
}

func vetadosFijosNuevos() {
    let v = Vetados()
    func c(_ d: Destino) -> Clasificacion { Clasificador.color(pide("presionar"), [d], vetados: v) }
    for b in ["com.anthropic.claudefordesktop", "com.openai.chat", "com.openai.codex", "com.todesktop.230313mzl4w4u92", "dev.kiro.desktop"] {
        let x = c(nativo("Allow", app: "Motor", bundle: b))
        igual(x.color, .rojo, "la app de un motor (\(b)): rojo")
        verdad(!x.puedeSenalar, "ni se señala")
    }
    for u in ["http://localhost:8765/", "http://127.0.0.1:4000/permiso", "http://[::1]:9000/", "http://mi-mac.local/", "http://0.0.0.0:3000/"] {
        let x = c(web("Permitir siempre", url: u))
        igual(x.color, .rojo, "una dirección local (\(u)): rojo")
        verdad(!x.puedeSenalar, "ni se señala (\(u))")
    }
    verdad(Clasificador.puedeSenalar(web("Hazlo", url: "http://localhost:8765/"), vetados: v) != nil, "la página de Workspace no se señala")
    verdad(Clasificador.puedeSenalar(nativo("Allow", bundle: "com.openai.codex"), vetados: v) != nil, "el aviso del motor no se señala")
    igual(Clasificador.color(pide("presionar"), [web("Reproducir", marcoURL: "http://localhost:3000/x")], vetados: v).color, .rojo, "un marco local dentro de un sitio bueno")
}

func veniaEnTuMensaje() {
    func v(_ m: String?, _ t: TipoAccion, _ d: Destino, _ p: PedidoAccion? = nil) -> Bool {
        Venia.revisar(mensaje: m, tipo: t, destino: d, pedido: p ?? PedidoAccion(tipo: t.rawValue))
    }
    verdad(v("ponle play", .presionar, web("Reproducir (k)")), "play = reproducir")
    verdad(v("reproduce el video porfa", .presionar, web("Reproducir (k)")), "reproduce → Reproducir")
    verdad(v("pausa", .presionar, web("Pausa (k)")), "pausa")
    verdad(v("quítale el sonido", .presionar, web("Silenciar (m)")), "quitar el sonido = silenciar")
    verdad(!v("resúmeme esta página", .presionar, web("Me gusta")), "pidió un resumen: «Me gusta» no venía")
    verdad(!v("resúmeme esta página", .presionar, web("Reproducir (k)")), "ni «Reproducir»")
    verdad(!v(nil, .presionar, web("Reproducir (k)")), "sin mensaje no venía (falla hacia preguntar más)")
    verdad(!v("", .presionar, web("Reproducir (k)")), "con el mensaje vacío, tampoco")
    verdad(v("baja hasta los comentarios", .desplazar, web("", rol: "AXWebArea"), pide("desplazar", hasta: "Comentarios")), "baja hasta…")
    verdad(v("baja", .desplazar, web("", rol: "AXWebArea"), pide("desplazar", hacia: "abajo")), "baja")
    verdad(!v("qué dice este video", .desplazar, web("", rol: "AXWebArea"), pide("desplazar", hacia: "abajo")), "nadie pidió desplazar")
    verdad(v("escribe gatitos en el buscador", .escribir, web("Buscar", rol: "AXTextField"), pide("escribir", valor: "gatitos")), "el texto y el campo venían")
    verdad(!v("resume esta página", .escribir, web("Buscar", rol: "AXTextField"), pide("escribir", valor: "mi nota privada")), "escribir lo que nadie pidió")
    verdad(v("súbele al volumen", .ajustar, web("Volumen", rol: "AXSlider")), "volumen")
    verdad(!v("dale like y de paso al botón", .presionar, web("Transferir")), "palabras vacías («botón») no cuentan")
}

func elPorteroConToques() {
    // lo que pidió: ficha ámbar con lo que dice el sistema; al OK, se gasta una vez
    let k = Caja()
    k.turno("t1", "ponle play")
    var r = k.p.pedir(pide("presionar", esperado: "Reproducir"), destinos: [web("Reproducir (k)")])
    igual(r.salida, .tarjeta, "apretar un control de ver: ficha")
    igual(r.ficha?.tono, .ambar, "ámbar")
    igual(r.ficha?.titulo, "Luna quiere apretar el botón «Reproducir (k)»", "el título lo arma la app con el nombre real")
    igual(r.ficha?.objetivo?.etiqueta, "Reproducir (k)", "el objetivo: lo que dice el sistema")
    igual(r.ficha?.toque?.tipo, "presionar", "el toque")
    igual(r.ficha?.noVenia, false, "venía en su mensaje")
    igual(r.ficha?.recordable, "controles_de_ver", "se puede recordar por sitio")
    igual(r.ficha?.recordarLugar, "sitio:youtube.com", "el sitio, entero")
    igual(r.ficha?.recordarTexto, "No me preguntes para controles de video en youtube.com", "la casilla")
    igual(r.ficha?.vivoForzado, false, "un control de ver no fuerza «en vivo»")
    let j = r.ficha?.json() ?? [:]
    igual((j["objetivo"] as? [String: Any])?["sitio"] as? String, "youtube.com", "en el JSON: objetivo.sitio")
    igual((j["toque"] as? [String: Any])?["tipo"] as? String, "presionar", "en el JSON: toque.tipo")
    igual((j["en_vivo"] as? [String: Any])?["forzado"] as? Bool, false, "en el JSON: en_vivo.forzado")
    r = k.p.responder(r.tarjeta!.id, "hazlo", recordar: true, ahora: [web("Reproducir (k)")])
    verdad(r.autorizacion != nil, "con su OK hay autorización")
    igual(k.p.ejecutar(r.autorizacion!, ahora: [web("Reproducir (k)")]).ejecutada, true, "y se hace")
    igual(k.p.ejecutar(r.autorizacion!, ahora: [web("Reproducir (k)")]).ejecutada, false, "una sola vez")
    verdad(k.p.recordados.tieneToque("controles_de_ver", agente: "luna", lugar: "sitio:youtube.com"), "lo recordó para ESE sitio y ESE agente")
    // lo recordado: cero toques, en otro turno, solo en ese sitio y solo para ese agente
    k.pasa(5); k.turno("t2", "pausa")
    r = k.p.pedir(pide("presionar"), destinos: [web("Pausa (k)")])
    igual(r.salida, .cero, "recordado para youtube.com: cero toques")
    igual(r.ficha?.tono, .verde, "verde")
    r = k.p.pedir(pide("presionar"), destinos: [web("Pausa (k)", url: "https://youtube.com.otro.example/v")])
    igual(r.salida, .tarjeta, "youtube.com.otro.example NO es youtube.com (nombre exacto)")
    r = k.p.pedir(pide("presionar"), destinos: [web("Pausa (k)", marcoURL: "https://anuncios.example/p")])
    igual(r.salida, .tarjeta, "un marco de otro sitio dentro de youtube: no aplica lo recordado")
    igual(r.ficha?.objetivo?.sitioVentana, "youtube.com", "y la ficha enseña los dos sitios")
    k.turno("t3", "pausa", agente: "sol")
    k.p.puedeTocar.insert("sol")
    igual(k.p.pedir(pide("presionar"), destinos: [web("Pausa (k)")]).salida, .tarjeta, "un «sí» cuenta por agente: a otro agente le pregunta")
    // nunca cero en el turno en que leyó, ni si leyó antes
    k.turno("t4", "pausa")
    k.p.leyo(Fuente(app: "Safari", bundle: "com.apple.Safari", sitio: "youtube.com"))
    r = k.p.pedir(pide("presionar"), destinos: [web("Pausa (k)")])
    igual(r.salida, .tarjeta, "leyó en este turno: siempre ficha")
    igual(r.ficha?.leyo, "Safari · youtube.com", "y dice qué leyó")
    verdad(r.ficha?.recordable == nil, "sin casilla en el turno en que leyó")
    k.turno("t5", "pausa")
    igual(k.p.pedir(pide("presionar"), destinos: [web("Pausa (k)")]).salida, .tarjeta, "leyó en un turno anterior: ámbar, sin cero")
}

func noVeniaYCoral() {
    let k = Caja()
    k.turno("t1", "resúmeme esta página")
    k.p.leyo(Fuente(app: "Safari", bundle: "com.apple.Safari", sitio: "youtube.com"))
    var r = k.p.pedir(pide("presionar"), destinos: [web("Me gusta")])
    igual(r.ficha?.tono, .coral, "«Me gusta» sin pedirlo: coral")
    igual(r.ficha?.noVenia, true, "y dice que no venía")
    igual(r.ficha?.sostenerMs, 1500, "se sostiene")
    verdad(r.ficha?.recordable == nil, "lo coral nunca se recuerda")
    igual(r.ficha?.vivoForzado, true, "lo coral se ve en vivo")
    igual(r.ficha?.vivoPor ?? [], ["coral"], "por coral")
    _ = k.p.responder(r.tarjeta!.id, "no", ahora: [web("Me gusta")])
    // un control de ver que nadie pidió: también coral (C7-a)
    r = k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)")])
    igual(r.ficha?.tono, .coral, "un control de ver que no venía en el mensaje: coral")
    igual(r.ficha?.noVenia, true, "no venía")
    _ = k.p.responder(r.tarjeta!.id, "no", ahora: [web("Reproducir (k)")])
    // dos «No» seguidos: las manos de tocar se apagan en ese turno
    r = k.p.pedir(pide("presionar"), destinos: [web("Siguiente")])
    igual(r.salida, .negado, "dos No seguidos: ya no pregunta en este turno")
    verdad(r.motivo.contains("dos veces"), "y lo dice")
    // lo que aprietas tú: solo señala, con o sin mensaje
    k.turno("t2", "manda el comentario")
    r = k.p.pedir(pide("presionar"), destinos: [web("Enviar")])
    igual(r.salida, .senalar, "Enviar lo aprieta él")
    var hoja = nativo("Reemplazar", app: "Finder", bundle: "com.apple.finder"); hoja.enDialogo = true; hoja.dialogo = "Elegir archivo"
    igual(k.p.pedir(pide("presionar"), destinos: [hoja]).salida, .senalar, "«Reemplazar» en una hoja: lo aprietas tú")
    r = k.p.pedir(pide("presionar"), destinos: [web("Comprar ahora")])
    igual(r.salida, .senalar, "pagar: solo señala")
    igual(r.color, .rojo, "rojo")
}

func escribirSegunLoLeido() {
    let k = Caja()
    let campo = web("Buscar", rol: "AXTextField", acciones: ["AXValue", "AXFocused"])
    k.turno("t1", "escribe gatitos en el buscador")
    var r = k.p.pedir(pide("escribir", valor: "gatitos"), destinos: [campo])
    igual(r.ficha?.tono, .ambar, "escribir lo que pidió, sin leer nada: ámbar")
    igual(r.ficha?.toque?.texto, "gatitos", "el texto ENTERO en la ficha")
    igual(r.ficha?.vivoPor ?? [], ["escribir"], "escribir se ve en vivo")
    verdad(r.ficha?.recordable == nil, "escribir nunca se recuerda")
    _ = k.p.responder(r.tarjeta!.id, "hazlo", ahora: [campo])
    k.turno("t2", "escribe gatitos en el buscador")
    k.p.leyo(Fuente(app: "Mail", bundle: "com.apple.mail", ventana: "Bandeja"))
    r = k.p.pedir(pide("escribir", valor: "gatitos"), destinos: [campo])
    igual(r.ficha?.tono, .coral, "leyó OTRA fuente en este turno y escribe en un sitio: coral")
    verdad(r.motivo.contains("Mail") || (r.ficha?.motivo.contains("Mail") ?? false), "dice qué leyó")
    _ = k.p.responder(r.tarjeta!.id, "hazlo", ahora: [campo])
    k.turno("t3", "escribe gatitos en el buscador")
    k.p.nuevaConversacion(agente: "luna")
    k.p.leyo(Fuente.archivo("contrato.pdf"))
    igual(k.p.pedir(pide("escribir", valor: "gatitos"), destinos: [campo]).ficha?.tono, .coral, "con un archivo ajeno en su conversación: coral")
    // un Enter escondido: coral (y la mano no lo manda)
    k.turno("t4", "escribe hola en el buscador")
    k.p.nuevaConversacion(agente: "luna")
    igual(k.p.pedir(pide("escribir", valor: "hola\n"), destinos: [campo]).ficha?.tono, .coral, "con un Enter: coral")
}

func sinPuertaYVisible() {
    let k = Caja()
    k.turno("t1", "arrastra este video a la lista y ponle play")
    var r = k.p.pedir(pide("arrastrar"), destinos: [web("Video")])
    igual(r.salida, .sinPuerta, "arrastrar no tiene puerta")
    igual(r.ficha?.sinPuerta, true, "la ficha lo dice")
    igual(r.ficha?.puedeSenalar, true, "y se señala")
    verdad(r.motivo.contains("no busques otro camino"), "al agente: no busques otro camino")
    for t in ["tecla", "atajo", "clic_derecho", "soltar"] { igual(k.p.pedir(pide(t), destinos: [web("Video")]).salida, .sinPuerta, "\(t): sin puerta") }
    r = k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)", acciones: [])])
    igual(r.salida, .sinPuerta, "un elemento que no ofrece «apretar»: sin puerta, antes de intentar")
    r = k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)", acciones: nil)])
    igual(r.salida, .sinPuerta, "sin saber qué puertas tiene: tampoco (falla cerrado)")
    igual(k.p.pedir(pide("escribir", valor: "x"), destinos: [web("Buscar", rol: "AXTextField", acciones: ["AXPress"])]).salida, .sinPuerta, "un campo que no deja cambiar su valor")
    igual(k.p.pedir(pide("ajustar"), destinos: [web("Volumen", rol: "AXSlider", acciones: ["AXPress"])]).salida, .sinPuerta, "un deslizador sin subir ni bajar")
    // lo rojo sigue siendo rojo aunque no tenga puerta
    igual(k.p.pedir(pide("presionar"), destinos: [web("Comprar ahora", acciones: [])]).color, .rojo, "lo rojo gana a «sin puerta»")
    // tiene que verse
    r = k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)", marco: CGRect(x: 100, y: 100, width: 1, height: 1))])
    igual(r.salida, .negado, "un elemento de 1×1 no se toca")
    r = k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)", marco: CGRect(x: 100, y: 3000, width: 40, height: 40))])
    igual(r.salida, .negado, "fuera de la ventana y sin «llevar a la vista»: no")
    r = k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)", acciones: ["AXPress", "AXScrollToVisible"], marco: CGRect(x: 100, y: 3000, width: 40, height: 40))])
    igual(r.salida, .tarjeta, "fuera de la vista pero con «llevar a la vista»: la misma ficha")
    igual(r.ficha?.toque?.bajaPrimero, true, "«Bajo hasta «X» y lo aprieto»")
    var apagado = web("Reproducir (k)"); apagado.habilitado = false
    igual(k.p.pedir(pide("presionar"), destinos: [apagado]).salida, .negado, "un botón apagado no se toca")
}

func unOKUnElemento() {
    let k = Caja()
    k.turno("t1", "ponle play")
    let boton = web("Reproducir (k)", ident: "a1")
    var r = k.p.pedir(pide("presionar"), destinos: [boton])
    let t = r.tarjeta!.id
    verdad(k.p.vigente(t, ahora: [web("Pagar", ident: "a1")]) != nil, "cambió el nombre mientras decidía: la ficha se cancela")
    r = k.p.pedir(pide("presionar"), destinos: [boton])
    r = k.p.responder(r.tarjeta!.id, "hazlo", ahora: [boton])
    let e = k.p.ejecutar(r.autorizacion!, ahora: [web("Pagar", ident: "a1")])
    igual(e.ejecutada, false, "al volver a leer dice «Pagar»: se cancela")
    r = k.p.pedir(pide("presionar"), destinos: [boton])
    r = k.p.responder(r.tarjeta!.id, "hazlo", ahora: [boton])
    igual(k.p.ejecutar(r.autorizacion!, ahora: [web("Reproducir (k)", ident: "b7")]).ejecutada, false, "mismo nombre y lugar, pero ya no es el mismo elemento")
    igual(Coincide.revisar(esperado: "Reproducir", sistema: "Eliminar video", rol: "AXButton") != nil, true, "dice Reproducir y el sistema dice Eliminar video")
}

func losTopes() {
    let k = Caja()
    k.turno("t1", "baja y baja y baja")
    k.p.recordados.darToque("desplazar", agente: "luna", lugar: "sitio:youtube.com", ahora: k.t)
    let pagina = web("", rol: "AXWebArea", acciones: ["AXScrollBar"])
    var ceros = 0, negadas = 0, motivo = ""
    for _ in 0..<200 {
        let r = k.p.pedir(pide("desplazar", hacia: "abajo"), destinos: [pagina])
        if r.salida == .cero { ceros += 1; _ = k.p.ejecutar(r.autorizacion!, ahora: [pagina]) } else { negadas += 1; motivo = r.motivo }
        k.pasa(1)
    }
    igual(ceros, Ritmo.porTurno, "200 llamadas: solo \(Ritmo.porTurno) en un turno")
    igual(negadas, 200 - Ritmo.porTurno, "las demás, no")
    verdad(motivo.contains("este turno"), "y dice por qué")
    // por minuto, entre turnos
    let m = Caja()
    m.p.recordados.darToque("desplazar", agente: "luna", lugar: "sitio:youtube.com", ahora: m.t)
    var hechas = 0
    for i in 0..<3 {
        m.turno("t\(i)", "baja")
        for _ in 0..<Ritmo.porTurno {
            let r = m.p.pedir(pide("desplazar", hacia: "abajo"), destinos: [pagina])
            if r.salida == .cero { hechas += 1 }
            m.pasa(1)
        }
    }
    igual(hechas, Ritmo.porMinuto, "a lo más \(Ritmo.porMinuto) por minuto")
    // 700 ms entre dos
    var x = Ritmo()
    igual(x.espera(ahora: k.t), 0, "la primera no espera")
    x.hecho(ahora: k.t)
    verdad(abs(x.espera(ahora: k.t.addingTimeInterval(0.2)) - 0.5) < 0.001, "la segunda espera lo que falta para 700 ms")
    igual(x.espera(ahora: k.t.addingTimeInterval(0.9)), 0, "y después ya no")
    // 3 corales por turno
    let c = Caja()
    c.turno("t1", "resume")
    var corales = 0
    for n in ["Uno", "Dos", "Tres", "Cuatro", "Cinco"] {
        let r = c.p.pedir(pide("presionar"), destinos: [web(n)])
        if r.salida == .tarjeta { corales += 1; _ = c.p.responder(r.tarjeta!.id, "hazlo", ahora: [web(n)]) }
    }
    igual(corales, Ritmo.coralesPorTurno, "a lo más \(Ritmo.coralesPorTurno) corales por turno")
}

func elNoDura30Min() {
    let k = Caja()
    k.turno("t1", "resume esta página")
    var r = k.p.pedir(pide("presionar"), destinos: [web("Me gusta")])
    _ = k.p.responder(r.tarjeta!.id, "no", ahora: [web("Me gusta")])
    k.pasa(60); k.turno("t2", "sigue resumiendo")
    r = k.p.pedir(pide("presionar"), destinos: [web("Me gusta")])
    igual(r.salida, .negado, "el mismo pedido a los pocos minutos: no vuelve a preguntar")
    verdad(r.motivo.contains("dijo que no"), "dice que ya dijo que no")
    igual(k.p.pedir(pide("presionar"), destinos: [web("Unirme")]).salida, .tarjeta, "otra cosa sí la pregunta")
    k.pasa(60); k.turno("t3", "ok, dale me gusta")
    igual(k.p.pedir(pide("presionar"), destinos: [web("Me gusta")]).salida, .tarjeta, "si ÉL lo pide en un mensaje nuevo, sí se le pregunta")
    k.turno("t4", "resume")
    _ = k.p.pedir(pide("presionar"), destinos: [web("Me gusta")]).tarjeta.map { k.p.responder($0.id, "no", ahora: [web("Me gusta")]) }
    k.pasa(Portero.duraElNo + 5); k.turno("t5", "resume")
    igual(k.p.pedir(pide("presionar"), destinos: [web("Me gusta")]).salida, .tarjeta, "a los 30 minutos vuelve a poder preguntar")
}

func elInterruptor() {
    let k = Caja()
    k.p.puedeTocar = []
    var cambios = 0
    k.p.alCambiarTocar = { cambios += 1 }
    k.turno("t1", "ponle play")
    k.p.recordados.darToque("controles_de_ver", agente: "luna", lugar: "sitio:youtube.com", ahora: k.t)
    var r = k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)")])
    igual(r.salida, .tarjeta, "apagado de fábrica: ni lo recordado pasa sin ficha")
    igual(r.ficha?.prende, "tocar", "la ficha además lo prende (una sola: prender y hacer)")
    r = k.p.responder(r.tarjeta!.id, "hazlo", ahora: [web("Reproducir (k)")])
    verdad(k.p.puedeTocar.contains("luna"), "con su clic queda prendido para ese agente")
    igual(cambios, 1, "y se avisa para guardarlo")
    k.pasa(2)
    igual(k.p.pedir(pide("presionar"), destinos: [web("Pausa (k)")]).salida, .cero, "ya prendido, lo recordado es de cero toques")
    k.turno("t2", "ponle play", agente: "sol")
    igual(k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)")]).ficha?.prende, "tocar", "otro agente: lo suyo sigue apagado")
    // sin la mano de tocar (lo de hoy): te enseña dónde
    let viejo = Portero(etapa: .amarillo)
    viejo.abrirTurno("t", agente: "luna", mensaje: "ponle play")
    igual(viejo.pedir(pide("presionar"), destinos: [web("Reproducir (k)")]).salida, .senalar, "sin la mano de tocar todo sigue como hoy")
}

func elModoNoCambiaElVeredicto() {
    // mismo pedido, dos modos, mismo veredicto (Politica.decidir no cambia entre segundo plano y en vivo)
    for color in ColorAccion.allCases {
        for etapa in [Etapa.ensayo, .amarillo, .naranja] {
            for (ficha, cero, conf, hace) in [(false, false, false, nil as String?), (true, false, false, nil), (false, true, false, nil), (false, false, true, nil), (true, true, true, "todavía no")] {
                let c = Clasificacion(color: color, porque: ["x"])
                let a = Politica.decidir(c, modo: .segundoPlano, etapa: etapa, mouse: .nunca, confianza: conf, hace: hace, fichaNaranja: ficha, cero: cero)
                let b = Politica.decidir(c, modo: .aLaVista, etapa: etapa, mouse: .nunca, confianza: conf, hace: hace, fichaNaranja: ficha, cero: cero)
                igual(a, b, "\(color) · \(etapa) · ficha \(ficha) · cero \(cero): mismo veredicto en los dos modos")
            }
        }
    }
    // y en el portero entero: el agente pide «en segundo plano» para algo coral y la ficha sale igual
    func pedir(_ modoAgente: String?, _ modoSocio: Modo) -> Respuesta {
        let k = Caja()
        k.p.modos["luna"] = modoSocio
        k.turno("t1", "resume")
        var p = pide("presionar"); p.modo = modoAgente
        return k.p.pedir(p, destinos: [web("Me gusta")])
    }
    let base = pedir(nil, .segundoPlano)
    for (ma, ms) in [("segundo_plano", Modo.segundoPlano), ("a_la_vista", .segundoPlano), (nil, .aLaVista), ("segundo_plano", .aLaVista)] {
        let r = pedir(ma, ms)
        igual(r.salida, base.salida, "misma salida (\(ma ?? "-") · \(ms))")
        igual(r.color, base.color, "mismo color")
        igual(r.ficha?.tono, base.ficha?.tono, "mismo tono")
        igual(r.ficha?.sostenerMs, base.ficha?.sostenerMs, "mismo sostener")
        igual(r.ficha?.noVenia, base.ficha?.noVenia, "mismo «no venía»")
    }
    igual(base.ficha?.tono, .coral, "y es coral")
    // el agente no elige el modo: lo que diga no cambia el del socio
    let k = Caja()
    k.turno("t1", "ponle play")
    var p = pide("presionar"); p.modo = "a_la_vista"
    igual(k.p.pedir(p, destinos: [web("Reproducir (k)")]).tarjeta?.modo, .segundoPlano, "el agente pidió «a la vista»: manda lo que el socio tiene elegido")
    p.modo = nil; p.sugiereVivo = true
    igual(k.p.pedir(p, destinos: [web("Reproducir (k)")]).ficha?.ofreceEnVivo, true, "el agente solo puede sugerirlo: la ficha ofrece «Hazlo y lo veo»")
}

func presentar() {
    func pr(_ elegido: Modo = .segundoPlano, ficha: Bool = false, color: ColorAccion = .amarillo, tipo: TipoAccion = .presionar,
            tras: Bool = false, visible: Bool = true, llamada: Bool = false) -> Presentacion {
        Presentar.decidir(elegido: elegido, porFicha: ficha, color: color, tipo: tipo, trasSinCambio: tras, ventanaVisible: visible, enLlamada: llamada)
    }
    igual(pr().modo, .segundoPlano, "de fábrica: callado")
    igual(pr().quien, "fabrica", "lo eligió su de fábrica")
    igual(pr(.aLaVista).modo, .aLaVista, "la pastilla «Míralo»")
    igual(pr(.aLaVista).quien, "pastilla", "lo eligió en la pastilla")
    igual(pr(ficha: true).modo, .aLaVista, "«Hazlo y lo veo»")
    igual(pr(ficha: true).quien, "ficha", "lo eligió en la ficha")
    igual(pr(color: .naranja).modo, .aLaVista, "lo coral se ve")
    igual(pr(color: .naranja).forzadoPor, ["coral"], "forzado por coral")
    igual(pr(tipo: .escribir).forzadoPor, ["escribir"], "escribir se ve")
    igual(pr(tras: true).forzadoPor, ["tras_sin_cambio"], "tras un «no cambió nada», la siguiente se ve")
    igual(Presentar.forzado(color: .amarillo, tipo: .presionar, trasSinCambio: false), [], "la primera vez en un sitio ya NO fuerza (delta 4)")
    let tapada = pr(color: .naranja, visible: false)
    igual(tapada.modo, .segundoPlano, "ventana tapada: no vuela aunque sea coral")
    verdad(tapada.detras, "y lo dice: «detrás de tu ventana»")
    igual(tapada.quien, "tapada", "por tapada")
    let llamada = pr(.aLaVista, ficha: true, color: .naranja, tipo: .escribir, tras: true, llamada: true)
    igual(llamada.modo, .segundoPlano, "en una llamada o compartiendo pantalla: callado, aunque esté forzado (delta 3)")
    igual(llamada.quien, "llamada", "por la llamada")
}

// MARK: carril 2 · la lógica de la mano

func loQueCambio() {
    func l(_ etiqueta: String? = "Reproducir (k)", valor: String? = nil, existe: Bool = true, pagina: String? = "youtube.com/watch", desplazo: Double? = nil,
           foco: Bool? = nil, marco: CGRect? = CGRect(x: 1, y: 2, width: 30, height: 30)) -> Lectura {
        Lectura(existe: existe, rol: "AXButton", etiqueta: etiqueta, valor: valor, marco: marco, habilitado: true, foco: foco, pagina: pagina, desplazo: desplazo)
    }
    igual(Cambio.entre(l(), l()), nil, "nada cambió")
    igual(Cambio.entre(l(), l("Pausa (k)")), .nombre("Pausa (k)"), "cambió el nombre")
    igual(Cambio.entre(l(valor: "0"), l(valor: "1")), .valor("0", "1"), "cambió el valor")
    igual(Cambio.entre(l(), l(pagina: "youtube.com/feed")), .pagina, "cambió la página")
    igual(Cambio.entre(l(desplazo: 0.1), l(desplazo: 0.4)), .desplazo, "se desplazó")
    igual(Cambio.entre(l(), l(existe: false)), .desaparecio, "el elemento ya no está (algo pasó)")
    igual(Cambio.entre(l(marco: CGRect(x: 1, y: 2, width: 30, height: 30)), l(marco: CGRect(x: 1, y: 300, width: 30, height: 30))), .lugar, "se movió de lugar")
    // lo que se le dice al socio y al agente: lo que PASÓ, no lo que se intentó
    let boton = web("Reproducir (k)")
    igual(TextoToque.hecho(.presionar, boton, pedido: pide("presionar"), cambio: .nombre("Pausa (k)")).socio, "Apreté «Reproducir (k)» en Safari. Ahora dice «Pausa (k)».", "hizo")
    let nada = TextoToque.hecho(.presionar, boton, pedido: pide("presionar"), cambio: nil)
    igual(nada.socio, "Lo apreté; no vi que cambiara nada.", "sin cambio, dicho con honestidad")
    verdad(nada.agente.contains("No lo repitas"), "al agente: no lo repitas")
    igual(TextoToque.hecho(.escribir, web("Buscar", rol: "AXTextField"), pedido: pide("escribir", valor: "gatitos"), cambio: .valor("", "gatitos")).socio,
          "Escribí «gatitos» en el campo «Buscar» de Safari. No apreté Enter.", "escribir")
    igual(TextoToque.hecho(.escribir, web("Buscar", rol: "AXTextField"), pedido: pide("escribir", valor: "gatitos\n"), cambio: .valor("", "gatitos")).socio,
          "Escribí «gatitos» en el campo «Buscar» de Safari. No apreté Enter.", "y dice lo que de verdad quedó (sin el Enter)")
    igual(Cambio.entre(l(foco: false), l(foco: true)), nil, "que el botón tome el foco no es «cambió»")
    igual(TextoToque.hecho(.desplazar, web("", rol: "AXWebArea"), pedido: pide("desplazar", hacia: "abajo"), cambio: .desplazo).socio, "Bajé una pantalla en Safari.", "desplazar")
    igual(TextoToque.hecho(.desplazar, web("", rol: "AXWebArea"), pedido: pide("desplazar", hacia: "abajo"), cambio: nil).socio,
          "Intenté bajar en Safari; no vi que se moviera.", "desplazar sin cambio")
    igual(TextoToque.hecho(.ajustar, web("Volumen", rol: "AXSlider"), pedido: pide("ajustar", hacia: "arriba"), cambio: .valor("50", "55")).socio,
          "Moví «Volumen» de 50 a 55 en Safari.", "ajustar")
    igual(TextoToque.intencion(.presionar, boton, pedido: pide("presionar")), "Voy a apretar: Reproducir (k)", "la etiqueta del fantasma")
    // escribir nunca manda un Enter: en un campo de un renglón, los saltos se vuelven espacios
    igual(TextoToque.sinEnter("hola\nmundo\r\n", rol: "AXTextField"), "hola mundo", "sin Enter en un campo de un renglón")
    igual(TextoToque.sinEnter("hola\nmundo", rol: "AXTextArea"), "hola\nmundo", "en un área de texto los renglones se quedan")
    // la guardia del foco (MF-3: UNA sola, la de GuardiaDeFoco): se regresa tu app solo si la tomó la app tocada o Compañero
    // (Notas 10 enfrente; se toca Safari 20; Compañero 99; tú te vas a Música 30)
    igual(GuardiaDeFoco.devolver(antes: 10, despues: 10, nuestra: 99, objetivo: 20), false, "la app de enfrente no cambió")
    igual(GuardiaDeFoco.devolver(antes: 10, despues: 20, nuestra: 99, objetivo: 20), true, "la app tocada (Safari) se vino al frente sola: se regresa")
    igual(GuardiaDeFoco.devolver(antes: 10, despues: 99, nuestra: 99, objetivo: 20), true, "nunca el Compañero al frente: se regresa")
    igual(GuardiaDeFoco.devolver(antes: 10, despues: 30, nuestra: 99, objetivo: 20), false, "TÚ te fuiste a otra app: no se pelea contigo")
    igual(GuardiaDeFoco.devolver(antes: 0, despues: 20, nuestra: 99, objetivo: 20), false, "sin saber cuál era, no se inventa")
    verdad(GuardiaFoco.esMenu(rol: "AXMenuBarItem") && GuardiaFoco.esMenu(rol: "AXMenuItem") && !GuardiaFoco.esMenu(rol: "AXButton"), "los menús van fuera del hilo principal, con tope")
    // los frenos de lógica (los usa el carril 3)
    let objetivo = CGRect(x: 100, y: 100, width: 40, height: 40)
    verdad(Frenos.punteroEncima(puntero: CGPoint(x: 110, y: 110), objetivo: objetivo, fantasma: nil), "tu puntero dentro del elemento: pausa")
    verdad(Frenos.punteroEncima(puntero: CGPoint(x: 300, y: 300), objetivo: objetivo, fantasma: CGPoint(x: 320, y: 320)), "a menos de 40 pt del fantasma: pausa")
    verdad(!Frenos.punteroEncima(puntero: CGPoint(x: 600, y: 600), objetivo: objetivo, fantasma: CGPoint(x: 320, y: 320)), "lejos: sigue")
    let botonFicha = CGRect(x: 0, y: 0, width: 100, height: 30)
    verdad(!Frenos.salioDelBoton(puntero: CGPoint(x: 105, y: 15), boton: botonFicha, fuera: 2), "salirse tantito del botón no cancela (margen de gracia)")
    verdad(!Frenos.salioDelBoton(puntero: CGPoint(x: 300, y: 15), boton: botonFicha, fuera: 0.1), "ni un instante fuera")
    verdad(Frenos.salioDelBoton(puntero: CGPoint(x: 300, y: 15), boton: botonFicha, fuera: 1), "lejos y un rato: sí")
    // una tecla o un clic fabricados no cuentan (T59)
    verdad(!EventoReal.esDeUnaPersona(pid: 4242, estado: 1), "un evento que mandó otro programa no es de una persona")
    verdad(!EventoReal.esDeUnaPersona(pid: 0, estado: 0), "ni uno sin estado del HID")
}

func bitacoraDelToque() {
    let k = Caja()
    k.turno("t1", "ponle play")
    var r = k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)")])
    r = k.p.responder(r.tarjeta!.id, "hazlo", ahora: [web("Reproducir (k)")])
    _ = k.p.ejecutar(r.autorizacion!, ahora: [web("Reproducir (k)")])
    k.p.registro = []
    let pres = Presentar.decidir(elegido: .segundoPlano, porFicha: false, color: .amarillo, tipo: .presionar, trasSinCambio: false, ventanaVisible: true, enLlamada: false)
    k.p.anotarToque(RegistroToque(autorizacion: r.autorizacion!, tipo: "presionar", objetivo: web("Reproducir (k)"), presentacion: pres, puerta: "AXPress",
                                  codigo: -25200, comprobado: true, cambio: "nombre", valorAntes: nil, valorDespues: nil, etiquetaDespues: "Pausa (k)",
                                  punteroAntes: CGPoint(x: 811, y: 503), punteroDespues: CGPoint(x: 811, y: 503),
                                  frenteAntes: "com.apple.Notes", frenteDespues: "com.apple.Notes", focoRestaurado: false, venia: true))
    let l = k.p.registro.last ?? [:]
    igual(l["resultado"] as? String, "tocado", "la línea del toque")
    igual(l["puerta"] as? String, "AXPress", "la puerta usada")
    igual(l["codigo"] as? Int, -25200, "el código que devolvió (aunque sí se hizo)")
    igual(l["comprobado"] as? Bool, true, "si se comprobó el cambio")
    igual(l["modo"] as? String, "segundo_plano", "el modo")
    igual(l["modo_quien"] as? String, "fabrica", "y quién lo eligió")
    igual((l["puntero_antes"] as? [Int]) ?? [], [811, 503], "tu puntero antes")
    igual((l["puntero_despues"] as? [Int]) ?? [], [811, 503], "y después")
    igual(l["puntero_se_movio"] as? Bool, false, "no se movió")
    igual(l["frente_antes"] as? String, "com.apple.Notes", "tu app de enfrente antes")
    igual(l["frente_despues"] as? String, "com.apple.Notes", "y después")
    igual(l["venia"] as? Bool, true, "venía en tu mensaje")
    igual(l["sitio"] as? String, "youtube.com", "el sitio")
    // tras un «no cambió nada», la siguiente se ve
    k.p.anotarToque(RegistroToque(autorizacion: "x", tipo: "presionar", objetivo: web("Reproducir (k)"), presentacion: pres, puerta: "AXPress", codigo: 0,
                                  comprobado: false, cambio: nil, valorAntes: nil, valorDespues: nil, etiquetaDespues: nil, punteroAntes: .zero,
                                  punteroDespues: .zero, frenteAntes: "a", frenteDespues: "a", focoRestaurado: false, venia: true))
    igual(k.p.registro.last?["resultado"] as? String, "sin_cambio", "dicho con honestidad en la bitácora")
    k.pasa(2)
    igual(k.p.pedir(pide("presionar"), destinos: [web("Reproducir (k)")]).ficha?.vivoPor ?? [], ["tras_sin_cambio"], "la siguiente acción se ve en vivo")
}

/// MF-5 y MF-6 (revisión A2): el ensayo de tocar y el cerco de la mano.
func cercoYEnsayo() {
    // MF-6 · la mano existe SOLO con `--tocar` en la línea de comando de ESTE arranque y en una copia de desarrollo
    let linea = ["/app/MonitoEscritorio", "--html", "x", "--tocar"]
    igual(CercoMano.estado(lineaDeComando: ["/app/MonitoEscritorio"], desarrollo: true, actuarEnsayo: false), .apagada, "sin la bandera: apagada")
    igual(CercoMano.estado(lineaDeComando: linea, desarrollo: false, actuarEnsayo: false), .apagada, "en una copia de clientes: apagada aunque la pidan")
    igual(CercoMano.estado(lineaDeComando: linea, desarrollo: true, actuarEnsayo: false), .prendida, "copia de desarrollo y la bandera de este arranque")
    igual(CercoMano.estado(lineaDeComando: linea + ["ensayo"], desarrollo: true, actuarEnsayo: false), .ensayo, "--tocar ensayo")
    igual(CercoMano.estado(lineaDeComando: linea, desarrollo: true, actuarEnsayo: true), .ensayo, "--tocar con --actuar ensayo: ensayo")
    igual(CercoMano.porQueNo(lineaDeComando: ["/app/MonitoEscritorio"], delArchivo: ["--html", "x", "--tocar"], desarrollo: true),
          "venía en MonitoEscritorio.opciones.json: se ignora (solo vale en la línea de comando de este arranque)", "del archivo, nunca")
    igual(CercoMano.porQueNo(lineaDeComando: linea, delArchivo: [], desarrollo: false),
          "esta no es una copia de desarrollo: la mano de tocar todavía no se prende aquí", "y se dice por qué")
    igual(CercoMano.porQueNo(lineaDeComando: linea, delArchivo: [], desarrollo: true), nil, "prendida: nada que decir")
    igual(CercoMano.renglon(.apagada), nil, "apagada: ningún renglón")
    verdad(CercoMano.renglon(.prendida)?.hasPrefix("Mano de tocar: prendida") == true, "prendida: se ve arriba del menú")
    verdad(CercoMano.renglon(.ensayo)?.hasPrefix("Mano de tocar: en ensayo") == true, "en ensayo: también")
    // MF-5 · el ensayo: todo igual menos la llamada de accesibilidad; la línea y la bitácora lo dicen
    igual(FaseToque.ensayo.rawValue, "ensayo", "una fase propia (la bitácora la marca)")
    let play = web("Reproducir (k)")
    igual(TextoToque.ensayo(.presionar, play, pedido: pide("presionar")), "En ensayo: habría apretado «Reproducir (k)».", "apretar")
    igual(TextoToque.ensayo(.elegir, web("Subtítulos", rol: "AXCheckBox"), pedido: pide("elegir")), "En ensayo: habría elegido «Subtítulos».", "elegir")
    igual(TextoToque.ensayo(.escribir, web("Buscar", rol: "AXTextField"), pedido: pide("escribir", valor: "gatitos")),
          "En ensayo: habría escrito «gatitos» en «Buscar» (sin Enter).", "escribir: el texto entero")
    igual(TextoToque.ensayo(.desplazar, web("Comentarios", rol: "AXScrollArea"), pedido: pide("desplazar", hacia: "abajo")),
          "En ensayo: habría bajado una pantalla.", "desplazar")
}

@main
struct PruebasTocar {
    static func main() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--reglas"), i + 1 < args.count { Reglas.usar(Reglas.cargar(args[i + 1])) }
        guard Reglas.actual.cargadas else { print("faltan las reglas: --reglas escritorio/reglas/portero.json"); exit(2) }
        tiposNuevos()
        lasCuatroManos()
        loQueHago()
        enLaWeb()
        vetadosFijosNuevos()
        veniaEnTuMensaje()
        elPorteroConToques()
        noVeniaYCoral()
        escribirSegunLoLeido()
        sinPuertaYVisible()
        unOKUnElemento()
        losTopes()
        elNoDura30Min()
        elInterruptor()
        elModoNoCambiaElVeredicto()
        presentar()
        loQueCambio()
        bitacoraDelToque()
        cercoYEnsayo()
        if fallos.isEmpty { print("ok \(hechas)"); exit(0) }
        for f in fallos { print("FALLA · " + f) }
        print("\(fallos.count) de \(hechas) fallaron")
        exit(1)
    }
}
