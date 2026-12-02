// Pruebas de VozLogica.swift (la voz del monito), sin XCTest y sin micrófono:
//   swiftc -parse-as-library ../Sources/MonitoEscritorio/VozLogica.swift PruebasVoz.swift -o /tmp/pv && /tmp/pv
// Imprime «ok N» y sale con 0; si algo falla, dice qué y sale con 1. Lo corre tests/test_monito_voz.py.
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

func camino() {
    typealias M = VozLogica.Mac
    var r = VozLogica.camino(M(mayor: 26, analizador: ["es-MX", "es-ES", "en-US"], enLaMac: ["es-MX"]), idioma: "es-MX")
    igual(r.camino, .analizador, "macOS 26 con español: el analizador (solo Micrófono)")
    igual(r.idioma, "es-MX", "el idioma pedido")
    r = VozLogica.camino(M(mayor: 15, analizador: ["es-MX"], enLaMac: ["es_ES", "en-US"]), idioma: "es-MX")
    igual(r.camino, .clasico, "macOS 15: el de siempre, aunque alguien diga que hay analizador")
    igual(r.idioma, "es-ES", "sin el de México, otro español que sí esté en la Mac")
    r = VozLogica.camino(M(mayor: 26, analizador: ["en-US"], enLaMac: ["es-MX"]), idioma: "es-MX")
    igual(r.camino, .clasico, "macOS 26 sin español en el analizador: el de siempre, en la Mac")
    r = VozLogica.camino(M(mayor: 14, analizador: [], enLaMac: ["en-US"]), idioma: "es-MX")
    igual(r.camino, .ninguno(VozLogica.sinEspanol(mayor: 14)), "sin español en la Mac no se dicta (nunca en línea)")
    verdad(VozLogica.sinEspanol(mayor: 14).contains("no lo hago") && VozLogica.sinEspanol(mayor: 14).contains("macOS 26"), "y lo dice claro")
    verdad(!VozLogica.sinEspanol(mayor: 26).contains("macOS 26"), "a quien ya tiene macOS 26 no se le promete macOS 26")
    igual(VozLogica.idioma(preferidos: ["en-US", "es_ES"]), "es-ES", "el español de tu Mac")
    igual(VozLogica.idioma(preferidos: ["en-US", "fr-FR"]), "es-MX", "sin español entre tus idiomas: México")
    igual(VozLogica.idioma(preferidos: ["es-419", "es"]), "es-MX", "un español sin país que sirva: México")
}

func permisos() {
    typealias V = VozLogica
    igual(V.paso(.analizador, microfono: .sinDecidir, reconocimiento: .sinDecidir), .avisar(V.fraseMicrofono),
          "la primera vez: la frase, antes del aviso de macOS")
    verdad(V.fraseMicrofono.contains("no sale de tu Mac") && !V.fraseMicrofono.contains("Reconocimiento"),
           "la frase dice lo que pasa y solo nombra el permiso que se pide")
    igual(V.paso(.analizador, microfono: .si, reconocimiento: .sinDecidir), .seguir,
          "el analizador no pide Reconocimiento de voz")
    igual(V.paso(.clasico, microfono: .sinDecidir, reconocimiento: .sinDecidir), .avisar(V.fraseClasico), "el de siempre: dos")
    verdad(V.fraseClasico.contains("dos permisos"), "y lo dice")
    igual(V.paso(.clasico, microfono: .si, reconocimiento: .sinDecidir), .avisar(V.fraseClasico), "falta el segundo")
    igual(V.paso(.clasico, microfono: .si, reconocimiento: .si), .seguir, "con los dos")
    igual(V.paso(.analizador, microfono: .no, reconocimiento: .si), .apagado(V.microfonoApagado), "dijiste que no: cómo se prende")
    igual(V.paso(.clasico, microfono: .si, reconocimiento: .no), .apagado(V.reconocimientoApagado), "el otro apagado")
}

func caja() {
    igual(VozLogica.unir("", " hola mundo "), "hola mundo", "caja vacía")
    igual(VozLogica.unir("Oye,", "ábreme el Excel"), "Oye, ábreme el Excel", "con su espacio")
    igual(VozLogica.unir("Oye, ", "ábreme"), "Oye, ábreme", "sin doble espacio")
    igual(VozLogica.unir("lo mío", "  "), "lo mío", "sin dictado, lo tuyo queda igual")
}

/// ⌥ Espacio: solo la barra, para escribir. Un toque la abre o la cierra; mantenerlo ya no habla (hablar es ⌥ ⌘): se
/// porta como un toque. Con algo en vuelo, ese mismo toque es el pánico (lo decide Monito.alternarBarra).
func atajo() {
    typealias A = VozLogica.Accion
    var p = VozLogica.Pulsacion()
    igual(p.baja(), [A.alternar], "un toque abre o cierra la barra al apretar")
    igual(p.sube(), [], "y soltar no hace nada más")

    p = VozLogica.Pulsacion()
    igual(p.baja(), [A.alternar], "mantenerlo: lo mismo que un toque…")
    igual(p.baja(desdeLaAnterior: 0.05), [], "…la tecla mantenida (macOS repite el aviso) no la vuelve a alternar…")
    igual(p.baja(desdeLaAnterior: 0.6), [], "…aunque la sigas manteniendo")
    igual(p.sube(), [], "al soltar no dicta ni la cierra")
    igual(p.baja(desdeLaAnterior: 0.2), [A.alternar], "el toque siguiente, otra vez")
    verdad(!p.baja(desdeLaAnterior: 9).contains(A.empezar), "mantener ⌥ Espacio nunca empieza a oír")

    // macOS nunca avisó que la soltaste: el atajo no se queda atorado
    p = VozLogica.Pulsacion()
    _ = p.baja()
    igual(p.baja(desdeLaAnterior: 4), [A.alternar], "otra pulsación de verdad (más de un segundo después): cuenta")
}

/// ⌥ ⌘, las dos solas: mantenerlas es hablar. No estorban a los atajos que las usan (⌥⌘Esc, ⌥⌘D, arrastrar con ⌥ ⌘ en
/// Finder…): con otra tecla, otro modificador o un clic, era un atajo de otra app.
func teclas() {
    typealias A = VozLogica.Accion
    typealias T = VozLogica.PulsacionTeclas
    typealias Mo = VozLogica.Modificadores
    let nada = Mo(), op = Mo(opcion: true), cmd = Mo(comando: true), ambas = Mo(opcion: true, comando: true)
    let conOtro = Mo(opcion: true, comando: true, otro: true)

    // las banderas de un aviso de macOS (NSEvent.ModifierFlags): ⌥ 1<<19 y ⌘ 1<<20; ⇧, ⌃ y fn son «otro»
    igual(Mo(raw: 0x80000 | 0x100000), ambas, "⌥ ⌘")
    igual(Mo(raw: 0x80000 | 0x100000 | 0x10000), ambas, "Bloq Mayús prendido no estorba (es un candado, no una tecla apretada)")
    igual(Mo(raw: 0x80000 | 0x100000 | 0x20 | 0x08), ambas, "el lado (izquierda o derecha) no cuenta")
    igual(Mo(raw: 0x80000 | 0x100000 | 0x20000), conOtro, "⇧ es otro")
    igual(Mo(raw: 0x80000 | 0x100000 | 0x40000), conOtro, "⌃ también")
    igual(Mo(raw: 0x80000 | 0x100000 | 0x800000), conOtro, "y fn")
    igual(Mo(raw: 0x80000), op, "solo ⌥")
    verdad(ambas.solas && !conOtro.solas && !op.solas && !cmd.solas, "«solas»: ⌥ y ⌘, y nada más")

    // las dos solas y mantenidas: a los 0.35 s escucha; al soltar cualquiera, termina (y se manda)
    var t = T()
    igual(t.modificadores(op, enVuelo: false), [], "solo ⌥: nada")
    igual(t.modificadores(ambas, enVuelo: false), [A.armarReloj], "⌥ y ⌘: a ver si es hablar")
    igual(t.vence(), [A.empezar], "pasó `mantener` con las dos solas: escucha")
    igual(t.vence(), [], "una sola vez")
    igual(t.modificadores(ambas, enVuelo: false), [], "el mismo aviso otra vez no cambia nada")
    igual(t.modificadores(cmd, enVuelo: false), [A.parar], "soltar ⌥: termina (y se manda)")
    igual(t.modificadores(nada, enVuelo: false), [], "y soltar la otra ya no hace nada")
    t = T()
    _ = t.modificadores(cmd, enVuelo: false)
    igual(t.modificadores(ambas, enVuelo: false), [A.armarReloj], "⌘ primero y luego ⌥: igual")
    igual(t.vence(), [A.empezar], "escucha")
    igual(t.modificadores(op, enVuelo: false), [A.parar], "soltar ⌘ también termina")

    // un toque de ⌥ ⌘ (menos de 0.35 s): no pasa nada
    t = T()
    _ = t.modificadores(ambas, enVuelo: false)
    igual(t.modificadores(op, enVuelo: false), [A.quitarReloj], "soltaste una antes de tiempo: nada")
    igual(t.vence(), [], "y el reloj ya no escucha")

    // otra tecla antes de tiempo (⌥⌘Esc, ⌥⌘D, ⌥⌘H…): no pasa nada, ni aunque sigas con las dos apretadas
    t = T()
    _ = t.modificadores(ambas, enVuelo: false)
    igual(t.otra(), [A.quitarReloj], "⌥ ⌘ y una tecla: era un atajo")
    igual(t.vence(), [], "no escucha")
    igual(t.modificadores(ambas, enVuelo: false), [], "ni aunque sigas con las dos apretadas")
    _ = t.modificadores(nada, enVuelo: false)
    igual(t.modificadores(ambas, enVuelo: false), [A.armarReloj], "ya las soltaste: la siguiente vez sí cuenta")
    // un clic antes de tiempo (arrastrar con ⌥ ⌘ en Finder): igual
    t = T()
    _ = t.modificadores(ambas, enVuelo: false)
    igual(t.otra(), [A.quitarReloj], "⌥ ⌘ y un clic: no pasa nada")
    igual(t.vence(), [], "no escucha")
    // otro modificador antes de tiempo (⇧, ⌃, fn): igual
    t = T()
    _ = t.modificadores(ambas, enVuelo: false)
    igual(t.modificadores(conOtro, enVuelo: false), [A.quitarReloj], "⌥ ⌘ y ⇧: no pasa nada")
    igual(t.modificadores(ambas, enVuelo: false), [], "soltar ⇧ no la vuelve hablar")
    igual(t.vence(), [], "no escucha")
    // ⇧ primero y luego ⌥ ⌘ (⇧⌥⌘…): nunca fueron las dos solas
    t = T()
    _ = t.modificadores(Mo(otro: true), enVuelo: false)
    igual(t.modificadores(conOtro, enVuelo: false), [], "⇧⌥⌘: no")
    igual(t.modificadores(ambas, enVuelo: false), [], "aunque sueltes ⇧ al final")
    // ⌘ con una tecla (⌘C) y luego ⌥: tampoco
    t = T()
    _ = t.modificadores(cmd, enVuelo: false)
    igual(t.otra(), [], "⌘C")
    igual(t.modificadores(ambas, enVuelo: false), [], "y luego ⌥: era otra cosa")
    // escribir sin ⌥ ni ⌘ no cambia nada
    t = T()
    igual(t.otra(), [], "una tecla sola: nada")
    igual(t.modificadores(ambas, enVuelo: false), [A.armarReloj], "y luego ⌥ ⌘ sí cuentan")

    // ya escuchando: otra tecla, otro modificador o un clic lo cancelan (no se manda; lo oído queda en la caja)
    t = T()
    _ = t.modificadores(ambas, enVuelo: false)
    _ = t.vence()
    igual(t.otra(), [A.cancelar], "escuchando y una tecla: se cancela sin mandar")
    igual(t.modificadores(cmd, enVuelo: false), [], "y soltar ya no manda")
    igual(t.modificadores(ambas, enVuelo: false), [], "ni vuelve a escuchar sin soltar las dos")
    t = T()
    _ = t.modificadores(ambas, enVuelo: false)
    _ = t.vence()
    igual(t.otra(), [A.cancelar], "escuchando y un clic: igual")
    t = T()
    _ = t.modificadores(ambas, enVuelo: false)
    _ = t.vence()
    igual(t.modificadores(conOtro, enVuelo: false), [A.cancelar], "escuchando y ⇧: igual")
    igual(t.modificadores(nada, enVuelo: false), [], "soltar todo: nada se manda")

    // con algo en vuelo (el agente haciendo algo en tu pantalla), ⌥ ⌘ no escuchan
    t = T()
    igual(t.modificadores(ambas, enVuelo: true), [], "con algo en vuelo: nada")
    igual(t.vence(), [], "ni aunque las mantengas")
    _ = t.modificadores(nada, enVuelo: false)
    igual(t.modificadores(ambas, enVuelo: false), [A.armarReloj], "ya sin nada en vuelo, sí")

    // el tope: escuchando con las dos abajo, a los 120 s Voz deja de oír (no se manda) y no vuelve a empezar solo
    t = T()
    _ = t.modificadores(ambas, enVuelo: false)
    _ = t.vence()
    igual(t.modificadores(ambas, enVuelo: false), [], "siguen abajo: nada")
    igual(t.vence(), [], "no vuelve a empezar solo")
    igual(t.modificadores(nada, enVuelo: false), [A.parar], "al soltar, «parar» (si ya no oye, Voz no hace nada)")
    igual(VozLogica.alTerminar("Ábreme el Excel de ventas", origen: .atajo, ajuste: .mandar, tope: true), .caja, "al tope no se manda: a la caja")
    // tres segundos (o más) con las dos abajo sin decir nada: lo de siempre (no se manda nada, y nunca más de 2 minutos)
    if case .corto(let n) = VozLogica.alTerminar("", origen: .atajo, ajuste: .mandar) {
        verdad(n.contains("no mandé nada"), "sin nada oído no sale nada: \(n)")
    } else { verdad(false, "sin nada oído: corto") }
    verdad(VozLogica.tope == 120, "el tope de siempre")

    // sin Accesibilidad, ⌥ ⌘ no funcionan: se dice UNA vez, en la burbuja (nunca un aviso de macOS)
    typealias V = VozLogica
    verdad(V.avisarSinAccesibilidad(posibles: true, listas: false, visto: false), "sin el permiso: se dice")
    verdad(!V.avisarSinAccesibilidad(posibles: true, listas: false, visto: true), "ya lo viste: nunca más")
    verdad(!V.avisarSinAccesibilidad(posibles: true, listas: true, visto: false), "con el permiso, ⌥ ⌘ funcionan: nada que decir")
    verdad(!V.avisarSinAccesibilidad(posibles: false, listas: false, visto: false), "una copia de prueba (sin atajos) no lo dice")
    let f = V.sinAccesibilidad
    verdad(f.contains("⌥ ⌘") && f.contains("Accesibilidad") && f.contains("Ajustes") && f.contains("clic")
           && f.contains("micrófono de la caja") && !f.contains("\n"), "dice qué falta, dónde se prende y qué sí sirve: \(f)")
}

func leer() {
    let t = """
    ## Listo
    Abrí **el Excel** de `ventas` y vendimos $245,000. Mira [el reporte](https://ejemplo.mx/r?a=1).
    ```
    print("no se lee")
    ```
    - Uno
    - Dos

    📄 /Users/x/deliverables/a/A_v1.pdf
      1 — abrir el archivo        2 — revelar en Finder        3 — seguir con la conversación
    🧠 check ✓ — nada nuevo
    """
    let l = VozLogica.paraLeer(t)
    verdad(l.hasPrefix("Listo\nAbrí el Excel de ventas y vendimos $245,000. Mira el reporte."), "sin signos de formato: \(l)")
    verdad(!l.contains("print") && !l.contains("https") && !l.contains("🧠") && !l.contains("revelar") && !l.contains("deliverables"),
           "sin código, ligas, el bloque del final ni el menú de archivo: \(l)")
    verdad(l.hasSuffix("Uno\nDos"), "las viñetas, sin su guion: \(l)")
    let largo = String(repeating: "Una frase completa. ", count: 200)
    let c = VozLogica.paraLeer(largo, tope: 300)
    verdad(c.count <= 300 && c.hasSuffix("."), "lo largo se corta en un punto")
    igual(VozLogica.respuesta(#"{"t":"respuesta","agente":"luna","texto":"Hola"}"#), "Hola", "la respuesta final")
    verdad(VozLogica.respuesta(#"{"t":"parcial","texto":"la respuesta va"}"#) == nil, "un trozo a medias no se lee")
    verdad(VozLogica.respuesta(#"{"t":"respuesta","texto":""}"#) == nil && VozLogica.respuesta("basura \"respuesta\"") == nil, "nada o basura, nada")
}

func pintar() {
    let silencio = [Float](repeating: 0, count: 256)
    let voz = (0..<256).map { Float(sin(Double($0) / 4)) * 0.2 }
    igual(silencio.withUnsafeBufferPointer { VozLogica.nivel($0) }, 0, "silencio")
    let n = voz.withUnsafeBufferPointer { VozLogica.nivel($0) }
    verdad(n > 0.6 && n <= 1, "voz: \(n)")
    let js = VozLogica.js("dictado", ["firme": "dijo \"hola\"); alert(1)//", "volatil": ""])
    verdad(js.hasPrefix("typeof WSMVoz!=='undefined'&&WSMVoz.dictado({") && js.contains(#"\"hola\""#), "el texto viaja como JSON, no como código: \(js)")
    verdad(VozLogica.tope == 120 && VozLogica.mantener > 0.2 && VozLogica.mantener < 0.6, "el tope del micrófono y lo que es mantener")
}

/// M-4 · soltar ⌥ ⌘ SIEMPRE cierra el micrófono, llegue cuando llegue; y el aviso de la Mac no cancela el dictado.
func m4() {
    // «parar» según en qué va el arranque
    igual(VozLogica.alParar(fase: "oyendo", arrancando: false), .terminar, "oyendo: termina")
    igual(VozLogica.alParar(fase: "preparando", arrancando: true), .recordar, "preparando: se recuerda y termina al empezar")
    igual(VozLogica.alParar(fase: "reposo", arrancando: true), .recordar, "soltaste antes de que empezara siquiera a preparar: TAMBIÉN se recuerda (antes se perdía y el micrófono quedaba abierto)")
    igual(VozLogica.alParar(fase: "reposo", arrancando: false), .nada, "en reposo de verdad: nada que parar")
    igual(VozLogica.alParar(fase: "aviso", arrancando: false), .nada, "con la frase de la primera vez a la vista: nada está oyendo")
    igual(VozLogica.alParar(fase: "apagado", arrancando: false), .nada, "apagado")
    igual(VozLogica.alParar(fase: "escribiendo", arrancando: false), .nada, "ya está terminando")
    // todas las combinaciones del atajo: mantener y soltar en cualquier momento acaba con «parar» recordado o hecho
    for cuando in ["reposo", "preparando", "oyendo"] {
        var p = VozLogica.PulsacionTeclas()
        _ = p.modificadores(VozLogica.Modificadores(opcion: true, comando: true), enVuelo: false)
        igual(p.vence(), [.empezar], "mantener: empieza")
        igual(p.modificadores(VozLogica.Modificadores(), enVuelo: false), [.parar], "soltar manda «parar»")
        verdad(VozLogica.alParar(fase: cuando, arrancando: cuando != "oyendo") != .nada, "y «parar» no se pierde si el arranque va en «\(cuando)»")
    }
    // el aviso de permiso de la Mac le quita el foco a la barra: ese «cancelar» no es tuyo
    verdad(!VozLogica.atiendeCancelar("voz_cancelar", pidiendoPermiso: true), "mientras la Mac pregunta, el cierre de la barra no cancela")
    verdad(VozLogica.atiendeCancelar("voz_cancelar", pidiendoPermiso: false), "fuera de eso, cerrar la barra sí apaga el micrófono")
    verdad(VozLogica.atiendeCancelar("voz_no", pidiendoPermiso: true), "«Ahora no» es tuyo: siempre cuenta")
}

/// V5 · hablar y mandar: mantener escucha y, al soltar, se manda (tras la ventana para arrepentirse).
func v5() {
    typealias V = VozLogica
    typealias A = VozLogica.Accion
    // el ajuste: «mandar» de fábrica; «caja» vuelve a lo de antes; lo que no se entiende es de fábrica
    igual(V.AlSoltar.de(nil), .mandar, "sin ajuste: mandar")
    igual(V.AlSoltar.de("caja"), .caja, "caja")
    igual(V.AlSoltar.de(" Mandar "), .mandar, "con espacios y mayúscula")
    igual(V.AlSoltar.de("otra cosa"), .mandar, "lo que no se entiende: de fábrica")
    igual(V.AlSoltar.de(3), .mandar, "ni un número")

    // el diseño al hablar con la barra cerrada: S4 de fábrica; V0 para compararlo
    igual(V.Diseno.de(nil), .s4, "sin ajuste: S4")
    igual(V.Diseno.de("v0"), .v0, "V0")
    igual(V.Diseno.de(" V0 "), .v0, "con espacios y mayúscula")
    igual(V.Diseno.de("s9"), .s4, "lo que no se entiende: S4")

    // quién manda solo: solo mantener (⌥ ⌘ o el nido) con «mandar»; el micrófono de la caja, nunca
    verdad(V.manda(.atajo, .mandar) && V.manda(.nido, .mandar), "mantener con «mandar»: se manda al soltar")
    verdad(!V.manda(.boton, .mandar), "el micrófono de la caja nunca manda")
    verdad(!V.manda(.atajo, .caja) && !V.manda(.nido, .caja), "con «caja», lo de antes")

    // dónde se ve lo que dices
    igual(V.donde(.atajo, ajuste: .mandar, barraAbierta: false, grandeVisible: false), .globo, "barra cerrada: el globito (no se abre)")
    igual(V.donde(.nido, ajuste: .mandar, barraAbierta: false, grandeVisible: false), .globo, "el nido, igual")
    igual(V.donde(.atajo, ajuste: .mandar, barraAbierta: true, grandeVisible: false), .barra, "barra abierta: en su caja, a la vista")
    igual(V.donde(.atajo, ajuste: .mandar, barraAbierta: false, grandeVisible: true), .ventana, "el chat grande a la vista: en su caja")
    igual(V.donde(.nido, ajuste: .mandar, barraAbierta: false, grandeVisible: true), .ventana, "también desde el nido")
    igual(V.donde(.atajo, ajuste: .caja, barraAbierta: false, grandeVisible: false), .barra, "con «caja»: se abre la barra, como antes")

    // las palabras y qué pasa al soltar
    igual(V.palabras("  Ábreme el Excel, porfa. "), 4, "palabras")
    igual(V.palabras("¿ ... ! —"), 0, "los signos sueltos no cuentan")
    igual(V.palabras("3 cosas"), 2, "los números sí")
    igual(V.alTerminar("Ábreme el Excel", origen: .atajo, ajuste: .mandar), .mandar, "dos o más palabras: a mandar")
    igual(V.alTerminar("hola mundo", origen: .nido, ajuste: .mandar), .mandar, "justo dos")
    igual(V.alTerminar("Ábreme el Excel", origen: .boton, ajuste: .mandar), .caja, "el micrófono de la caja: a la caja")
    igual(V.alTerminar("Ábreme el Excel", origen: .atajo, ajuste: .caja), .caja, "con «caja»: a la caja")
    if case .corto(let n) = V.alTerminar("  ", origen: .atajo, ajuste: .mandar) {
        verdad(n.contains("no mandé nada") && !n.contains("\n"), "vacío: no sale y se dice en una línea: \(n)")
    } else { verdad(false, "vacío: corto") }
    if case .corto(let n) = V.alTerminar("Hola.", origen: .atajo, ajuste: .mandar) {
        verdad(n.contains("«Hola.»") && n.contains("no lo mandé") && !n.contains("\n"), "una palabra: no sale y dice qué oyó: \(n)")
    } else { verdad(false, "una palabra: corto") }
    if case .corto(let n) = V.alTerminar(String(repeating: "x", count: 90), origen: .atajo, ajuste: .mandar) {
        verdad(n.count < 90, "lo que oyó, cortito: \(n)")
    } else { verdad(false, "una palabra larga: corto") }
    verdad(V.arrepentirse == 1.5 && V.minimoPalabras == 2, "1.5 s para arrepentirse; 2 palabras")
    // Fable · hallazgo 8: la primera vez que mantener ⌥ ⌘ va a mandar, se dice UNA vez (con su enlace)
    verdad(V.avisarAlSoltar(.atajo, .mandar, visto: false), "la primera vez que se va a mandar: se dice")
    verdad(V.avisarAlSoltar(.nido, .mandar, visto: false), "desde el nido, igual")
    verdad(!V.avisarAlSoltar(.atajo, .mandar, visto: true), "ya lo viste: nunca más")
    verdad(!V.avisarAlSoltar(.boton, .mandar, visto: false), "el micrófono de la caja no manda: nada que avisar")
    verdad(!V.avisarAlSoltar(.atajo, .caja, visto: false), "con «caja», tampoco")
    verdad(!V.avisarAlSoltar(.atajo, .mandar, visto: false, sinTexto: true), "en el globo sin texto (V0) no cabe: la siguiente")
    igual(V.avisoSoltar, "Ahora, al soltar, se manda. Para dictar sin mandar, usa el micrófono de la caja.", "la frase")
    igual(V.avisoSoltarEnlace, "Cambiar el ajuste", "el enlace")
    // Fable · hallazgo 5: al tope (120 s con la tecla atorada) NUNCA se manda; lo oído queda en la caja y se dice
    igual(V.alTerminar("Ábreme el Excel de ventas", origen: .atajo, ajuste: .mandar, tope: true), .caja, "al tope, ⌥ ⌘: a la caja")
    igual(V.alTerminar("Ábreme el Excel de ventas", origen: .nido, ajuste: .mandar, tope: true), .caja, "al tope, el nido: a la caja")
    igual(V.alTerminar("Ábreme el Excel", origen: .atajo, ajuste: .mandar, tope: false), .mandar, "sin tope, lo de siempre")
    verdad(V.notaTope.contains("No lo mandé") && V.notaTope.contains("caja") && V.notaTope.contains("2 minutos")
           && !V.notaTope.contains("\n"), "la línea lo dice: \(V.notaTope)")

    // el vigía: soltar sin aviso cuenta como soltar; la caja escondida apaga sin mandar; el globito no necesita caja
    igual(V.vigia(origen: .atajo, donde: .globo, cajaALaVista: false, sigueApretado: true), .bien, "globito: sin caja, con ⌥ abajo")
    igual(V.vigia(origen: .atajo, donde: .globo, cajaALaVista: false, sigueApretado: false), .soltado, "soltaste ⌥ y macOS no avisó")
    igual(V.vigia(origen: .nido, donde: .globo, cajaALaVista: false, sigueApretado: false), .soltado, "soltaste el botón")
    igual(V.vigia(origen: .atajo, donde: .barra, cajaALaVista: false, sigueApretado: true), .sinCaja, "cerraste la barra: se apaga")
    igual(V.vigia(origen: .boton, donde: .barra, cajaALaVista: true, sigueApretado: false), .bien, "el botón de la caja no se mantiene")
    igual(V.vigia(origen: .boton, donde: .barra, cajaALaVista: false, sigueApretado: false), .sinCaja, "…pero sí necesita su caja")

    // ⌥ ⌘ con «mandar» y la barra cerrada: escucha sin abrirla (el globito); soltar termina y se manda
    var p = V.PulsacionTeclas()
    igual(p.modificadores(V.Modificadores(opcion: true, comando: true), enVuelo: false), [A.armarReloj], "apretar las dos: solo espera")
    igual(p.vence(), [A.empezar], "mantener: escucha (dónde se ve lo decide V.donde: el globito)")
    igual(p.modificadores(V.Modificadores(), enVuelo: false), [A.parar], "soltar: termina (y se manda)")

    // el nido: un clic es un clic, un arrastre es un arrastre, mantener es hablar
    var n = V.PulsacionNido()
    igual(n.baja(enVuelo: false), [A.armarReloj], "apretar el nido: a ver qué es")
    igual(n.sube(), [A.quitarReloj], "soltar pronto: un clic (lo llama, como siempre)")
    igual(n.vence(), [], "el reloj de un clic ya suelto no escucha")
    n = V.PulsacionNido()
    _ = n.baja(enVuelo: false)
    let a1 = n.arrastra(oido: false)
    igual(a1.acciones, [A.quitarReloj], "moverlo antes de tiempo: un arrastre")
    verdad(a1.arrastre, "…y se mueve")
    igual(n.vence(), [], "y ya no escucha")
    igual(n.sube(), [A.quitarReloj], "soltar el arrastre no es hablar")
    n = V.PulsacionNido()
    _ = n.baja(enVuelo: false)
    igual(n.vence(), [A.empezar], "mantener: escucha")
    igual(n.vence(), [], "una sola vez")
    let a2 = n.arrastra(oido: true)
    verdad(a2.acciones.isEmpty && !a2.arrastre, "ya dijiste algo: no se mueve, sigue oyendo")
    igual(n.sube(), [A.parar], "soltar: termina (y se manda)")
    n = V.PulsacionNido()
    _ = n.baja(enVuelo: false)
    _ = n.vence()
    let a3 = n.arrastra(oido: false)
    igual(a3.acciones, [A.cancelar], "lo agarraste antes de decir nada: se apaga sin mandar")
    verdad(a3.arrastre, "…y se mueve")
    igual(n.sube(), [A.quitarReloj], "y al soltarlo no se manda nada")
    // Fable · hallazgo 11: lo moviste en el primer segundo aunque ya te oyera: era agarrarlo (gana el arrastre)
    n = V.PulsacionNido()
    _ = n.baja(enVuelo: false)
    _ = n.vence()
    let a4 = n.arrastra(oido: true, desde: 0.6)
    igual(a4.acciones, [A.cancelar], "a los 0.6 s con voz en el cuarto: se apaga sin mandar")
    verdad(a4.arrastre, "…y se mueve")
    igual(n.sube(), [A.quitarReloj], "y al soltarlo no se manda nada")
    n = V.PulsacionNido()
    _ = n.baja(enVuelo: false)
    _ = n.vence()
    let a5 = n.arrastra(oido: true, desde: 1.4)
    verdad(a5.acciones.isEmpty && !a5.arrastre, "pasado el segundo, si ya te oyó, sigue oyendo y no se mueve")
    verdad(V.agarrar == 1.0, "el primer segundo")
    n = V.PulsacionNido()
    igual(n.baja(enVuelo: true), [], "con algo en vuelo, el nido no escucha (el clic es lo de siempre)")
    igual(n.vence(), [], "ni aunque lo mantengas")
    var nueva = V.PulsacionNido()
    igual(nueva.sube(), [], "soltar sin haber apretado: nada")
}

@main
enum Pruebas {
    static func main() {
        camino(); permisos(); caja(); atajo(); teclas(); leer(); pintar(); m4(); v5()
        if fallos.isEmpty { print("ok \(hechas)"); exit(0) }
        fallos.forEach { print("✗ " + $0) }
        exit(1)
    }
}
