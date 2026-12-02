// WORKSPACE · la voz del monito, lo que se puede probar suelto (sin micrófono, sin AppKit): escritorio/mac/Pruebas/PruebasVoz.swift.
//
// V1-a · dictado: hablas, se vuelve texto en la caja y TÚ lo mandas. El micrófono de la caja sigue así: nunca manda.
// V2 · quién transcribe: lo nativo de la Mac, en tu Mac (NOTA_VOZ.md trae los números). Nada se instala ni se baja con
//      Workspace; ningún audio sale. Si esta Mac no puede transcribir sin mandar audio fuera, se dice y no se dicta.
// V3-b · «Léeme las respuestas», con la voz de la Mac, apagado de fábrica.
// V4-b · el micrófono de la caja, y MANTENER una tecla para hablar.
// V5 · «hablar y mandar»: mantener ⌥ ⌘ (o el clic en el nido) escucha y, AL SOLTAR, se lo manda a tu agente por
//      el mismo camino que Enter, tras 1.5 s para arrepentirse («Mandando… · Esc cancela»). Menos de 2 palabras no se
//      manda. El ajuste `al_soltar` («mandar», de fábrica, o «caja») vuelve a lo de antes.
// 29-nov · hablar pasó de mantener ⌥ Espacio a mantener ⌥ ⌘ (las dos solas; ningún atajo de macOS las usa así). ⌥
//      Espacio queda solo para la barra, para escribir: un toque la abre o la cierra y mantenerlo es lo mismo.
import Foundation

enum VozLogica {
    /// Nunca se deja el micrófono abierto más de esto (lo mismo que voice.py).
    static let tope: TimeInterval = 120
    /// Cuánto hay que mantener ⌥ ⌘ (o el clic en el nido) para que sea «hablar».
    static let mantener: TimeInterval = 0.35
    /// Mantener el clic en el nido: si lo mueves más que el umbral antes de esto (desde que apretaste), es que lo
    /// agarraste para moverlo, aunque ya te haya oído algo (Fable · hallazgo 11: dudar medio segundo con voz en el cuarto
    /// no acaba mandando). Después, si ya te oyó, sigue oyendo y no se mueve.
    static let agarrar: TimeInterval = 1.0
    /// Con la barra cerrada, el micrófono se apaga (por si la burbuja no alcanzó a avisar).
    static let graciaSinBarra: TimeInterval = 1.0

    // MARK: quién transcribe
    /// El camino de esta Mac. `analizador`: macOS 26 o más nuevo (solo pide Micrófono). `clasico`: macOS 14 y 15, solo
    /// si la Mac trae el español para transcribir aquí mismo (pide Micrófono y Reconocimiento de voz). `ninguno`: no
    /// se dicta; jamás se cae a un servicio en línea.
    enum Camino: Equatable {
        case analizador
        case clasico
        case ninguno(String)

        var nombre: String {
            switch self {
            case .analizador: return "analizador"
            case .clasico: return "clasico"
            case .ninguno: return "ninguno"
            }
        }
    }

    /// Lo que la Mac dice de sí misma (lo llena Voz.swift; aquí solo se decide).
    struct Mac: Equatable {
        /// La versión mayor de macOS (14, 15, 26…).
        var mayor = 14
        /// macOS 26+: los idiomas con que su analizador transcribe.
        var analizador: [String] = []
        /// macOS 14/15: los idiomas que el reconocedor de siempre transcribe EN la Mac (supportsOnDeviceRecognition).
        var enLaMac: [String] = []
    }

    /// Sin español en la Mac: se dice y no se dicta. Solo se promete macOS 26 a quien no lo tiene.
    static func sinEspanol(mayor: Int) -> String {
        "Esta Mac no puede dictar en español sin mandar tu voz fuera, y eso no lo hago."
            + (mayor < 26 ? " Con macOS 26 o más nuevo sí puede, sin instalar nada." : "")
    }

    /// El idioma de dictado: el de tu Mac si es español; si no, el español de México.
    static func idioma(preferidos: [String]) -> String {
        for p in preferidos {
            let n = p.replacingOccurrences(of: "_", with: "-")
            let partes = n.split(separator: "-")
            if partes.count >= 2, partes[0].lowercased() == "es", partes[1].count == 2, partes[1].allSatisfy({ $0.isLetter }) {
                return "es-" + partes[1].uppercased()
            }
        }
        return "es-MX"
    }

    /// De los idiomas que hay, el pedido; si no, otro español (primero México y España).
    static func elegir(_ pedido: String, de hay: [String]) -> String? {
        let h = hay.map { $0.replacingOccurrences(of: "_", with: "-") }
        if h.contains(pedido) { return pedido }
        for otro in ["es-MX", "es-ES", "es-US"] where h.contains(otro) { return otro }
        return h.first { $0.lowercased().hasPrefix("es-") }
    }

    static func camino(_ m: Mac, idioma: String) -> (camino: Camino, idioma: String) {
        if m.mayor >= 26, let i = elegir(idioma, de: m.analizador) { return (.analizador, i) }
        if let i = elegir(idioma, de: m.enLaMac) { return (.clasico, i) }
        return (.ninguno(sinEspanol(mayor: m.mayor)), idioma)
    }

    // MARK: los permisos, con su frase honesta
    enum Dado: Equatable { case sinDecidir, si, no }

    enum Paso: Equatable {
        /// La frase, ANTES del aviso de macOS (solo la primera vez que tocas el micrófono).
        case avisar(String)
        /// Dijiste que no en macOS: cómo se prende (con un botón a Ajustes; nunca se abre solo).
        case apagado(String)
        case seguir
    }

    static let fraseMicrofono = "Para dictar uso el micrófono de tu Mac. Tu voz se vuelve texto aquí mismo y no sale de tu Mac. Ahora la Mac te va a pedir permiso."
    static let fraseClasico = "Para dictar uso el micrófono de tu Mac. Tu voz se vuelve texto aquí mismo y no sale de tu Mac. Ahora la Mac te va a pedir dos permisos: Micrófono y Reconocimiento de voz."
    static let microfonoApagado = "El micrófono está apagado para Workspace Compañero. Se prende en Ajustes › Privacidad y seguridad › Micrófono."
    static let reconocimientoApagado = "El Reconocimiento de voz está apagado para Workspace Compañero. Se prende en Ajustes › Privacidad y seguridad › Reconocimiento de voz."

    /// Qué toca al tocar el micrófono. `reconocimiento` solo cuenta en el camino clásico.
    static func paso(_ c: Camino, microfono: Dado, reconocimiento: Dado) -> Paso {
        if microfono == .no { return .apagado(microfonoApagado) }
        if c == .clasico, reconocimiento == .no { return .apagado(reconocimientoApagado) }
        if microfono == .sinDecidir { return .avisar(c == .clasico ? fraseClasico : fraseMicrofono) }
        if c == .clasico, reconocimiento == .sinDecidir { return .avisar(fraseClasico) }
        return .seguir
    }

    // MARK: el texto en la caja
    /// Lo que ya habías escrito + lo dictado: con un espacio si hace falta, sin tocar lo tuyo.
    static func unir(_ base: String, _ dictado: String) -> String {
        let d = dictado.trimmingCharacters(in: .whitespacesAndNewlines)
        if d.isEmpty { return base }
        if base.isEmpty { return d }
        if let u = base.last, u == " " || u == "\n" { return base + d }
        return base + " " + d
    }

    // MARK: ⌥ Espacio (la barra, para escribir) y ⌥ ⌘ (mantener: hablar)
    enum Accion: Equatable {
        /// Lo de siempre (abre o cierra la barra; si algo está en vuelo, lo para todo).
        case alternar
        case armarReloj
        case empezar
        case parar
        /// Era un arrastre o un clic (el nido), o un atajo de otra app (⌥ ⌘ con otra cosa): el reloj de «mantener» ya
        /// no cuenta.
        case quitarReloj
        /// El nido: lo agarraste para moverlo antes de decir nada. ⌥ ⌘: otra tecla, otro modificador o un clic a media
        /// voz. El micrófono se apaga, no se manda nada y lo que ya oyó queda en la caja.
        case cancelar
    }

    /// ⌥ Espacio: un toque abre o cierra la barra al APRETAR. Mantenerlo ya no habla (hablar es ⌥ ⌘): se porta como un
    /// toque. Con algo en vuelo, ese toque es el pánico (Monito.alternarBarra).
    struct Pulsacion: Equatable {
        var abajo = false

        /// `desdeLaAnterior`: segundos desde el aviso anterior de «apretada» (la tecla mantenida puede repetirlo: no la
        /// vuelve a alternar). Si macOS nunca avisó que la soltaste, la siguiente pulsación de verdad (más de un segundo
        /// después) cuenta: el atajo nunca se queda atorado.
        mutating func baja(desdeLaAnterior: TimeInterval = .infinity) -> [Accion] {
            if abajo && desdeLaAnterior < 1 { return [] }
            abajo = true
            return [.alternar]
        }

        mutating func sube() -> [Accion] {
            abajo = false
            return []
        }
    }

    /// Las teclas modificadoras de un aviso de macOS (las banderas de NSEvent.ModifierFlags, sin AppKit): ⌥, ⌘ y si hay
    /// otra (⇧, ⌃ o fn). Bloq Mayús (un candado, no una tecla apretada) y de qué lado es cada una no cuentan.
    struct Modificadores: Equatable {
        var opcion = false
        var comando = false
        var otro = false

        init(opcion: Bool = false, comando: Bool = false, otro: Bool = false) {
            self.opcion = opcion
            self.comando = comando
            self.otro = otro
        }

        init(raw: UInt) {
            opcion = raw & 0x80000 != 0                         // .option
            comando = raw & 0x100000 != 0                       // .command
            otro = raw & (0x20000 | 0x40000 | 0x800000) != 0    // .shift · .control · .function
        }

        /// ⌥ y ⌘, y nada más.
        var solas: Bool { opcion && comando && !otro }
    }

    /// Mantener ⌥ ⌘ (las dos solas) es hablar: a los `mantener` empieza a oír y, al soltar cualquiera de las dos,
    /// termina (y, con «mandar», se manda). No estorba a los atajos que usan ⌥ ⌘ (⌥⌘Esc, ⌥⌘D, arrastrar con ⌥ ⌘ en
    /// Finder…): con otra tecla, otro modificador (⇧, ⌃, fn) o un clic antes de tiempo no pasa nada; ya oyendo, se cancela
    /// sin mandar. Después de eso nada cuenta hasta que sueltes ⌥ y ⌘. Con algo en vuelo, no escuchan.
    /// Cuánto se oye a lo más y qué pasa si no dijiste nada son las reglas de siempre (el tope y `alTerminar`).
    struct PulsacionTeclas: Equatable {
        var ahora = Modificadores()
        /// Corre el reloj de «mantener».
        var esperando = false
        var dictando = false
        /// Desde que apretaste ⌥ o ⌘ pasó otra cosa (otra tecla, un clic, otro modificador, algo en vuelo): no es hablar.
        var sucio = false

        /// Cambiaron los modificadores (un aviso de macOS: flagsChanged).
        mutating func modificadores(_ m: Modificadores, enVuelo: Bool) -> [Accion] {
            ahora = m
            var r: [Accion] = []
            if dictando {
                if m.solas { return [] }
                dictando = false
                if m.otro { sucio = true; r = [.cancelar] } else { r = [.parar] }
            } else if esperando {
                if m.solas { return [] }
                esperando = false
                if m.otro { sucio = true }
                r = [.quitarReloj]
            } else if m.otro && (m.opcion || m.comando) {
                sucio = true
            } else if m.solas && !sucio {
                if enVuelo { sucio = true } else { esperando = true; r = [.armarReloj] }
            }
            if !m.opcion && !m.comando { sucio = false }
            return r
        }

        /// Otra tecla o un botón del mouse (cualquiera; nunca se mira cuál).
        mutating func otra() -> [Accion] {
            if dictando { dictando = false; sucio = true; return [.cancelar] }
            if esperando { esperando = false; sucio = true; return [.quitarReloj] }
            if ahora.opcion || ahora.comando { sucio = true }
            return []
        }

        /// Pasó `mantener` con las dos solas.
        mutating func vence() -> [Accion] {
            guard esperando, ahora.solas, !sucio else { return [] }
            esperando = false
            dictando = true
            return [.empezar]
        }
    }

    /// Sin Accesibilidad, macOS no le deja a la app ver las otras teclas ni los clics en otras apps: ⌥ ⌘ estorbaría a sus
    /// atajos, así que no funciona. Se dice UNA vez, en la burbuja (nunca con un aviso de macOS). Lo demás sigue: ⌥
    /// Espacio, el clic sobre el Compañero y el micrófono de la caja.
    static let sinAccesibilidad = "Para hablar con ⌥ ⌘ me falta el permiso de Accesibilidad (Ajustes › Privacidad y seguridad › "
        + "Accesibilidad); mientras, mantén el clic sobre tu Compañero o usa el micrófono de la caja."
    /// Dónde se recuerda que ya lo viste (UserDefaults de la app).
    static let claveAvisoTeclas = "aviso_teclas_sin_accesibilidad_visto"

    /// `posibles`: esta copia escucha ⌥ ⌘ (no es una de prueba). `listas`: ya funcionan (con el permiso).
    static func avisarSinAccesibilidad(posibles: Bool, listas: Bool, visto: Bool) -> Bool { posibles && !listas && !visto }

    /// V5 · mantener el clic en el nido: hablar con el mouse. Un clic sigue llamando al monito y un arrastre lo sigue
    /// moviendo (eso lo hace Monito.raton); esto solo decide cuándo es «hablar».
    struct PulsacionNido: Equatable {
        var abajo = false
        var dictando = false
        var arrastre = false
        /// Con algo en vuelo al apretar: esta vez no hay voz.
        var sinVoz = false

        /// Apretaste el nido. Con algo en vuelo, nada de voz (el clic es lo de siempre).
        mutating func baja(enVuelo: Bool) -> [Accion] {
            abajo = true
            dictando = false
            arrastre = false
            sinVoz = enVuelo
            return enVuelo ? [] : [.armarReloj]
        }

        /// Pasó `mantener` sin moverlo ni soltarlo: a hablar.
        mutating func vence() -> [Accion] {
            guard abajo, !dictando, !arrastre, !sinVoz else { return [] }
            dictando = true
            return [.empezar]
        }

        /// Lo moviste más que el umbral de arrastre. → (acciones, ¿es arrastre?). Si ya está oyendo y todavía no oyó
        /// nada, era agarrarlo: se apaga el micrófono y se mueve. Si ya dijiste algo, no se mueve: sigue oyendo; salvo
        /// que lo movieras en el primer segundo (`desde`: desde que apretaste): eso es agarrarlo, y gana el arrastre (lo
        /// oído no se manda: queda en la caja).
        mutating func arrastra(oido: Bool, desde: TimeInterval = .infinity) -> (acciones: [Accion], arrastre: Bool) {
            guard abajo else { return ([], true) }
            if arrastre { return ([], true) }
            if dictando {
                if oido && desde >= VozLogica.agarrar { return ([], false) }
                dictando = false
                arrastre = true
                return ([.cancelar], true)
            }
            arrastre = true
            return ([.quitarReloj], true)
        }

        /// Soltaste el botón (o se perdió el aviso y ya no está apretado).
        mutating func sube() -> [Accion] {
            guard abajo else { return [] }
            abajo = false
            if dictando { dictando = false; return [.parar] }
            return [.quitarReloj]
        }
    }

    // MARK: M-4 · que el micrófono nunca quede abierto, y que el aviso de la Mac no cancele
    enum AlParar: Equatable { case terminar, recordar, nada }

    /// Llegó «parar» (soltaste ⌥ ⌘, o un toque): si ya oye, termina; si TODAVÍA está arrancando (aún en reposo
    /// leyendo qué puede la Mac, o preparando), se recuerda y termina en cuanto empiece. Antes solo se recordaba en
    /// «preparando»: soltar muy rápido dejaba el micrófono abierto hasta su tope.
    static func alParar(fase: String, arrancando: Bool) -> AlParar {
        if fase == "oyendo" { return .terminar }
        if fase == "preparando" || (fase == "reposo" && arrancando) { return .recordar }
        return .nada
    }

    /// El aviso de permiso de la Mac le quita el foco a la barra, la barra se cierra y la burbuja manda «voz_cancelar»:
    /// ese cierre no es del socio. Mientras la Mac pregunta, no cancela (al dar permiso, empieza a oír). «Ahora no»
    /// (voz_no) sí es suyo.
    static func atiendeCancelar(_ op: String, pidiendoPermiso: Bool) -> Bool {
        !(op == "voz_cancelar" && pidiendoPermiso)
    }

    // MARK: V5 · hablar y mandar
    /// El ajuste `al_soltar`: «mandar» (de fábrica en esta versión) o «caja» (lo de antes: lo dicho cae en la caja y tú
    /// lo mandas). Cualquier otra cosa cuenta como de fábrica.
    enum AlSoltar: String, Equatable {
        case mandar, caja

        static func de(_ v: Any?) -> AlSoltar {
            (v as? String).flatMap { AlSoltar(rawValue: $0.trimmingCharacters(in: .whitespaces).lowercased()) } ?? .mandar
        }
    }

    /// Lo que ves al hablar con la barra cerrada (ajuste `voz_diseno`, para compararlos): S4, decidido el 28-nov (el globo
    /// del nido, con lo que dices), de fábrica; o V0, sin texto (solo el nido escucha y una píldora chica con el nivel).
    enum Diseno: String, Equatable {
        case s4, v0

        static func de(_ v: Any?) -> Diseno {
            (v as? String).flatMap { Diseno(rawValue: $0.trimmingCharacters(in: .whitespaces).lowercased()) } ?? .s4
        }
    }

    /// De dónde vino el dictado: el micrófono de la caja (nunca manda), mantener ⌥ ⌘ o mantener el clic en el nido.
    enum Origen: String, Equatable { case boton, atajo, nido }

    /// Dónde se ve lo que vas diciendo: la caja de la burbuja, la del chat grande o, con la barra cerrada y «mandar», un
    /// globito sobre el nido (la barra no se abre).
    enum Donde: String, Equatable { case barra, ventana, globo }

    /// Lo que tienes para arrepentirte al soltar: «Mandando… · Esc cancela».
    static let arrepentirse: TimeInterval = 1.5
    /// Lo menos que se manda solo (con menos, no sale nada y se dice).
    static let minimoPalabras = 2
    /// Soltaste la tecla o el botón y macOS no avisó: tras esto sin ⌥ ⌘ (o sin el botón), cuenta como soltar.
    static let graciaSoltar: TimeInterval = 0.3

    /// ¿Esta vuelta se manda sola al soltar? Solo si la pediste manteniendo (⌥ ⌘ o el nido) y el ajuste es «mandar».
    static func manda(_ origen: Origen, _ ajuste: AlSoltar) -> Bool { origen != .boton && ajuste == .mandar }

    /// Dónde se dicta. El botón de la caja dicta en la caja donde lo tocaste (lo decide Voz). Mantener: con el chat
    /// grande a la vista, en su caja; con la barra abierta, en la barra; con la barra cerrada, en el globito si manda
    /// sola y, si no («caja»), se abre la barra como antes.
    static func donde(_ origen: Origen, ajuste: AlSoltar, barraAbierta: Bool, grandeVisible: Bool) -> Donde {
        if grandeVisible { return .ventana }
        if barraAbierta || !manda(origen, ajuste) { return .barra }
        return .globo
    }

    /// Las palabras de lo que oyó (lo que lleva letras o números; los signos sueltos no cuentan).
    static func palabras(_ t: String) -> Int {
        t.split(whereSeparator: { $0.isWhitespace }).filter { $0.contains(where: { $0.isLetter || $0.isNumber }) }.count
    }

    /// Qué pasa al terminar de oír.
    enum Fin: Equatable {
        /// Lo de antes: queda en la caja y tú lo mandas.
        case caja
        /// Menos de 2 palabras: no sale nada; la nota lo dice en una línea.
        case corto(String)
        /// A la ventana para arrepentirse y luego se manda.
        case mandar
    }

    /// `tope`: se acabó porque llegó al tope (120 s) con la tecla o el botón todavía abajo (una tecla atorada, algo
    /// recargado en el teclado): eso NUNCA se manda; queda en la caja y `notaTope` lo dice (Fable · hallazgo 5).
    static func alTerminar(_ oido: String, origen: Origen, ajuste: AlSoltar, tope: Bool = false) -> Fin {
        guard !tope, manda(origen, ajuste) else { return .caja }
        let n = palabras(oido)
        if n >= minimoPalabras { return .mandar }
        if n == 0 { return .corto("No te oí nada, así que no mandé nada.") }
        let t = oido.trimmingCharacters(in: .whitespacesAndNewlines)
        return .corto("Solo oí «\(t.count > 40 ? String(t.prefix(40)) + "…" : t)», así que no lo mandé.")
    }

    /// La línea de cuando llegó al tope: no se mandó y lo oído está en la caja.
    static let notaTope = "Llegué a los \(Int(tope / 60)) minutos y dejé de oír. No lo mandé: lo que oí está en la caja."

    // MARK: Fable · hallazgo 8 · el cambio de «mantener para hablar»
    /// Desde esta versión, mantener para hablar (⌥ ⌘; antes, ⌥ Espacio) MANDA al soltar (antes dictaba a la caja). La
    /// primera vez que alguien lo mantiene con «mandar», el globo (o la caja) lo dice UNA sola vez, con un enlace para
    /// cambiar el ajuste.
    static let avisoSoltar = "Ahora, al soltar, se manda. Para dictar sin mandar, usa el micrófono de la caja."
    static let avisoSoltarEnlace = "Cambiar el ajuste"
    /// Dónde se recuerda que ya lo viste (UserDefaults de la app).
    static let claveAvisoSoltar = "aviso_al_soltar_visto"

    /// ¿Esta vuelta lo dice? Solo si se va a mandar al soltar y todavía no lo viste. Con el globo V0 (sin texto) no
    /// cabe: se dice la siguiente vez que se vea.
    static func avisarAlSoltar(_ origen: Origen, _ ajuste: AlSoltar, visto: Bool, sinTexto: Bool = false) -> Bool {
        !visto && !sinTexto && manda(origen, ajuste)
    }

    /// El vigía del micrófono (cuatro veces por segundo) mientras oye.
    enum Vigia: Equatable {
        case bien
        /// Ya no tienes ⌥ ⌘ (o el botón del mouse) apretados: macOS no avisó que soltaste. Cuenta como soltar.
        case soltado
        /// La caja donde se dicta ya no está a la vista: se apaga sin mandar nada.
        case sinCaja
    }

    /// `sigueApretado`: ⌥ ⌘ (atajo) o el botón izquierdo (nido) siguen abajo; con el botón de la caja no cuenta.
    static func vigia(origen: Origen, donde: Donde, cajaALaVista: Bool, sigueApretado: Bool) -> Vigia {
        if origen != .boton, !sigueApretado { return .soltado }
        if donde != .globo, !cajaALaVista { return .sinCaja }
        return .bien
    }

    // MARK: «Léeme las respuestas»
    /// Lo que se lee de una respuesta: sin el bloque del final (🧠, el menú de archivo), sin código, sin ligas ni
    /// signos de formato; y no más de `tope` letras (lo demás lo lees tú).
    static func paraLeer(_ texto: String, tope: Int = 1200) -> String {
        var lineas: [String] = []
        var enCodigo = false
        for cruda in texto.components(separatedBy: "\n") {
            let l = cruda.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("```") { enCodigo.toggle(); continue }
            if enCodigo { continue }
            if l.hasPrefix("🧠") || l.hasPrefix("📄") { continue }
            if l.range(of: #"^\d — .*\d — "#, options: .regularExpression) != nil { continue }      // el menú de archivo
            if l.hasPrefix("|") || l.range(of: #"^[-=*_]{3,}$"#, options: .regularExpression) != nil { continue }
            lineas.append(l)
        }
        var t = lineas.joined(separator: "\n")
        for (patron, por) in [(#"!?\[([^\]]*)\]\([^)]*\)"#, "$1"), (#"https?://\S+"#, ""), (#"`([^`]*)`"#, "$1"),
                              (#"(\*\*|__|\*|~~)"#, ""), (#"(?m)^#{1,6}\s*"#, ""), (#"(?m)^[-•]\s+"#, ""),
                              (#"(?m)^>\s*"#, ""), (#"\n{2,}"#, "\n"), (#"[ \t]{2,}"#, " ")] {
            t = t.replacingOccurrences(of: patron, with: por, options: .regularExpression)
        }
        t = t.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.count <= tope { return t }
        let corte = String(t.prefix(tope))
        if let fin = corte.lastIndex(where: { ".!?\n".contains($0) }), corte.distance(from: corte.startIndex, to: fin) > tope / 2 {
            return String(corte[...fin]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return corte
    }

    /// La respuesta final de un turno (una línea del puente: {"t":"respuesta","texto":…}) → su texto, o nil.
    static func respuesta(_ linea: String) -> String? {
        guard linea.contains("\"respuesta\""), let d = linea.data(using: .utf8),
              let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], (o["t"] as? String) == "respuesta",
              let t = o["texto"] as? String, !t.isEmpty else { return nil }
        return t
    }

    // MARK: lo que la burbuja pinta
    /// El nivel del micrófono (0…1) de un trozo de audio, para la onda del nido.
    static func nivel(_ muestras: UnsafeBufferPointer<Float>) -> Double {
        if muestras.isEmpty { return 0 }
        var suma: Float = 0
        for m in muestras { suma += m * m }
        let rms = (suma / Float(muestras.count)).squareRoot()
        if rms <= 0.000_01 { return 0 }
        let db = 20 * log10(Double(rms))                        // −50 dB (silencio) … −10 dB (voz fuerte)
        return min(1, max(0, (db + 50) / 40))
    }

    /// WSMVoz.<fn>(<json>), sin interpretar nada del texto dictado.
    static func js(_ fn: String, _ o: [String: Any]) -> String {
        let j = (try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return "typeof WSMVoz!=='undefined'&&WSMVoz.\(fn)(\(j))"
    }
}
