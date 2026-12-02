// La bandeja de fichas (Monito ronda 2 · bloque P), la parte que se prueba suelta (sin AppKit):
//   escritorio/mac/Pruebas/PruebasBandeja.swift, con Logica.swift, Seguridad.swift y LogicaModos.swift (A2: la ficha de
//   tocar, TextoFicha.deTocar, vive allí).
//
// Una ficha por pedido, todas en UNA bandeja pegada al monito (Bandeja.swift la pinta). Aquí vive:
//   · la ficha (FichaBandeja) y sus textos (TextoFicha): los arma la app con datos del portero (Seguridad.Ficha) o de la
//     página (la clase y el dato de un permiso de su motor). NUNCA con texto del agente: de un evento solo se leen
//     `clase`, `dato`, `opciones`, `nota` (de Workspace) e ids; cualquier frase que venga de más se ignora;
//   · la bandeja (Bandeja), diseño decidido el 28-nov (B con el medidor R2): UNA ficha abierta a la vez, como globo
//     del nido y del color de su agente; si hay varias, sus cabecitas en columna arriba del nido (de más de 4, 3 y
//     «+N») y al contestar una se abre sola la que sigue («2 de 5»); ~20 s sin tocarla → se dobla en su cabecita; las
//     del mismo tipo y bajo riesgo se juntan;
//   · el riesgo como se pinta (RiesgoFicha: las 3 barritas y su palabra), el armado de 0.6 s (ArmadoFicha), el enlace
//     que abre el dato escondido (VerDato: «Ver comando», «Ver archivo»…), la forma de cada monito para su cabecita
//     (FormaMonito) y los colores del agente (ColorFicha);
//   · «aprobar después» (Despues): la ficha guarda el pedido EXACTO de una acción del monito; el clic lo saca UNA vez y
//     solo si lo que se abriría sigue siendo lo mismo; lo que depende de la pantalla caduca;
//   · dónde va la bandeja (LugarBandeja), quién puede hacer cosas (PuedeActuar: una vez para todos, se apaga por
//     agente) y los ajustes chicos (el sonido, apagado de fábrica).
import CoreGraphics
import Foundation

enum TonoBandeja: String {
    /// te pregunta o te avisa · va a hacer algo que se deshace · sale de tu compu o no se deshace · ya quedó
    case lavanda, ambar, coral, menta
}

enum OrigenFicha: String {
    case portero, motor, aviso, oferta
}

enum EstadoFicha: String {
    /// espera tu clic y alguien (el agente) espera la respuesta · quedó para después (nadie espera) · ya pasó · hecho
    case esperando, despues, caducada, hecha
}

struct BotonFicha: Equatable {
    /// hazlo · permitir · permitir_turno · todas · sueltas · otra_vez · cerrar · si · olvidar
    var id: String
    var titulo: String
}

/// Un renglón de una ficha de trabajo (carril 6): un archivo, con lo que dice el sistema de él.
struct RenglonFicha: Equatable {
    var id: String
    /// «Ventas 2025.xlsx»
    var titulo: String
    /// «Documentos › Clientes · 21 nov 2026 · se abre con Excel»
    var detalle: String = ""
}

struct FichaBandeja: Equatable {
    var id: String
    var origen: OrigenFicha
    var tono: TonoBandeja
    var estado: EstadoFicha = .esperando
    var agente: String
    var nombre: String
    /// El color del agente (#rrggbb), para su puntito.
    var color: String = "#8b5cf6"
    /// Una frase con verbo: «Zenith quiere abrir YouTube».
    var titulo: String
    /// Lo que va a pasar, ENTERO (la dirección, la ruta, el comando). Es un dato: se pinta como dato.
    var detalle: String = ""
    /// url · ruta · app · comando · texto
    var detalleTipo: String = "texto"
    var sitio: String? = nil
    var leyo: String? = nil
    var puedeOlvidar = false
    var principal: BotonFicha
    var segundo: BotonFicha? = nil
    var conNo = true
    /// El texto simple de al lado del botón: «No» (o «Listo» en lo que ya quedó).
    var noTitulo = "No"
    var casilla: String? = nil
    var casillaMarcada = false
    var resaltarCasilla = false
    /// En letra chica: de quién viene («el portero del monito», «de su motor · Claude Code»).
    var pie: String = ""
    var armaMs = Tarjeta.armaMs
    var llego: Date
    /// Para juntar: la clase del permiso de su motor.
    var clase: String = ""
    /// Los ids de la página de un permiso de su motor (un grupo trae varios).
    var deMotor: [String] = []
    /// Fichas de trabajo (carril 6). Con `elige`, cada renglón es un botón y tu toque ELIGE Y APRUEBA ese (su botón:
    /// «r:<id>»; no hay botón principal). Sin `elige`, son los renglones de UNA intención con un solo botón.
    var renglones: [RenglonFicha] = []
    var elige = false
    /// junto5 · lo que va a pasar, por partes con su etiqueta (un borrador de correo: Para · Asunto · Texto), cada una
    /// ENTERA. Si las trae, la ficha las pinta en vez de `detalle` (que sigue trayendo lo mismo, junto, para quien no sepa).
    var partes: [ParteFicha] = []
    /// A2 · la ficha «a punto de tocar»: lo que se tocaría, con lo que dice el SISTEMA (nombre, rol, dónde, ventana). La
    /// arma TextoFicha.deTocar (LogicaModos.swift); nunca trae texto del agente.
    var identidad: IdentidadFicha? = nil
    /// A2 · «Hazlo y lo veo», junto a «Hazlo» (cuando se ofrece): la misma aprobación, y esa vez la ves en vivo.
    var tercero: BotonFicha? = nil

    /// El riesgo como se pinta (R2): sale de su tono y de su clase, como siempre.
    var riesgo: RiesgoFicha { RiesgoFicha.de(self) }

    /// El enlace que abre su dato (escondido de fábrica): «Ver comando», «Ver archivo», «Ver página» o «Ver detalle».
    var verDato: String { VerDato.etiqueta(detalleTipo) }

    /// Lo que va en su cajita de dato (en letra de máquina), ENTERO: el detalle; en una ficha de tocar, además, hacia
    /// dónde, hasta qué texto y cuántos pasos; en una de varios archivos (sin elegir), un renglón por archivo.
    var dato: String {
        if !renglones.isEmpty && !elige {
            return renglones.map { $0.detalle.isEmpty ? $0.titulo : $0.titulo + " — " + $0.detalle }.joined(separator: "\n")
        }
        var l = detalle.isEmpty ? [] : [detalle]
        if identidad != nil { l += partes.filter { $0.etiqueta != "Texto" }.map { $0.etiqueta + ": " + $0.valor } }
        return l.joined(separator: "\n")
    }

    /// Lo que la burbuja (y el chat grande del carril 3) necesita para pintarla: solo datos de la app.
    func json() -> [String: Any] {
        var d: [String: Any] = ["id": id, "origen": origen.rawValue, "tono": tono.rawValue, "estado": estado.rawValue, "riesgo": riesgo.rawValue,
                                "agente": agente, "nombre": nombre, "color": color, "titulo": titulo, "detalle": detalle,
                                "detalle_tipo": detalleTipo, "boton": principal.titulo, "boton_id": principal.id,
                                "con_no": conNo, "no": noTitulo, "pie": pie, "llego_s": llego.timeIntervalSince1970]
        if let s = sitio { d["sitio"] = s }
        let x = dato
        if x != detalle { d["dato"] = x }            // (lo de la cajita, si no es el detalle tal cual: varios archivos, tocar)
        if let l = leyo { d["leyo"] = l }
        if let s = segundo { d["segundo"] = s.titulo; d["segundo_id"] = s.id }
        if let c = casilla { d["casilla"] = c }
        if !partes.isEmpty { d["partes"] = partes.map { ["e": $0.etiqueta, "v": $0.valor] } }
        if let i = identidad { d["identidad"] = i.json() }
        if let t = tercero { d["tercero"] = t.titulo; d["tercero_id"] = t.id }
        if !renglones.isEmpty {
            d["renglones"] = renglones.map { ["id": $0.id, "titulo": $0.titulo, "detalle": $0.detalle] }
            d["elige"] = elige
        }
        return d
    }
}

/// A2 · la identidad de lo que se va a tocar, como la da el sistema: ««Reproducir (k)» · botón», «En: Safari ·
/// youtube.com», «Ventana: «Me at the zoo – YouTube»».
struct IdentidadFicha: Equatable {
    var nombre: String
    var rol: String
    var donde: String
    var ventana: String? = nil

    func json() -> [String: String] {
        var d = ["nombre": nombre, "rol": rol, "donde": donde]
        if let v = ventana { d["ventana"] = v }
        return d
    }
}

/// Una parte de lo que va a pasar, con su etiqueta («Para», «Asunto», «Texto»). La etiqueta es de la app; el valor, el dato.
struct ParteFicha: Equatable {
    var etiqueta: String
    var valor: String
}

/// Un permiso de su motor, como lo da el puente (escritorio/fichas_motor.py): la clase y el dato del pedido.
struct PermisoMotor: Equatable {
    var id: String
    var clase: String
    var dato: String
    var opciones: [String] = ["permitir", "negar"]
    /// Permisos claros (1-dic) · cuántos caracteres más traía su dato y no caben ni en el tope: la cajita lo dice («…
    /// recortado: N caracteres más») y se puede aprobar igual.
    var resto = 0
    var nota: String = ""
    var pedido: Date? = nil

    static let clases: Set<String> = ["comando", "crear", "cambiar", "borrar", "leer", "buscar", "pagina", "internet", "otra"]
    /// Lo que solo lee o busca: se junta cuando hay varias («Atlas quiere leer 4 páginas»).
    static let bajoRiesgo: Set<String> = ["leer", "buscar", "pagina", "internet"]
    /// Hasta dónde llega su dato ENTERO (el comando, lo que manda la herramienta): generoso, para que «Ver comando» lo
    /// enseñe completo. El MISMO número que el puente (control/base.TOPE_DATO, escritorio/fichas_motor).
    static let topeDato = 20000

    /// Un renglón del evento → el permiso. Solo se leen `id`, `clase`, `dato`, `resto`, `opciones`, `nota` y `pedido`: una
    /// frase que venga de más («texto», «titulo»…) no se usa.
    static func de(_ o: [String: Any]) -> PermisoMotor? {
        guard let id = (o["id"] as? String).flatMap({ Texto.limpio($0, tope: 200) }), !id.isEmpty else { return nil }
        let c = (o["clase"] as? String) ?? "otra"
        // su dato, hasta el tope (el mismo del puente); lo que pase se cuenta, junto con lo que ya no cupo en el puente
        let dato = Texto.limpio(o["dato"] as? String, tope: Int.max) ?? ""
        var p = PermisoMotor(id: id, clase: clases.contains(c) ? c : "otra", dato: String(dato.prefix(topeDato)))
        p.resto = max(0, (o["resto"] as? NSNumber)?.intValue ?? 0) + max(0, dato.count - topeDato)
        let ops = ((o["opciones"] as? [String]) ?? []).filter { ["permitir", "permitir_turno", "negar"].contains($0) }
        if !ops.isEmpty { p.opciones = ops }
        p.nota = Texto.limpio(o["nota"] as? String, tope: 240) ?? ""
        if let t = (o["pedido"] as? NSNumber)?.doubleValue, t > 0 { p.pedido = Date(timeIntervalSince1970: t) }
        return p
    }

    /// El evento «fichas» de un agente → (agente, motor, los que esperan, los que quedaron para después).
    static func evento(_ o: [String: Any]) -> (agente: String, motor: String, esperan: [PermisoMotor], despues: [PermisoMotor], interrumpidos: Int)? {
        guard (o["t"] as? String) == "fichas", let a = (o["agente"] as? String).flatMap({ Texto.limpio($0, tope: 80) }) else { return nil }
        func lista(_ k: String) -> [PermisoMotor] { ((o[k] as? [[String: Any]]) ?? []).prefix(40).compactMap(PermisoMotor.de) }
        let cortados = max(0, min(99, (o["interrumpidos"] as? NSNumber)?.intValue ?? 0))
        return (a, Texto.limpio(o["motor"] as? String, tope: 40) ?? "", lista("esperan"), lista("despues"), cortados)
    }
}

/// Los textos de las fichas: catálogos fijos de la app. Lo único que no es de la app es el DATO (la dirección, el
/// comando…), que va en `detalle` y nunca en el título.
enum TextoFicha {
    /// A2 · lo que la app sabe y el portero no, para armar la ficha de tocar: el modo que TÚ elegiste para ese agente y
    /// el momento (¿estás en una llamada?, ¿se ve su ventana?). La pone ModosApp; sin ella, lo de fábrica.
    static var escena: ((String, Destino) -> (Modo, Momento))?
    static let pieMotor = "de su motor"
    static let piePortero = "el portero de Compañero"

    /// «quiere …» / «quería …», por clase del permiso de su motor.
    static let frases: [String: String] = [
        "comando": "correr un comando", "crear": "crear un archivo", "cambiar": "cambiar un archivo",
        "borrar": "borrar un archivo", "leer": "leer un archivo", "buscar": "buscar en sus archivos",
        "pagina": "leer una página de internet", "internet": "buscar en internet", "otra": "usar una de sus herramientas",
    ]
    /// Varias juntas: «leer 4 páginas».
    static func varias(_ clase: String, _ n: Int) -> String {
        switch clase {
        case "leer": return "leer \(n) archivos"
        case "buscar": return "hacer \(n) búsquedas en sus archivos"
        case "pagina": return "leer \(n) páginas de internet"
        case "internet": return "hacer \(n) búsquedas en internet"
        default: return "hacer \(n) cosas"
        }
    }

    /// El tono de un permiso de su motor: lo que solo lee, lavanda si ya nadie espera y ámbar si espera; crear y cambiar,
    /// ámbar; un comando, borrar o una herramienta que no conozco, coral (no sé si se deshace).
    static func tono(_ clase: String, despues: Bool) -> TonoBandeja {
        if PermisoMotor.bajoRiesgo.contains(clase) { return despues ? .lavanda : .ambar }
        if clase == "crear" || clase == "cambiar" { return .ambar }
        return .coral
    }

    static func tipoDeDato(_ clase: String) -> String {
        switch clase {
        case "pagina": return "url"
        case "comando": return "comando"
        case "crear", "cambiar", "borrar", "leer": return "ruta"
        default: return "texto"
        }
    }

    static func nombreLimpio(_ n: String, _ id: String) -> String { Texto.limpio(n, tope: 40) ?? (Texto.limpio(id, tope: 40) ?? "Tu agente") }

    /// La ficha de un permiso de su motor (espera) o de uno que quedó para después.
    static func deMotor(_ p: PermisoMotor, agente: String, nombre: String, color: String, motor: String, despues: Bool, ahora: Date) -> FichaBandeja {
        let n = nombreLimpio(nombre, agente)
        let frase = frases[p.clase] ?? frases["otra"]!
        var f = FichaBandeja(id: (despues ? "md:" : "m:") + agente + ":" + p.id, origen: .motor, tono: tono(p.clase, despues: despues),
                             estado: despues ? .despues : .esperando, agente: agente, nombre: n, color: color,
                             titulo: "\(n) \(despues ? "quería" : "quiere") \(frase)",
                             principal: BotonFicha(id: despues ? "despues" : "permitir", titulo: "Sí"),
                             llego: p.pedido ?? ahora)
        f.detalle = p.resto > 0 ? (p.dato.isEmpty ? "" : p.dato + "\n") + recortado(p.resto) : p.dato
        f.detalleTipo = tipoDeDato(p.clase)
        if f.detalleTipo == "url" { f.sitio = Destino.host(p.dato) }
        f.clase = p.clase
        f.deMotor = [p.id]
        f.pie = pieMotor + (motor.isEmpty ? "" : " · " + motor) + (despues ? " · un solo uso" : "")
        if !despues, p.opciones.contains("permitir_turno") {
            f.segundo = BotonFicha(id: "permitir_turno", titulo: "Sí, y lo demás de esa carpeta")
            if !p.nota.isEmpty { f.pie += " · " + p.nota }
        }
        return f
    }

    /// El renglón de la cajita cuando su dato pasaba el tope: lo que no se ve, contado.
    static func recortado(_ n: Int) -> String { "… recortado: \(n) \(n == 1 ? "carácter" : "caracteres") más" }

    /// Varias del mismo tipo y bajo riesgo, juntas: «Atlas quiere leer 4 páginas · [Sí] [Ver una por una]» (el «Sí» es a
    /// las 4: lo dice la pregunta).
    static func grupo(_ fs: [FichaBandeja], clave: String) -> FichaBandeja {
        let p = fs[0], n = fs.count, despues = p.estado == .despues
        var g = FichaBandeja(id: "g:" + clave, origen: .motor, tono: p.tono, estado: p.estado, agente: p.agente, nombre: p.nombre,
                             color: p.color, titulo: "\(p.nombre) \(despues ? "quería" : "quiere") \(varias(p.clase, n))",
                             principal: BotonFicha(id: "todas", titulo: "Sí"),
                             llego: fs.map { $0.llego }.min() ?? p.llego)
        g.segundo = BotonFicha(id: "sueltas", titulo: "Ver una por una")
        g.conNo = false                       // «No» está en cada una («Ver una por una»)
        g.detalle = fs.map { $0.detalle }.filter { !$0.isEmpty }.joined(separator: "\n")      // todas, enteras
        g.detalleTipo = "lista"
        g.clase = p.clase
        g.deMotor = fs.flatMap { $0.deMotor }
        g.pie = p.pie
        return g
    }

    /// El botón de una ficha del portero: «Sí» (diseño B: la pregunta dice qué hará; todo se contesta con UN clic).
    static func boton(_ f: Ficha) -> String { "Sí" }

    /// La ficha de una acción del monito, con el veredicto del portero (CONTRATO_PORTERO_FICHAS.md).
    static func dePortero(_ f: Ficha, nombre: String, color: String, ahora: Date) -> FichaBandeja {
        // A2 · una ficha de TOCAR (CONTRATO_A2.md §1): la arma `deTocar` con la identidad que dio el sistema (`objetivo`)
        if let o = f.objetivo, let t = f.toque, let tipo = TipoTocar(rawValue: t.tipo) {
            let (elegido, m0) = escena?(f.agente, o) ?? (Modo.segundoPlano, Momento())
            var m = m0
            let por = f.vivoPor ?? []
            m.coral = m.coral || por.contains("coral")
            m.antesNoCambio = m.antesNoCambio || por.contains("tras_sin_cambio")
            var b = deTocar(id: f.id, tipo: tipo, objetivo: IdentidadObjetivo.de(o), tono: f.tono == .coral ? .coral : .ambar, agente: f.agente,
                            nombre: nombre, color: color, elegido: elegido, momento: m, ofreceVerlo: f.ofreceEnVivo == true, texto: t.texto,
                            leyo: f.leyo.map { "leyó: " + $0 }, casilla: f.recordable != nil ? f.recordarTexto : nil, deshacer: f.deshacer, ahora: ahora)
            // lo demás del toque, con etiquetas de la app: hacia dónde desplaza, hasta qué texto, cuántos pasos
            if let h = t.hasta { b.partes.append(ParteFicha(etiqueta: "Hasta", valor: h)) } else if let h = t.hacia { b.partes.append(ParteFicha(etiqueta: "Hacia", valor: h)) }
            if let n = t.pasos { b.partes.append(ParteFicha(etiqueta: "Pasos", valor: String(n))) }
            if t.bajaPrimero { b.partes.append(ParteFicha(etiqueta: "Antes", valor: "bajo hasta que se vea")) }
            if f.noVenia == true { b.leyo = (b.leyo.map { $0 + " · " } ?? "") + "esto no venía en tu mensaje" }
            b.puedeOlvidar = f.puedeOlvidar
            b.resaltarCasilla = b.casilla != nil && f.ofrecerRecordar
            b.armaMs = max(f.armaMs, Tarjeta.armaMs)
            if f.prende == "tocar" { b.pie = "Con tu «Hazlo», \(b.nombre) podrá tocar y desplazar, preguntándote · " + b.pie }
            return b
        }
        var b = FichaBandeja(id: "p:" + f.id, origen: .portero, tono: f.tono == .coral ? .coral : .ambar, agente: f.agente,
                             nombre: nombreLimpio(nombre, f.agente), color: color, titulo: f.titulo,
                             principal: BotonFicha(id: "hazlo", titulo: boton(f)), llego: ahora)
        b.detalle = f.detalle
        // (un borrador de correo, carril 6: Para, Asunto y el texto, enteros, como texto)
        b.detalleTipo = f.detalleTipo == "url" ? "url" : (f.detalleTipo == "app" ? "app"
            : (f.detalleTipo == "elemento" || f.detalleTipo == "correo" ? "texto" : "ruta"))
        b.sitio = f.sitio
        if f.detalleTipo == "correo" { b.partes = partesCorreo(f.detalle) }      // junto5: Para · Asunto · Texto, cada uno en su renglón
        if let l = f.leyo { b.leyo = "leyó: " + l }
        b.puedeOlvidar = f.puedeOlvidar
        // lo coral nunca trae casilla (aunque alguien se la pusiera al veredicto)
        if b.tono != .coral, f.recordable != nil, let t = f.recordarTexto { b.casilla = t; b.resaltarCasilla = f.ofrecerRecordar }
        b.pie = piePortero + (f.motivo.isEmpty || b.tono != .coral ? "" : " · " + f.motivo)
        b.armaMs = max(f.armaMs, Tarjeta.armaMs)
        return b
    }

    /// El detalle de un borrador («Para: …\nAsunto: …\n\n<texto>», como lo arma el portero: ArmarFicha) en sus tres partes.
    /// Las direcciones y el asunto no llevan renglones (Borrador los revisa), así que el corte no tiene pierde. Si el
    /// detalle no tiene esa forma, ninguna parte (la ficha enseña el detalle entero, como antes).
    static func partesCorreo(_ detalle: String) -> [ParteFicha] {
        let lineas = detalle.split(separator: "\n", maxSplits: 3, omittingEmptySubsequences: false).map(String.init)
        guard lineas.count >= 2, lineas[0].hasPrefix("Para: "), lineas[1].hasPrefix("Asunto: ") else { return [] }
        guard lineas.count == 2 || lineas[2].isEmpty else { return [] }
        return [ParteFicha(etiqueta: "Para", valor: String(lineas[0].dropFirst("Para: ".count))),
                ParteFicha(etiqueta: "Asunto", valor: String(lineas[1].dropFirst("Asunto: ".count))),
                ParteFicha(etiqueta: "Texto", valor: lineas.count > 3 ? lineas[3] : "")]
    }

    /// Lo que escribiría (lo único que viene del modelo): se enseña ENTERO y como dato, entre comillas, bajo el detalle.
    static func conValores(_ b: FichaBandeja, _ valores: [(campo: String, valor: String)]) -> FichaBandeja {
        guard !valores.isEmpty else { return b }
        var x = b
        let lineas = valores.map { ($0.campo.isEmpty ? "" : $0.campo + ": ") + "«" + $0.valor + "»" }
        x.detalle = ([b.detalle] + lineas).filter { !$0.isEmpty }.joined(separator: "\n")
        return x
    }

    /// La misma, cuando ya nadie espera (no estabas): «Zenith quería abrir YouTube · [Abrir]».
    static func despues(_ b: FichaBandeja, _ f: Ficha) -> FichaBandeja {
        var x = b
        x.estado = .despues
        x.titulo = "\(b.nombre) quería \(f.verbo) \(f.objeto)"
        x.pie = piePortero + " · lo hago yo directo, sin despertar a \(b.nombre)"
        x.casilla = nil                    // «no me preguntes» se decide con el agente esperando, no después
        return x
    }

    /// Lo que dependía de la pantalla: «Ya pasó · [Pedírselo otra vez]».
    static func caducada(_ b: FichaBandeja, motivo: String = "") -> FichaBandeja {
        var x = b
        x.estado = .caducada
        x.tono = .ambar
        x.titulo = "Ya pasó"
        x.detalle = b.titulo                 // el título de SU ficha (de la app), ahora como lo que era
        x.detalleTipo = "texto"
        x.sitio = nil
        x.leyo = nil
        x.principal = BotonFicha(id: "otra_vez", titulo: "Pedírselo otra vez")
        x.segundo = nil
        x.casilla = nil
        x.conNo = true
        x.pie = motivo.isEmpty ? "lo que había en pantalla ya cambió" : motivo
        return x
    }

    /// La primera vez (E5): UNA ficha que prende «hacer cosas en mi Mac» y hace lo pedido. La casilla viene marcada:
    /// una vez para todos tus agentes (E3-b); se apaga por agente en el menú.
    static func primera(_ f: Ficha, nombre: String, color: String, ahora: Date) -> FichaBandeja {
        var b = dePortero(f, nombre: nombre, color: color, ahora: ahora)
        b.titulo = "¿Dejo que \(b.nombre) abra cosas en tu Mac? Empiezo con \(f.objeto)"
        b.principal = BotonFicha(id: "hazlo", titulo: "Sí")
        b.casilla = "Para todos mis agentes"
        b.casillaMarcada = true
        b.resaltarCasilla = false
        b.pie = "Te pregunta antes de cada cosa · se apaga en el menú de Compañero"
        return b
    }

    /// «Abrí YouTube · [Cerrar]» (lo que ya hizo). `texto`: el aviso de la app (AvisoAbrir), no del agente.
    static func hecho(id: String, texto: String, agente: String, nombre: String, color: String, deshacer: String?, ahora: Date) -> FichaBandeja {
        var b = FichaBandeja(id: "h:" + id, origen: .aviso, tono: .menta, estado: .hecha, agente: agente,
                             nombre: nombreLimpio(nombre, agente), color: color, titulo: texto,
                             principal: BotonFicha(id: "cerrar", titulo: "Cerrar"), llego: ahora)
        // lo que se deshace: su botón lo cierra («Cerrar Calculadora») y «Listo» quita la ficha; si no, [Cerrar] la quita
        if let d = deshacer { b.principal = BotonFicha(id: "deshacer", titulo: d); b.noTitulo = "Listo" }
        b.conNo = deshacer != nil
        b.armaMs = 0
        return b
    }

    /// Las dos fichas de trabajo (carril 6 · CONTRATO_BANDEJA_PIDE_CARRIL6.md). `elegir`: «¿Cuál abro?» y cada archivo es
    /// un botón (tu toque elige y aprueba). Si no: una intención = una ficha, con sus renglones y UN botón («Abrir los 2»).
    /// El título y los renglones los arma la app con lo que dice el sistema; siempre ámbar (lo coral va una por una).
    static func deTrabajo(id: String, elegir: Bool, titulo: String, boton: String, renglones: [RenglonFicha], agente: String,
                          nombre: String, color: String, armaMs: Int = Tarjeta.armaMs, ahora: Date) -> FichaBandeja {
        var b = FichaBandeja(id: "w:" + id, origen: .portero, tono: .ambar, agente: agente, nombre: nombreLimpio(nombre, agente),
                             color: color, titulo: Texto.limpio(titulo, tope: 160) ?? "¿Cuál abro?",
                             principal: BotonFicha(id: elegir ? "" : "todos", titulo: elegir ? "" : (Texto.limpio(boton, tope: 40) ?? "Abrir")),
                             llego: ahora)
        b.renglones = renglones
        b.elige = elegir
        b.noTitulo = elegir ? "Ninguno" : "No"
        b.pie = piePortero + " · se abren detrás de tu ventana"
        b.armaMs = max(armaMs, Tarjeta.armaMs)
        return b
    }

    /// junto5 · la primera vez con una ficha de trabajo (E5): la MISMA ficha prende «hacer cosas en mi Mac» y abre lo
    /// que toques. La casilla viene marcada (una vez para todos tus agentes), como en `primera`.
    static func primeraDeTrabajo(_ b: FichaBandeja) -> FichaBandeja {
        var x = b
        x.titulo = b.elige ? "¿Dejo que \(b.nombre) abra cosas en tu Mac? Elige con cuál empiezo"
                           : "¿Dejo que \(b.nombre) abra cosas en tu Mac? Empiezo con estos \(b.renglones.count)"
        x.casilla = "Para todos mis agentes"
        x.casillaMarcada = true
        x.resaltarCasilla = false
        x.pie = "Te pregunta antes de cada cosa · se apaga en el menú de Compañero"
        return x
    }

    /// junto5 · la misma ficha de trabajo cuando ya nadie espera (no estabas, o se acabó su turno): se queda, con sus
    /// renglones. Tu toque lo hace la app directo, sin despertar al agente.
    static func trabajoDespues(_ b: FichaBandeja, ahora: Date) -> FichaBandeja {
        var x = b
        x.estado = .despues
        let n = b.renglones.count
        x.titulo = b.elige ? "\(b.nombre) quería abrir uno de estos. ¿Cuál abro?" : "\(b.nombre) quería abrir estos \(n) archivos"
        x.casilla = nil
        x.pie = piePortero + " · lo hago yo directo, sin despertar a \(b.nombre)"
        x.llego = ahora                       // se vuelve a armar (0.6 s) al quedarse
        return x
    }

    /// Lo que cortó un reinicio de la página (E9): no fue un «no» tuyo; se le puede pedir otra vez.
    static func interrumpida(_ n: Int, agente: String, nombre: String, color: String, ahora: Date) -> FichaBandeja {
        let quien = nombreLimpio(nombre, agente)
        var b = FichaBandeja(id: "mi:" + agente, origen: .motor, tono: .lavanda, estado: .caducada, agente: agente, nombre: quien,
                             color: color, titulo: n == 1 ? "Workspace se reinició y un permiso de \(quien) quedó sin contestar"
                                : "Workspace se reinició y \(n) permisos de \(quien) quedaron sin contestar",
                             principal: BotonFicha(id: "otra_vez", titulo: "Pedírselo otra vez"), llego: ahora)
        b.pie = "no fue un «no» tuyo"
        return b
    }

    /// «Atlas te pregunta · [Contestar]»: la pregunta misma (texto del agente) NO va en la ficha; se contesta en su chat.
    static func pregunta(agente: String, nombre: String, color: String, ahora: Date) -> FichaBandeja {
        var b = FichaBandeja(id: "q:" + agente, origen: .aviso, tono: .lavanda, agente: agente, nombre: nombreLimpio(nombre, agente),
                             color: color, titulo: "\(nombreLimpio(nombre, agente)) te pregunta",
                             principal: BotonFicha(id: "contestar", titulo: "Contestar"), llego: ahora)
        b.noTitulo = "Luego"
        b.pie = "su pregunta está en su chat: «Contestar» lo abre"
        b.armaMs = 0
        return b
    }

    /// El id de la ficha de una propuesta de encargo.
    static func idPropuesta(_ id: String) -> String { "enc:" + id }

    /// 30-nov · la propuesta de encargo con el chat cerrado: SU ficha junto al nido, con «Encargar» y «Ahora no» (antes
    /// se quedaba invisible en una burbuja cerrada y se rendía sola). La arma la app con lo suyo: lo que TÚ pediste (tus
    /// últimos mensajes o el botón que apretaste), el archivo de verdad, la plantilla y lo que puede (Propuesta.nivel). El
    /// título que puso el agente NO va. `casilla`: con un motor que Workspace no acota, encargarlo pide marcar «igual que
    /// en su página» (como en la tarjeta del chat); sin marcarla no se encarga.
    /// `cambio` (1-dic): un cambio a algo que ya te entregó: (su nombre, la versión que sigue). La ficha dice «Cambiar
    /// «X» → v2» y la v2 sale junto a la anterior.
    static func propuesta(id: String, agente: String, nombre: String, color: String, pedido: String, puede: String,
                          archivo: String?, plantilla: String?, casilla: String?, ahora: Date,
                          cambio: (nombre: String, v: Int)? = nil) -> FichaBandeja {
        let quien = nombreLimpio(nombre, agente)
        let lo = String(pedido.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1000))
        var b = FichaBandeja(id: idPropuesta(id), origen: .aviso, tono: .ambar, agente: agente, nombre: quien, color: color,
                             titulo: cambio.map { "\(quien) propone: cambiar «\($0.nombre)» → v\($0.v)" }
                                ?? "\(quien) propone encargarlo en segundo plano",
                             principal: BotonFicha(id: "encargar", titulo: cambio.map { "Hacer la v\($0.v)" } ?? "Encargar"),
                             llego: ahora)
        b.detalle = lo
        var partes = [ParteFicha(etiqueta: "Pediste", valor: lo)]
        if let c = cambio { partes.append(ParteFicha(etiqueta: "Cambia", valor: c.nombre + " (queda junto a la anterior)")) }
        if let a = archivo, !a.isEmpty { partes.append(ParteFicha(etiqueta: "Lleva", valor: a)) }
        if let p = plantilla, !p.isEmpty { partes.append(ParteFicha(etiqueta: "Usa", valor: p)) }
        partes.append(ParteFicha(etiqueta: "Puede", valor: puede))
        b.partes = partes
        b.segundo = BotonFicha(id: "chat", titulo: "Verla en el chat")
        b.noTitulo = "Ahora no"
        b.casilla = casilla
        b.pie = "Encargo · lo hace su conversación de trabajo y te aviso al terminar"
        return b
    }

    /// Pasó su tiempo (la herramienta del agente ya no espera): la ficha lo dice y se queda. Si la apruebas, igual se hace.
    static func propuestaVencida(_ b: FichaBandeja) -> FichaBandeja {
        var x = b
        x.pie = "Ya no te espera: si lo encargas, lo hace en segundo plano y te aviso al terminar"
        return x
    }

    /// Al tercer OK del mismo tipo: «Ya van 3. ¿Dejo de preguntarte para abrir apps?».
    static func oferta(_ t: TipoRecordado, agente: String, nombre: String, color: String, ahora: Date) -> FichaBandeja {
        var b = FichaBandeja(id: "o:" + t.rawValue, origen: .oferta, tono: .lavanda, agente: agente,
                             nombre: nombreLimpio(nombre, agente), color: color, titulo: t.pregunta,
                             principal: BotonFicha(id: "si", titulo: "Sí"), llego: ahora)
        b.pie = "Lo quitas en el menú de Compañero: «Lo que hace sin preguntar»"
        return b
    }

    /// Lo que se le manda al agente con «Pedírselo otra vez» (lo arma la app con el título de SU ficha).
    static func otraVez(_ b: FichaBandeja) -> String {
        b.id.hasPrefix("mi:")
            ? "Ya volví. Lo que quedó sin contestar por el reinicio: si todavía hace falta, vuelve a pedírmelo."
            : "Ya volví. Lo que pediste antes ya pasó (lo que había en mi pantalla cambió): si todavía hace falta, vuelve a pedírmelo."
    }
}

/// La bandeja: qué fichas hay, cuál está abierta, si está doblada y qué cabecitas se ven.
///
/// Diseño decidido (28-nov, F1-a · F3-b · F5-c · F2-a): UNA ficha abierta a la vez, como globo del nido. Si hay varias,
/// sus cabecitas van en columna arriba del nido (la abierta, marcada); de más de 4 se ven 3 y «+N». Al contestar la
/// abierta se abre sola la que sigue («2 de 5»). ~20 s sin tocarla, se dobla en su cabecita (las cabecitas se quedan).
/// La abierta no cambia sola cuando llega otra: la nueva sale como cabecita (lo que vas a apretar no se mueve).
struct Bandeja {
    /// Sin tocarla este rato, se dobla en su cabecita (queda el número en el monito y el puntito en la barra de menú).
    static let plegarA: TimeInterval = 20
    /// Hasta cuántas cabecitas se ven todas; de más, se ven 3 y «+N».
    static let cabezas = 4
    /// «Abrí YouTube · [Cerrar]» se va sola.
    static let hechaSeVa: TimeInterval = 12
    /// M-1 · «Ya pasó · [Pedírselo otra vez]» tampoco se queda para siempre: a los 15 min se va sola. («Para después» NO
    /// se va: guarda algo que dijiste que verías.)
    static let caducadaSeVa: TimeInterval = 900
    /// Desde cuándo está caducada cada una (su rato cuenta desde que caducó, no desde que llegó).
    private var caduco: [String: Date] = [:]

    /// M-1 · en qué lugar de la fila va: primero lo que tiene a un agente ESPERANDO tu clic, luego lo de después, luego
    /// lo que ya pasó y al final lo que ya quedó. Así la primera cabecita (junto al nido) es lo que te necesita ahora.
    static func urgencia(_ e: EstadoFicha) -> Int {
        switch e {
        case .esperando: return 0
        case .despues: return 1
        case .caducada: return 2
        case .hecha: return 3
        }
    }

    enum Llegada: Equatable { case nueva, cambio, igual }

    private(set) var fichas: [FichaBandeja] = []
    private(set) var plegada = true
    private(set) var tocada = Date.distantPast
    /// Los grupos que pediste ver «una por una».
    private(set) var sueltos: Set<String> = []
    /// La que está abierta (su id en la vista: la ficha o su grupo «g:…»). nil: no hay ninguna.
    private(set) var abierta: String?
    /// Cuántas contestaste en esta tanda: «2 de 5» es la segunda de las cinco. Vuelve a 0 al vaciarse o al doblarse.
    private(set) var respondidas = 0
    /// La vista de la última vez (para saber cuál «sigue» cuando se va la abierta).
    private var antes: [String] = []
    /// 30-nov · las que ya se doblaron (tú o sus 20 s) o llegaron ya vistas (lo que pedía en el chat que cerraste): no se
    /// despliegan solas. Al contestar la que tienes abierta no se abre sola una de estas: se dobla todo. Una ficha NUEVA
    /// sí sale (es el aviso); tu clic en el monito (o en su cabecita) las vuelve a enseñar.
    private(set) var dobladas: Set<String> = []

    func ficha(_ id: String) -> FichaBandeja? { fichas.first { $0.id == id } }

    /// Las que esperan tu clic (lo que ya quedó no cuenta).
    var cuenta: Int { fichas.filter { $0.estado != .hecha }.count }
    /// Doblada con algo pendiente: el puntito en la carita de la barra de menú.
    var punto: Bool { plegada && cuenta > 0 }
    var vacia: Bool { fichas.isEmpty }

    /// Llega (o cambia) una ficha. Una nueva despliega la bandeja y cuenta como «tocada» (sus 20 s empiezan). Si estaba
    /// doblada, se abre la que llegó (sola: lo que doblaste se queda doblado); si ya había una abierta, esa se queda y la
    /// nueva sale en su cabecita. `desplegar` false: ya la viste (lo que pedía en el chat que cerraste) y llega doblada,
    /// con su cabecita y su número.
    @discardableResult
    mutating func poner(_ f: FichaBandeja, ahora: Date, desplegar: Bool = true) -> Llegada {
        if f.estado == .caducada { if caduco[f.id] == nil { caduco[f.id] = ahora } } else { caduco[f.id] = nil }
        if let i = fichas.firstIndex(where: { $0.id == f.id }) {
            if fichas[i] == f { return .igual }
            var x = f
            x.llego = fichas[i].llego
            if fichas[i] == x { return .igual }
            fichas[i] = x
            acomodar()
            return .cambio
        }
        fichas.append(f)
        if !desplegar {
            dobladas.insert(f.id)
            acomodar()
            return .nueva
        }
        dobladas.remove(f.id)
        if plegada || abierta == nil { abierta = idEnVista(f.id) }
        plegada = false
        tocada = ahora
        acomodar()
        return .nueva
    }

    @discardableResult
    mutating func quitar(_ id: String) -> FichaBandeja? {
        guard let i = fichas.firstIndex(where: { $0.id == id }) else { return nil }
        let f = fichas.remove(at: i)
        caduco[id] = nil
        dobladas.remove(id)
        acomodar()
        return f
    }

    /// Los permisos de su motor de UN agente, como están ahora (la foto de la página manda): las que ya no vienen se
    /// van; las nuevas llegan. → cuántas nuevas.
    @discardableResult
    mutating func ponerDeMotor(agente: String, _ nuevas: [FichaBandeja], ahora: Date) -> Int {
        let ids = Set(nuevas.map { $0.id })
        fichas.removeAll { $0.origen == .motor && $0.agente == agente && !ids.contains($0.id) }
        acomodar()
        var n = 0
        for f in nuevas where poner(f, ahora: ahora) == .nueva { n += 1 }
        return n
    }

    /// El ratón encima o un clic: no se dobla mientras la usas.
    mutating func tocar(ahora: Date) { tocada = ahora }

    /// Un clic en el monito con algo pendiente: se despliega (NO cancela nada). → false si no había nada que enseñar.
    /// Lo pediste tú: lo doblado vuelve a estar a la mano (al contestar una, se abre la que sigue).
    mutating func desplegar(ahora: Date) -> Bool {
        guard !fichas.isEmpty else { return false }
        dobladas = []
        plegada = false
        tocada = ahora
        acomodar()
        return true
    }

    /// Un clic en una cabecita: se abre su ficha (y la bandeja se despliega). → false si ya no está.
    @discardableResult
    mutating func abrir(_ id: String, ahora: Date) -> Bool {
        guard vista().contains(where: { $0.id == id }) else { return false }
        miembros(id).forEach { dobladas.remove($0.id) }
        abierta = id
        plegada = false
        tocada = ahora
        return true
    }

    /// Se dobla (tú o sus 20 s): lo que había queda doblado y no se vuelve a desplegar solo.
    mutating func plegar() { plegada = true; respondidas = 0; dobladas = Set(fichas.map { $0.id }) }

    /// ¿Lo que se ve con ese id (la ficha o su grupo) está doblado? (todas las suyas)
    func doblada(_ idVista: String) -> Bool {
        let ms = miembros(idVista)
        return !ms.isEmpty && ms.allSatisfy { dobladas.contains($0.id) }
    }

    /// «Ver una por una»: el grupo se abre en sus fichas (y queda abierta la primera de ellas).
    mutating func soltar(_ clave: String) {
        let primera = fichas.first { Bandeja.claveGrupo($0) == clave }?.id
        sueltos.insert(clave)
        if abierta == "g:" + clave { abierta = primera }
        acomodar()
    }

    /// Cada rato: lo hecho se va solo y, sin tocarla 20 s, se dobla. → true si algo cambió.
    mutating func tic(ahora: Date) -> Bool {
        var cambio = false
        let n0 = fichas.count
        fichas.removeAll { $0.estado == .hecha && ahora.timeIntervalSince($0.llego) >= Bandeja.hechaSeVa }
        fichas.removeAll { $0.estado == .caducada && ahora.timeIntervalSince(caduco[$0.id] ?? $0.llego) >= Bandeja.caducadaSeVa }
        if fichas.count != n0 { cambio = true; caduco = caduco.filter { k, _ in fichas.contains { $0.id == k } }; acomodar() }
        if fichas.isEmpty { if !plegada { plegada = true; cambio = true }; return cambio }
        if !plegada, ahora.timeIntervalSince(tocada) >= Bandeja.plegarA { plegar(); cambio = true }
        return cambio
    }

    static func claveGrupo(_ f: FichaBandeja) -> String? {
        guard f.origen == .motor, PermisoMotor.bajoRiesgo.contains(f.clase), f.estado == .esperando || f.estado == .despues else { return nil }
        return f.agente + "|" + f.clase + "|" + f.estado.rawValue
    }

    /// El id con que se ve una ficha: ella misma, o su grupo si va junta con otras.
    func idEnVista(_ id: String) -> String {
        guard let f = ficha(id), let k = Bandeja.claveGrupo(f), !sueltos.contains(k),
              fichas.filter({ Bandeja.claveGrupo($0) == k }).count >= 2 else { return id }
        return "g:" + k
    }

    /// Todas, como se ven: las del mismo tipo y bajo riesgo juntas, en FILA por lo que te necesita ahora (M-1: primero
    /// las que esperan, por orden de llegada, como una fila: la que lleva más rato esperando va junto al nido; luego
    /// después, ya pasó y hecho, en su orden de llegada).
    func vista() -> [FichaBandeja] {
        var grupos: [String: [FichaBandeja]] = [:]
        for f in fichas { if let k = Bandeja.claveGrupo(f), !sueltos.contains(k) { grupos[k, default: []].append(f) } }
        var out: [FichaBandeja] = [], hechos: Set<String> = []
        for f in fichas {
            if let k = Bandeja.claveGrupo(f), let g = grupos[k], g.count >= 2 {
                if hechos.insert(k).inserted { out.append(TextoFicha.grupo(g, clave: k)) }
            } else { out.append(f) }
        }
        return out.enumerated().sorted { a, b in
            let ua = Bandeja.urgencia(a.element.estado), ub = Bandeja.urgencia(b.element.estado)
            if ua != ub { return ua < ub }
            if ua == 0, a.element.llego != b.element.llego { return a.element.llego < b.element.llego }
            return a.offset < b.offset
        }.map { $0.element }
    }

    /// La ficha abierta, como se ve (nil si no hay o si está doblada).
    var laAbierta: FichaBandeja? {
        guard !plegada, let a = abierta else { return nil }
        return vista().first { $0.id == a }
    }

    /// Las cabecitas: en orden (la primera, junto al nido) y cuántas más no caben («+N»). Hasta 4 se ven todas; de más,
    /// 3 y «+N», y la abierta siempre está entre las que se ven. Una sola ficha abierta no lleva cabecita (es su globo);
    /// doblada, sí.
    func cola() -> (cabezas: [FichaBandeja], mas: Int) {
        let v = vista()
        if v.count <= 1 { return (plegada ? v : [], 0) }
        if v.count <= Bandeja.cabezas { return (v, 0) }
        var c = Array(v.prefix(3))
        if let a = abierta, !c.contains(where: { $0.id == a }), let x = v.first(where: { $0.id == a }) { c[2] = x }
        return (c, v.count - 3)
    }

    /// La primera que no tiene cabecita a la vista (lo que abre «+N»).
    func primeraOculta() -> String? {
        let c = Set(cola().cabezas.map { $0.id })
        return vista().first { !c.contains($0.id) }?.id
    }

    /// «2 de 5»: la abierta es la n-ésima de esta tanda (las que contestaste + las que quedan). nil si es una sola.
    func posicion() -> (n: Int, de: Int)? {
        let quedan = vista().count, total = respondidas + quedan
        guard total > 1, quedan > 0 else { return nil }
        return (respondidas + 1, total)
    }

    /// Tras cada cambio: si la abierta se fue, se abre sola la que sigue (la primera de la fila, junto al nido) y cuenta
    /// como una contestada; vacía, la tanda vuelve a empezar.
    private mutating func acomodar() {
        let v = vista().map { $0.id }
        defer { antes = v }
        dobladas = dobladas.filter { d in fichas.contains { $0.id == d } }
        if v.isEmpty { abierta = nil; respondidas = 0; return }
        if let a = abierta, v.contains(a), plegada || !doblada(a) { return }
        if abierta != nil, v.count < antes.count { respondidas += 1 }
        // la que sigue es la primera que NO doblaste; si todas lo están, se dobla todo (nada se despliega solo)
        if let sigue = v.first(where: { !doblada($0) }) { abierta = sigue; return }
        abierta = v[0]
        if !plegada { plegada = true; respondidas = 0 }
    }

    /// Los miembros de una ficha (ella misma, o las de su grupo).
    func miembros(_ id: String) -> [FichaBandeja] {
        if id.hasPrefix("g:") {
            let k = String(id.dropFirst(2))
            return fichas.filter { Bandeja.claveGrupo($0) == k }
        }
        return ficha(id).map { [$0] } ?? []
    }
}

/// 30-nov · el puntito de la barra de menú: cuántas cosas te esperan que NO están a la vista. Las fichas cuentan si están
/// dobladas o el Compañero está escondido (nada suyo sale en pantalla); los toques (encargos que terminaron o te necesitan,
/// respuestas que llegaron con el chat cerrado) cuentan siempre hasta que los ves. Al volver a verlo, ahí están.
enum PuntoBarra {
    static func cuantas(fichas: Int, plegada: Bool, escondida: Bool, toques: Int) -> Int {
        (plegada || escondida ? max(0, fichas) : 0) + max(0, toques)
    }

    /// Lo que se pinta junto a su carita: nada, «●» o «● 3» (de 10 en adelante, «● 9+»).
    static func titulo(_ n: Int) -> String {
        n <= 0 ? "" : n == 1 ? "●" : "● " + (n > 9 ? "9+" : String(n))
    }

    static func ayuda(_ n: Int) -> String {
        n <= 0 ? "Workspace Compañero · ⌥ Espacio"
            : n == 1 ? "Workspace Compañero · tienes algo esperándote (un clic en el monito lo enseña)"
            : "Workspace Compañero · tienes \(n) cosas esperándote (un clic en el monito las enseña)"
    }
}

/// R2 · el riesgo de una ficha, como se pinta: un medidor de 3 barritas que suben y se llenan, con su palabra. Sale de
/// la MISMA lógica de siempre: su tono (lavanda · ámbar · coral · menta) y, en un permiso de su motor, su clase (lo que
/// solo lee o busca es «Solo mira» aunque un agente esté esperando). El color de la ficha es el de su agente (R1-a).
enum RiesgoFicha: String {
    case mira, cambia, delicado, termino

    /// Cuántas barritas se llenan (0: «Terminó» lleva su palomita).
    var barras: Int {
        switch self {
        case .mira: return 1
        case .cambia: return 2
        case .delicado: return 3
        case .termino: return 0
        }
    }

    var palabra: String {
        switch self {
        case .mira: return "Solo mira"
        case .cambia: return "Cambia algo"
        case .delicado: return "Delicado"
        case .termino: return "Terminó"
        }
    }

    var color: String {
        switch self {
        case .mira: return "#9db4ff"
        case .cambia: return "#ffcf7a"
        case .delicado: return "#ff8f86"
        case .termino: return "#9fe3b0"
        }
    }

    static func de(_ f: FichaBandeja) -> RiesgoFicha {
        if f.estado == .hecha || f.tono == .menta { return .termino }
        if f.tono == .coral { return .delicado }
        if f.origen == .motor, PermisoMotor.bajoRiesgo.contains(f.clase) { return .mira }
        return f.tono == .ambar ? .cambia : .mira
    }
}

/// El armado (28-nov, igual para todas): lo que aprueba se activa a los `armaMs` (0.6 s) de verse, y solo cuenta el clic
/// de una persona (BotonTarjeta). 1-dic: lo delicado ya no pide bajar hasta el final de su dato; se arma igual que todas.
enum ArmadoFicha {
    static func armada(ms: Double, armaMs: Int) -> Bool { ms >= Double(armaMs) }
}

/// 1-dic · el dato (el comando, la ruta, la dirección, el borrador) va escondido de fábrica, también en lo delicado: el
/// mensaje va primero. Un enlace chico lo abre ENTERO (con su barrita si no cabe) y dice qué es; abierto, «Ocultar».
enum VerDato {
    static let ocultar = "Ocultar"

    static func etiqueta(_ tipo: String) -> String {
        switch tipo {
        case "comando": return "Ver comando"
        case "ruta": return "Ver archivo"
        case "url": return "Ver página"
        default: return "Ver detalle"
        }
    }
}

/// Los colores de una ficha: los de su agente (R1-a). «#rrggbb» → componentes 0…1.
enum ColorFicha {
    static let fondo = "#1c1d25"
    static let deFabrica = "#8b5cf6"

    static func rgb(_ s: String) -> (r: Double, g: Double, b: Double)? {
        var h = s.trimmingCharacters(in: .whitespaces)
        if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let n = UInt32(h, radix: 16) else { return nil }
        return (Double((n >> 16) & 255) / 255, Double((n >> 8) & 255) / 255, Double(n & 255) / 255)
    }

    /// Como `color-mix(in srgb, a p, b)`: el globo es su color al 22 % sobre el fondo oscuro.
    static func mezcla(_ a: String, _ p: Double, _ b: String = fondo) -> (r: Double, g: Double, b: Double) {
        let x = rgb(a) ?? rgb(deFabrica)!, y = rgb(b) ?? rgb(fondo)!
        return (x.r * p + y.r * (1 - p), x.g * p + y.g * (1 - p), x.b * p + y.b * (1 - p))
    }

    /// ¿Es claro? (entonces las letras sobre él van oscuras; si no, claras). La misma regla que los monitos de la página.
    static func claro(_ s: String) -> Bool {
        let c = rgb(s) ?? rgb(deFabrica)!
        return (c.r * 255 * 299 + c.g * 255 * 587 + c.b * 255 * 114) / 1000 > 150
    }
}

/// La forma de cada monito, para su cabecita (las mismas siluetas de la página: web/front/src/10_monitos.js, PATH), en
/// medidas de 0 a 100 con la y hacia abajo, y dónde van sus ojos (dos pastillas).
enum FormaMonito {
    static let caminos: [String: String] = [
        "bolita": "M50 12C74 12 90 30 90 54S74 92 50 92 10 78 10 54 26 12 50 12Z",
        "pico": "M50 10C58 10 64 20 72 34 82 52 92 66 92 78 92 90 82 94 50 94S8 90 8 78C8 66 18 52 28 34 36 20 42 10 50 10Z",
        "cuadrito": "M28 14H72C84 14 90 20 90 32V74C90 86 84 92 72 92H28C16 92 10 86 10 74V32C10 20 16 14 28 14Z",
        "gatito": "M18 30 16 8 38 22C42 21 46 20 50 20S58 21 62 22L84 8 82 30C88 38 91 46 91 56 91 78 74 92 50 92S9 78 9 56C9 46 12 38 18 30Z",
        "fantasma": "M50 10C72 10 88 26 88 50V90L78 82 68 90 58 82 50 90 42 82 32 90 22 82 12 90V50C12 26 28 10 50 10Z",
        "nube": "M30 92C16 92 8 84 8 72 8 60 16 52 26 52 26 36 38 24 54 24 68 24 78 34 80 46 90 48 94 58 94 66 94 82 84 92 70 92Z",
    ]
    /// Los centros de sus ojos (x) y su alto (y), como la página (40.6 y 61.9; 52 − 1.5, o 60 − 1.5 en pico y nube).
    static let ojosX: [CGFloat] = [40.6, 61.9]
    static func ojosY(_ forma: String) -> CGFloat { forma == "pico" || forma == "nube" ? 58.5 : 50.5 }
    static let ojo = CGSize(width: 7.4, height: 16.8)

    /// Su silueta (una forma que no conozco es «bolita»).
    static func camino(_ forma: String) -> CGPath { leer(caminos[forma] ?? caminos["bolita"]!) }

    /// Un camino de SVG con lo que usan estas siluetas (M, L, H, V, C, S, Q, Z; absolutos, con números repetidos).
    static func leer(_ d: String) -> CGPath {
        var toks: [String] = [], num = ""
        func cerrar() { if !num.isEmpty { toks.append(num); num = "" } }
        for ch in d {
            if ch.isLetter && ch != "e" { cerrar(); toks.append(String(ch)) }
            else if ch == "-" && !num.isEmpty && !num.hasSuffix("e") { cerrar(); num = "-" }
            else if ch == " " || ch == "," { cerrar() }
            else { num.append(ch) }
        }
        cerrar()
        let p = CGMutablePath()
        var i = 0, cmd = "M", cur = CGPoint.zero, ctl: CGPoint? = nil
        func n() -> CGFloat { defer { i += 1 }; return CGFloat(Double(toks[i]) ?? 0) }
        func hayNumero() -> Bool { i < toks.count && Double(toks[i]) != nil }
        while i < toks.count {
            if !hayNumero() { cmd = toks[i]; i += 1; if cmd == "Z" || cmd == "z" { p.closeSubpath(); ctl = nil; continue } }
            guard hayNumero() else { continue }
            switch cmd {
            case "M":
                cur = CGPoint(x: n(), y: n()); p.move(to: cur); cmd = "L"; ctl = nil
            case "L":
                cur = CGPoint(x: n(), y: n()); p.addLine(to: cur); ctl = nil
            case "H":
                cur = CGPoint(x: n(), y: cur.y); p.addLine(to: cur); ctl = nil
            case "V":
                cur = CGPoint(x: cur.x, y: n()); p.addLine(to: cur); ctl = nil
            case "C":
                let c1 = CGPoint(x: n(), y: n()), c2 = CGPoint(x: n(), y: n()), e = CGPoint(x: n(), y: n())
                p.addCurve(to: e, control1: c1, control2: c2); ctl = c2; cur = e
            case "S":
                let c1 = ctl.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let c2 = CGPoint(x: n(), y: n()), e = CGPoint(x: n(), y: n())
                p.addCurve(to: e, control1: c1, control2: c2); ctl = c2; cur = e
            case "Q":
                let c = CGPoint(x: n(), y: n()), e = CGPoint(x: n(), y: n())
                p.addQuadCurve(to: e, control: c); ctl = nil; cur = e
            default:
                i += 1
            }
        }
        return p
    }
}

/// «Aprobar después» una acción del monito: la ficha guarda el pedido EXACTO y lo que se abriría (su huella). Tu clic
/// lo saca UNA vez; si lo que se abriría ya no es lo mismo, o dependía de la pantalla, ya pasó.
struct PedidoGuardado: Equatable {
    var pedido: PedidoAccion
    var huellas: [Huella]
    var agente: String
    var tono: TonoBandeja
    var guardado: Date
    /// junto5 (pedido del portero) · un borrador de correo se guarda SIN su sello: solo para, asunto y texto. Al aprobarlo
    /// después vuelve a entrar por la puerta de siempre (Trabajo.pedidoDeCorreo → Borrador.sellado), que lo arma, lo
    /// revisa y lo sella de nuevo. El pedido guardado, solo, es un mailto crudo: el portero le dice que no.
    var correo: CorreoGuardado? = nil
    /// M-5 · lo pidió el SOCIO (su clic en «Abrir» de un enlace del chat), no el agente con sus manos.
    var delSocio = false
    /// A2 · MF-4 · la base de «venía en tu mensaje» de un toque: lo que TÚ escribiste en ese turno (lo anota la app, nunca
    /// el agente). Viaja con el pedido, exacta y una sola vez, al turno propio en que la app lo rehace al aprobarlo después.
    var mensaje: String? = nil
}

struct CorreoGuardado: Equatable {
    var para: [String]
    var asunto: String
    var texto: String
    var argumentos: [String: Any] { ["para": para, "asunto": asunto, "texto": texto] }
}

struct Despues {
    enum Toma: Equatable {
        case hazlo(PedidoGuardado)
        case yaPaso(String)
        case noEsta
    }

    private var guardados: [String: PedidoGuardado] = [:]
    var cuantos: Int { guardados.count }

    /// ¿El pedido depende de lo que había en pantalla? Todo menos abrir una app, una ruta o una dirección dichas enteras.
    static func dependeDePantalla(_ p: PedidoAccion) -> Bool {
        guard p.tipoConocido == .abrir else { return true }
        if p.seleccionado || p.elemento != nil || p.texto != nil { return true }
        if let r = p.ruta, !(r.hasPrefix("/") || r.hasPrefix("~")) { return true }      // «informe.pdf» en la carpeta de enfrente
        return p.url == nil && p.app == nil && p.ruta == nil
    }

    /// → false si no se puede guardar (depende de la pantalla): esa ficha caduca.
    @discardableResult
    mutating func guardar(_ id: String, _ g: PedidoGuardado) -> Bool {
        // A2 · MF-4 · tocar depende de la pantalla, pero su huella puede traer el elemento EXACTO (app, ventana, página, rol,
        // nombre, lugar y el identificador que da el sistema): entonces se guarda; al aprobarlo se vuelve a leer y, si cambió
        // algo, ya pasó. Sin ese identificador, caduca como lo demás.
        let exacto = g.pedido.tipoConocido?.deToque == true && g.huellas.allSatisfy { !$0.ident.isEmpty && $0.pid > 0 && !$0.rol.isEmpty }
        guard !Despues.dependeDePantalla(g.pedido) || exacto, !g.huellas.isEmpty else { return false }
        var g = g
        if g.pedido.borrador || g.correo != nil {
            // el sello nunca se guarda: quedan sus tres datos, y el pedido sin marca de borrador
            guard let b = g.correo.map({ Borrador(para: $0.para, asunto: $0.asunto, texto: $0.texto) }) ?? Borrador.de(g.pedido.url ?? "") else { return false }
            g.correo = CorreoGuardado(para: b.para, asunto: b.asunto, texto: b.texto)
            g.pedido.borrador = false
        }
        guardados[id] = g
        return true
    }

    func tiene(_ id: String) -> Bool { guardados[id] != nil }

    /// Tu clic: el pedido sale UNA vez (la segunda, `noEsta`). `ahora`: lo que se abriría hoy; si cambió, ya pasó.
    mutating func tomar(_ id: String, ahora: [Huella]) -> Toma {
        guard let g = guardados.removeValue(forKey: id) else { return .noEsta }
        if let c = Huella.cambioLote(g.huellas, ahora) { return .yaPaso(c) }
        return .hazlo(g)
    }

    mutating func olvidar(_ id: String) { guardados[id] = nil }
}

/// Dónde va cada cosa, pegada al monito y siempre en el mismo lugar. Todo en coordenadas de AppKit.
///   · la ficha abierta: un globo al LADO del nido (hacia el centro de la pantalla), con su pico a la altura del monito;
///     si ahí está su burbuja abierta, al lado de la burbuja (sin taparla);
///   · las cabecitas: en columna ARRIBA del nido (abajo si el nido está arriba), centradas con él; si la burbuja está
///     ahí, arriba de la ficha.
enum LugarBandeja {
    static let hueco: CGFloat = 10
    /// Lo que el globo se mete en el alto del nido (su pico queda frente al monito, no en su piso).
    static let alzada: CGFloat = 6

    static func ficha(tam: CGSize, nido n: CGRect, lado l: Lado, ocupado: CGRect?, visible vf: CGRect) -> CGRect {
        var x = l.h == "der" ? n.minX - hueco - tam.width : n.maxX + hueco
        let y = l.v == "abajo" ? n.minY + alzada : n.maxY - alzada - tam.height
        var f = CGRect(x: x, y: y, width: tam.width, height: tam.height)
        if let o = ocupado, o.intersects(f) {
            x = l.h == "der" ? min(f.minX, o.minX - hueco - tam.width) : max(f.minX, o.maxX + hueco)
            f.origin.x = x
        }
        return dentro(f, vf)
    }

    static func cola(tam: CGSize, nido n: CGRect, lado l: Lado, ficha fi: CGRect?, ocupado: CGRect?, visible vf: CGRect) -> CGRect {
        var f = CGRect(x: n.midX - tam.width / 2, y: l.v == "abajo" ? n.maxY + hueco : n.minY - hueco - tam.height,
                       width: tam.width, height: tam.height)
        if let o = ocupado, o.intersects(f) {
            if let fi = fi {
                // la burbuja abierta arriba del nido: la columna sube por el lado de la ficha que da al nido
                f.origin.x = l.h == "der" ? fi.maxX - tam.width : fi.minX
                f.origin.y = l.v == "abajo" ? fi.maxY + hueco : fi.minY - hueco - tam.height
            } else {
                // doblada (sin ficha): las cabecitas, al lado del nido y de la burbuja, a la altura del nido
                f.origin.x = l.h == "der" ? min(n.minX, o.minX) - hueco - tam.width : max(n.maxX, o.maxX) + hueco
                f.origin.y = l.v == "abajo" ? n.minY : n.maxY - tam.height
            }
        }
        return dentro(f, vf)
    }

    static func dentro(_ r: CGRect, _ vf: CGRect) -> CGRect {
        var f = r
        f.origin.x = min(max(f.minX, vf.minX + 4), max(vf.minX + 4, vf.maxX - f.width - 4))
        f.origin.y = min(max(f.minY, vf.minY + 4), max(vf.minY + 4, vf.maxY - f.height - 4))
        return f
    }
}

/// «Puede hacer cosas en mi Mac» (E3-b): se prende UNA vez para todos tus agentes y se apaga por agente. Lo que ya
/// habías prendido agente por agente sigue valiendo para esos (y para nadie más).
struct PuedeActuar: Equatable {
    var todos = false
    var solo: Set<String> = []
    var apagados: Set<String> = []

    func puede(_ a: String) -> Bool { !a.isEmpty && !apagados.contains(a) && (todos || solo.contains(a)) }
    var alguno: Bool { todos || !solo.subtracting(apagados).isEmpty }
    /// ¿El socio lo apagó para este agente a propósito? (no se le vuelve a ofrecer la ficha de prender)
    func apagado(_ a: String) -> Bool { apagados.contains(a) }

    mutating func prender(_ a: String, paraTodos: Bool) {
        if paraTodos { todos = true }
        if !a.isEmpty { solo.insert(a); apagados.remove(a) }
    }

    mutating func apagar(_ a: String) {
        solo.remove(a)
        if todos { apagados.insert(a) }
    }

    mutating func apagarParaTodos() { todos = false; solo = []; apagados = [] }

    /// Para manos.json: los agentes a los que sus manos les ofrecen `actuar` de verdad.
    func lista(conocidos: [String]) -> [String] {
        (todos ? Set(conocidos).union(solo) : solo).subtracting(apagados).sorted()
    }

    /// De ajustes.json: {"actuar_todos": true, "agentes": {id: {"actuar": "si"|"no"}}}.
    static func deJSON(_ o: [String: Any]) -> PuedeActuar {
        var p = PuedeActuar()
        p.todos = (o["actuar_todos"] as? Bool) == true
        for (k, v) in (o["agentes"] as? [String: [String: String]]) ?? [:] where !k.isEmpty {
            if v["actuar"] == "si" { p.solo.insert(k) }
            if v["actuar"] == "no" { p.apagados.insert(k) }
        }
        return p
    }
}

/// Los ajustes chicos de la bandeja (ajustes.json). El sonido suave, APAGADO de fábrica (decisión del dueño, 22-nov).
struct AjustesBandeja: Equatable {
    var sonido = false

    static func deJSON(_ o: [String: Any]) -> AjustesBandeja {
        AjustesBandeja(sonido: (o["sonido_fichas"] as? Bool) == true)
    }
}

/// Un clic en el monito (E2-a): con algo pendiente, enseña las fichas; NUNCA para nada. Parar es su botón rojo (solo
/// mientras algo se está haciendo) y Esc Esc.
enum ClicMonito: Equatable {
    case desplegar, barra

    static func que(pendientes: Int, plegada: Bool) -> ClicMonito { pendientes > 0 && plegada ? .desplegar : .barra }
}
