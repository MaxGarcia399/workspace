// WORKSPACE · la voz del monito: dictar (hablas → texto en la caja; tú lo mandas), «hablar y mandar» (mantener ⌥ ⌘ o el
// clic en el nido y, al soltar, se lo manda a tu agente) y «Léeme las respuestas». ⌥ Espacio ya no habla: abre la barra
// para escribir (un toque; mantenerlo es lo mismo).
//
// ⌥ ⌘ (29-nov): las dos solas, mantenidas. Las ven monitores de NSEvent (global y local) de flagsChanged, keyDown y
// clics, que nunca miran qué tecla fue ni se comen nada. Con otra tecla, otro modificador o un clic, era un atajo de
// otra app: no pasa nada (o, si ya oía, se cancela sin mandar y lo oído queda en la caja). El monitor global de teclado
// pide Accesibilidad (la que la app ya usa para leer ventanas): sin ella, ⌥ ⌘ no funciona, se dice una vez en la burbuja
// y nunca sale un aviso de macOS; si lo das en Ajustes, empieza a funcionar sin reabrir la app.
//
// V5 · hablar y mandar: al soltar hay 1.5 s de «Mandando… · Esc cancela» (Esc o «Cancelar» lo dejan en la caja) y luego
// la PÁGINA lo manda por el mismo camino que Enter (WSM.mic.mandar → enviar, canal del Compañero). Esta app no manda
// nada al puente desde aquí. Con la barra cerrada no se abre: lo que dices se ve en un globito sobre el nido. El
// micrófono de la caja sigue dictando sin mandar, y el ajuste `al_soltar` («caja») vuelve a lo de antes.
//
// Quién transcribe: lo nativo de la Mac, EN la Mac (decisión V2; los números, en NOTA_VOZ.md). Nada se instala con
// Workspace y ningún audio sale de tu compu:
//   · macOS 26 o más nuevo: SpeechAnalyzer + SpeechTranscriber. Solo pide Micrófono. Si a la Mac le falta el español,
//     macOS lo baja solo (AssetInventory) y aquí se enseña su avance.
//   · macOS 14 y 15: SFSpeechRecognizer con requiresOnDeviceRecognition, solo si la Mac ya transcribe español aquí
//     mismo (supportsOnDeviceRecognition). Pide Micrófono y Reconocimiento de voz. Si no puede, se dice: nunca en línea.
// Los permisos se piden SOLO al tocar el micrófono por primera vez, después de una frase honesta en la burbuja.
// El micrófono nunca queda abierto: se apaga al soltar, al volver a tocar, al cerrar la barra y a los 120 s.
//
// Lo que decide (camino, permisos, ⌥ Espacio, ⌥ ⌘, qué se lee) vive en VozLogica.swift y se prueba suelto.
// Pruebas de punta a punta: --voz-archivo <wav> usa ese archivo EN VEZ del micrófono (nunca se abre el micrófono ni se
// pide un permiso a macOS) y --voz-caso primera|apagado|sin-espanol ensaya la primera vez. Solo por la línea de comando.
import AppKit
import AVFoundation
import Speech

/// Una transcripción en curso: recibe audio y va diciendo el texto (firme: ya no cambia; volátil: lo que va oyendo).
protocol SesionVoz: AnyObject {
    func empezar(formato: AVAudioFormat) async throws
    func dar(_ trozo: AVAudioPCMBuffer)
    /// Ya no hay más audio: termina lo pendiente y entrega el texto final.
    func terminar() async
    func cortar()
}

/// Convierte lo que da el micrófono (o el archivo) al formato que pide quien transcribe.
final class Convertidor {
    let a: AVAudioFormat
    private var conv: AVAudioConverter?
    private var de: AVAudioFormat?

    init(a: AVAudioFormat) { self.a = a }

    func pasar(_ b: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        if b.format == a { return b }
        if de != b.format { conv = AVAudioConverter(from: b.format, to: a); de = b.format }
        guard let conv = conv else { return nil }
        let cabe = AVAudioFrameCount(Double(b.frameLength) * a.sampleRate / b.format.sampleRate) + 64
        guard let o = AVAudioPCMBuffer(pcmFormat: a, frameCapacity: cabe) else { return nil }
        var dado = false
        var e: NSError?
        conv.convert(to: o, error: &e) { _, estado in
            if dado { estado.pointee = .noDataNow; return nil }
            dado = true
            estado.pointee = .haveData
            return b
        }
        return e == nil && o.frameLength > 0 ? o : nil
    }
}

/// macOS 26+: SpeechAnalyzer. En la Mac, sin el permiso de Reconocimiento de voz.
@available(macOS 26.0, *)
final class SesionAnalizador: SesionVoz, @unchecked Sendable {
    let modulo: SpeechTranscriber
    let analizador: SpeechAnalyzer
    let alTexto: @Sendable (String, String) -> Void
    private var entrada: AsyncStream<AnalyzerInput>.Continuation?
    private var conv: Convertidor?
    private var lector: Task<Void, Never>?
    private let candado = NSLock()

    init(idioma: String, alTexto: @escaping @Sendable (String, String) -> Void) {
        // «progresiva»: el texto va saliendo mientras hablas (medido: la primera palabra al segundo). Con solo
        // «volatileResults» no salía nada hasta terminar.
        modulo = SpeechTranscriber(locale: Locale(identifier: idioma), preset: .progressiveTranscription)
        analizador = SpeechAnalyzer(modules: [modulo])
        self.alTexto = alTexto
    }

    /// Si a la Mac le falta el español, macOS lo baja (una vez); `avance` va de 0 a 1. → false si no se pudo.
    func preparar(avance: @escaping @Sendable (Double) -> Void) async -> Bool {
        do {
            guard let pedido = try await AssetInventory.assetInstallationRequest(supporting: [modulo]) else { return true }
            let ojo = pedido.progress.observe(\.fractionCompleted, options: [.initial, .new]) { p, _ in avance(p.fractionCompleted) }
            defer { ojo.invalidate() }
            try await pedido.downloadAndInstall()
            return true
        } catch {
            return false
        }
    }

    func empezar(formato: AVAudioFormat) async throws {
        guard let f = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [modulo]) else {
            throw NSError(domain: "Voz", code: 1, userInfo: [NSLocalizedDescriptionKey: "sin formato de audio"])
        }
        conv = Convertidor(a: f)
        let (flujo, cont) = AsyncStream<AnalyzerInput>.makeStream()
        candado.withLock { entrada = cont }
        let modulo = self.modulo, alTexto = self.alTexto
        lector = Task {
            var firme = ""
            do {
                for try await r in modulo.results {
                    let t = String(r.text.characters)
                    if r.isFinal { firme += t; alTexto(firme, "") } else { alTexto(firme, t) }
                }
            } catch {}
        }
        try await analizador.start(inputSequence: flujo)
    }

    func dar(_ trozo: AVAudioPCMBuffer) {
        candado.lock(); defer { candado.unlock() }
        guard let e = entrada, let b = conv?.pasar(trozo) else { return }
        e.yield(AnalyzerInput(buffer: b))
    }

    func terminar() async {
        let e = candado.withLock { () -> AsyncStream<AnalyzerInput>.Continuation? in let e = entrada; entrada = nil; return e }
        e?.finish()
        try? await analizador.finalizeAndFinishThroughEndOfInput()
        await lector?.value
    }

    func cortar() {
        candado.lock(); let e = entrada; entrada = nil; candado.unlock()
        e?.finish()
        lector?.cancel()
        let a = analizador
        Task { await a.cancelAndFinishNow() }
    }
}

/// macOS 14 y 15: el reconocedor de siempre, obligado a transcribir EN la Mac.
final class SesionClasica: SesionVoz, @unchecked Sendable {
    let reconocedor: SFSpeechRecognizer?
    let alTexto: @Sendable (String, String) -> Void
    private var pedido: SFSpeechAudioBufferRecognitionRequest?
    private var tarea: SFSpeechRecognitionTask?
    private var fin: CheckedContinuation<Void, Never>?
    private let candado = NSLock()

    init(idioma: String, alTexto: @escaping @Sendable (String, String) -> Void) {
        reconocedor = SFSpeechRecognizer(locale: Locale(identifier: idioma))
        self.alTexto = alTexto
    }

    func empezar(formato: AVAudioFormat) async throws {
        guard let r = reconocedor, r.supportsOnDeviceRecognition else {
            throw NSError(domain: "Voz", code: 2, userInfo: [NSLocalizedDescriptionKey: VozLogica.sinEspanol(mayor: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)])
        }
        let p = SFSpeechAudioBufferRecognitionRequest()
        p.requiresOnDeviceRecognition = true                    // jamás a los servidores de Apple
        p.shouldReportPartialResults = true
        p.addsPunctuation = true
        candado.withLock { pedido = p }
        tarea = r.recognitionTask(with: p) { [weak self] res, error in
            guard let self = self else { return }
            if let res = res {
                let t = res.bestTranscription.formattedString
                if res.isFinal { self.alTexto(t, "") } else { self.alTexto("", t) }
            }
            if error != nil || res?.isFinal == true { self.soltar() }
        }
    }

    private func soltar() {
        candado.lock(); let f = fin; fin = nil; candado.unlock()
        f?.resume()
    }

    func dar(_ trozo: AVAudioPCMBuffer) {
        candado.lock(); defer { candado.unlock() }
        pedido?.append(trozo)
    }

    func terminar() async {
        let p = candado.withLock { () -> SFSpeechAudioBufferRecognitionRequest? in let p = pedido; pedido = nil; return p }
        guard let p = p else { return }
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            candado.withLock { fin = c }
            p.endAudio()
            DispatchQueue.global().asyncAfter(deadline: .now() + 4) { [weak self] in self?.soltar() }   // nunca colgado
        }
    }

    func cortar() {
        candado.lock(); pedido = nil; candado.unlock()
        tarea?.cancel()
        soltar()
    }
}

@MainActor
final class Voz: NSObject {
    enum Fase: String { case reposo, aviso, apagado, preparando, oyendo, escribiendo, mandando }

    unowned let monito: Monito
    private(set) var fase = Fase.reposo
    var pulsacion = VozLogica.Pulsacion()
    private var ultimaBaja: CFTimeInterval = 0
    /// ⌥ ⌘ (mantener: hablar). `teclasEmpezo`: ESTA pulsación empezó a oír (si ya había voz en curso, no la toca).
    var teclas = VozLogica.PulsacionTeclas()
    private var relojTeclas: Timer?
    private var teclasEmpezo = false
    private var monitoresTeclas: [Any] = []
    /// Sin Accesibilidad al abrir: se revisa de vez en cuando (sin preguntarle nada a macOS).
    private var esperaAccesibilidad: Timer?
    /// ⌥ ⌘ funcionan: los monitores están puestos (con el permiso de Accesibilidad).
    private(set) var teclasListas = false
    private var guardia: Timer?
    private var sesion: SesionVoz?
    private var motor: AVAudioEngine?
    private var lectorArchivo: Task<Void, Never>?
    private var desde = Date()
    private var sinBarraDesde: Date?
    private var ultimoNivel: CFTimeInterval = 0
    /// Cada dictado tiene su número: lo que llegue de uno anterior ya no se pinta.
    private var vuelta = 0
    private var mac: VozLogica.Mac?
    /// Ensayo (--voz-caso): lo que «contestaría» macOS, sin preguntarle.
    private var ensayoDado: VozLogica.Dado
    private let habla = AVSpeechSynthesizer()
    private var itemLeer: NSMenuItem?
    /// «Al soltar ⌥ ⌘, mandar lo que dije» (su palomita cambia también desde el aviso de la primera vez).
    private var itemSoltar: NSMenuItem?
    /// Ensayo (--voz-caso): el aviso de la primera vez, solo en esta corrida (no toca tu ajuste).
    private var avisoEnsayo = false
    /// --voz-caso (pruebas): primera · apagado · sin-espanol · sin-parar (el archivo se acaba y sigue «oyendo») ·
    /// guardia (con sin-parar: la barra cerrada apaga el micrófono, como de verdad) · leer · mandar | caja (el ajuste
    /// `al_soltar` de esa corrida, sin tocar el tuyo).
    nonisolated let casos: [String]

    // V5 · hablar y mandar
    /// De dónde vino esta vuelta (el micrófono de la caja, ⌥ ⌘ o el nido) y dónde se ve lo que dices.
    private(set) var origen = VozLogica.Origen.boton
    private(set) var donde = VozLogica.Donde.barra
    /// Lo que va oyendo (firme + volátil): al soltar se cuentan sus palabras.
    private var oido = ""
    /// Esta vuelta llegó al tope: no se manda (Fable · hallazgo 5).
    private var llegoAlTope = false
    /// Desde cuándo ya no tienes ⌥ ⌘ (o el botón) apretados sin que macOS avisara.
    private var soltadoDesde: Date?
    /// La ventana para arrepentirse (1.5 s).
    private var relojEnvio: Timer?
    /// Mantener el clic en el nido; `nidoEmpezo`: ESTA pulsación empezó a oír (si ya había voz en curso, no la toca).
    var nido = VozLogica.PulsacionNido()
    private var relojNido: Timer?
    private var nidoEmpezo = false
    /// Cuándo apretaste el nido (en el primer segundo, moverlo es agarrarlo: Fable · hallazgo 11).
    private var nidoDesde = Date.distantPast

    init(monito: Monito) {
        self.monito = monito
        let casos = monito.op.vozCaso.split(separator: ",").map(String.init)
        ensayoDado = casos.contains("primera") ? .sinDecidir : (casos.contains("apagado") ? .no : .si)
        self.casos = casos
        super.init()
    }

    /// ¿De pruebas? (un archivo en vez del micrófono: nunca se abre el micrófono, no se pregunta nada a macOS y no suena nada)
    var ensayo: Bool { !monito.op.vozArchivo.isEmpty }
    var idioma: String { VozLogica.idioma(preferidos: Locale.preferredLanguages) }

    // MARK: qué puede esta Mac
    private func leerMac() async -> VozLogica.Mac {
        if let m = mac { return m }
        var m = VozLogica.Mac(mayor: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
        if casos.contains("sin-espanol") { mac = m; return m }
        if #available(macOS 26.0, *), SpeechTranscriber.isAvailable {
            m.analizador = await SpeechTranscriber.supportedLocales.map { $0.identifier(.bcp47) }
        }
        if VozLogica.elegir(idioma, de: m.mayor >= 26 ? m.analizador : []) == nil {
            // el de siempre solo se consulta si hace falta (no pide nada: solo dice si transcribe en la Mac)
            m.enLaMac = Array(Set([idioma, "es-MX", "es-ES", "es-US"])).filter {
                SFSpeechRecognizer(locale: Locale(identifier: $0))?.supportsOnDeviceRecognition == true
            }
        }
        mac = m
        return m
    }

    private func dado(_ s: AVAuthorizationStatus) -> VozLogica.Dado {
        s == .authorized ? .si : (s == .notDetermined ? .sinDecidir : .no)
    }

    private var microfono: VozLogica.Dado {
        ensayo ? ensayoDado : dado(AVCaptureDevice.authorizationStatus(for: .audio))
    }

    private var reconocimiento: VozLogica.Dado {
        if ensayo { return ensayoDado }
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: return .si
        case .notDetermined: return .sinDecidir
        default: return .no
        }
    }

    // MARK: la burbuja (y la ventana del chat grande)
    /// junto5 · dónde se está dictando: en la ventana del chat grande (de ahí vino el toque, o es la que está a la vista
    /// al mantener ⌥ ⌘) o en la burbuja. Lo del dictado va SOLO a esa página; la otra se queda en reposo.
    var enVentana: Bool { donde == .ventana }
    private var grande: ChatGrande? { monito.entregas?.ventana }

    private func decir(_ codigo: String) {
        if enVentana { grande?.js(codigo) } else { monito.js(codigo) }
    }

    /// La caja donde se dicta sigue a la vista: la barra de la burbuja, o la ventana del chat grande.
    private var cajaALaVista: Bool { enVentana ? grande?.visible == true : monito.barraAbierta }

    /// Qué puede esta Mac, a las DOS páginas (cada una pinta su micrófono; la ventana lo pide al quedar lista).
    func saludar() {
        Task { [weak self] in
            guard let self = self else { return }
            let c = VozLogica.camino(await self.leerMac(), idioma: self.idioma)
            let k = VozLogica.js("app", ["camino": c.camino.nombre, "atajo": !self.monito.op.sinAtajo, "teclas": self.teclasALaMano,
                                         "idioma": c.idioma, "al_soltar": self.alSoltar.rawValue, "diseno": self.diseno.rawValue])
            self.monito.js(k)
            self.grande?.js(k)
        }
    }

    private func pintar(_ f: Fase, _ mas: [String: Any] = [:]) {
        fase = f
        var o = mas
        o["fase"] = f.rawValue
        // V5 · la página sabe si esta vuelta se ve en el globito y si se manda sola al soltar (y desde dónde)
        if donde == .globo { o["globo"] = true; o["diseno"] = diseno.rawValue }
        if VozLogica.manda(origen, alSoltar) { o["manda"] = true; o["origen"] = origen.rawValue }
        else if donde == .globo { o["manda"] = false }       // (cambiaste el ajuste a medio hablar: queda en la caja)
        decir(VozLogica.js("estado", o))
        // (la nota de «no lo mandé» cita lo que oyó: a la bitácora no va nada de lo que dijiste)
        let nota = mas["corto"] != nil ? " · (corto)" : ((mas["nota"] as? String).map { " · " + $0 } ?? "")
        monito.anotar("voz: " + f.rawValue + ((mas["frase"] as? String).map { " · " + $0 } ?? "") + nota)
    }

    func deLaBurbuja(_ d: [String: Any]) {
        switch (d["op"] as? String) ?? "" {
        case "voz_hola":
            saludar()
        case "voz_tocar":
            // en reposo, el toque decide dónde se dicta: en la página que lo pidió. El micrófono de la caja nunca manda.
            if fase == .reposo { origen = .boton; donde = monito.entregas?.origen != nil ? .ventana : .barra }
            tocar()
        case "voz_seguir": pedirPermisos()
        case "voz_no_mandar":
            noMandar()                                  // V5 · «Cancelar» en la ventana para arrepentirse
        case "voz_al_soltar":
            dictarSinMandar()                           // el enlace del aviso de la primera vez (Fable · hallazgo 8)
        case "voz_no", "voz_cancelar":
            // M-4: el aviso de la Mac cierra la barra; ese «cancelar» no es del socio
            guard VozLogica.atiendeCancelar((d["op"] as? String) ?? "", pidiendoPermiso: pidiendoPermiso) else { monito.anotar("voz: (la Mac pregunta: no se cancela)"); return }
            cancelar()
        case "voz_ajustes":
            // tu clic en «Abrir Ajustes» (nunca solo; en un ensayo no se abre nada)
            let k = microfono == .no ? "Privacy_Microphone" : "Privacy_SpeechRecognition"
            if !ensayo, let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(k)") { NSWorkspace.shared.open(u) }
            monito.anotar("voz: ajustes " + k)
            pintar(.reposo)
        default: break
        }
    }

    /// El micrófono de la caja: empieza; si ya oye, termina.
    func tocar() {
        switch fase {
        case .oyendo: parar()
        case .aviso, .apagado, .preparando: cancelar()
        case .escribiendo: break
        case .mandando: noMandar()                      // tocar el micrófono mientras «Mandando…»: te arrepentiste
        case .reposo: empezar()
        }
    }

    /// M-4 · entre «empieza» y «ya oye» (o «no se pudo»): un «parar» que llegue aquí se recuerda.
    private var arrancando = false
    /// M-4 · la Mac está preguntando por el micrófono (su aviso le quita el foco a la barra).
    private var pidiendoPermiso = false

    func empezar() {
        guard fase == .reposo else { return }
        callar()
        vuelta += 1
        let v = vuelta
        arrancando = true
        pendienteDeParar = false
        oido = ""
        llegoAlTope = false
        soltadoDesde = nil
        Task { [weak self] in
            guard let self = self else { return }
            let c = VozLogica.camino(await self.leerMac(), idioma: self.idioma)
            guard v == self.vuelta, self.fase == .reposo else { return }
            if case .ninguno(let motivo) = c.camino { self.arrancando = false; self.pintar(.reposo, ["nota": motivo]); return }
            switch VozLogica.paso(c.camino, microfono: self.microfono, reconocimiento: self.reconocimiento) {
            case .avisar(let frase): self.arrancando = false; self.pendienteDeParar = false; self.aLaBarra(); self.pintar(.aviso, ["frase": frase])
            case .apagado(let frase): self.arrancando = false; self.pendienteDeParar = false; self.aLaBarra(); self.pintar(.apagado, ["frase": frase])
            case .seguir:
                await self.oir(c.camino, c.idioma, v)
                if v == self.vuelta { self.arrancando = false }
            }
        }
    }

    /// V5 · el globito no tiene botones: la frase de la primera vez (o «está apagado») va en la barra, que se abre. Lo
    /// que siga ya no es «mantener»: decides en la tarjeta y terminas tocando el micrófono (no se manda solo).
    private func aLaBarra() {
        guard donde == .globo else { return }
        donde = .barra
        origen = .boton
        if !monito.barraAbierta { monito.abrirBarra() }
    }

    /// «Seguir» en la frase de la primera vez: ahora sí, el aviso de macOS (uno; dos en el camino de siempre).
    private func pedirPermisos() {
        guard fase == .aviso else { return }
        let v = vuelta
        // V5: tras el permiso empieza a oír sin la tecla apretada: esa vuelta la terminas tú con el micrófono (no se manda)
        origen = .boton
        // M-4: desde aquí y hasta que vuelva a oír, lo que cierre la barra es el aviso de la Mac, no el socio
        pidiendoPermiso = true
        Task { [weak self] in
            guard let self = self else { return }
            defer { self.pidiendoPermiso = false }
            if self.ensayo {
                // (--voz-caso aviso-mac: como si el aviso de la Mac estuviera a la vista un rato, quitándole el foco a la barra)
                if self.casos.contains("aviso-mac") { try? await Task.sleep(nanoseconds: 900_000_000) }
                self.ensayoDado = .si
                self.monito.anotar("voz: (ensayo) aquí macOS pediría el Micrófono")
            } else {
                if self.microfono == .sinDecidir { _ = await AVCaptureDevice.requestAccess(for: .audio) }
                let c = VozLogica.camino(await self.leerMac(), idioma: self.idioma).camino
                if c == .clasico, self.microfono == .si, self.reconocimiento == .sinDecidir {
                    _ = await withCheckedContinuation { (k: CheckedContinuation<Bool, Never>) in
                        SFSpeechRecognizer.requestAuthorization { k.resume(returning: $0 == .authorized) }
                    }
                }
            }
            guard v == self.vuelta else { return }
            // el aviso de macOS se lleva el teclado y la barra se cierra sola: se vuelve a abrir, con tu texto
            if !self.enVentana, !self.monito.barraAbierta { self.monito.abrirBarra() }
            self.fase = .reposo
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard v == self.vuelta, self.fase == .reposo else { return }
            let c = VozLogica.camino(await self.leerMac(), idioma: self.idioma)
            switch VozLogica.paso(c.camino, microfono: self.microfono, reconocimiento: self.reconocimiento) {
            case .seguir: await self.oir(c.camino, c.idioma, v)
            case .apagado(let frase): self.pintar(.apagado, ["frase": frase])
            case .avisar: self.pintar(.reposo)                  // cerraste el aviso sin decidir: otra vez será
            }
        }
    }

    // MARK: oír
    private func oir(_ camino: VozLogica.Camino, _ idioma: String, _ v: Int) async {
        let alTexto: @Sendable (String, String) -> Void = { [weak self] firme, volatil in
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self = self, v == self.vuelta, self.fase == .oyendo || self.fase == .escribiendo else { return }
                self.oido = firme + volatil
                self.decir(VozLogica.js("dictado", ["firme": firme, "volatil": volatil]))
            } }
        }
        var s: SesionVoz
        if camino == .analizador, #available(macOS 26.0, *) {
            let a = SesionAnalizador(idioma: idioma, alTexto: alTexto)
            pintar(.preparando, ["avance": -1])
            let listo = await a.preparar { [weak self] f in
                DispatchQueue.main.async { MainActor.assumeIsolated {
                    guard let self = self, v == self.vuelta, self.fase == .preparando else { return }
                    self.decir(VozLogica.js("estado", ["fase": "preparando", "avance": f]))
                } }
            }
            guard v == vuelta, fase == .preparando else { return }
            if !listo { pintar(.reposo, ["nota": "No pude preparar el español de la Mac para dictar. Revisa tu conexión y vuelve a tocar el micrófono."]); return }
            s = a
        } else {
            s = SesionClasica(idioma: idioma, alTexto: alTexto)
        }
        do {
            let formato = try abrirFuente(s, v)
            try await s.empezar(formato: formato)
        } catch {
            cerrarFuente()
            s.cortar()
            if v == vuelta { pintar(.reposo, ["nota": "No pude empezar a oír: \(error.localizedDescription)"]) }
            return
        }
        guard v == vuelta else { cerrarFuente(); s.cortar(); return }
        sesion = s
        desde = Date()
        sinBarraDesde = nil
        var o: [String: Any] = ["tope": Int(VozLogica.tope)]
        // Fable · hallazgo 8: la primera vez que mantener (⌥ ⌘ o el nido) va a mandar, una sola vez, lo dice (con su enlace)
        if VozLogica.avisarAlSoltar(origen, alSoltar, visto: avisoSoltarVisto, sinTexto: donde == .globo && diseno == .v0) {
            o["aviso_soltar"] = VozLogica.avisoSoltar
            o["aviso_enlace"] = VozLogica.avisoSoltarEnlace
            avisoSoltarVisto = true
        }
        pintar(.oyendo, o)
        guardia?.invalidate()
        guardia = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.vigilar() }
        }
        arrancando = false
        if pendienteDeParar { pendienteDeParar = false; parar() }
    }

    /// Soltaste ⌥ ⌘ (o el clic) antes de que empezara a oír (preparando): en cuanto empiece, termina.
    private var pendienteDeParar = false

    /// El micrófono nunca se queda abierto: a los 120 s, si la caja donde se dicta lleva cerrada un segundo o (V5) si
    /// ya no tienes ⌥ ⌘ o el botón apretados y macOS no avisó que soltaste (eso cuenta como soltar).
    private func vigilar() {
        guard fase == .oyendo else { return }
        if Date().timeIntervalSince(desde) >= VozLogica.tope { alTope(); return }
        if ensayo && !casos.contains("guardia") { return }      // las pruebas dictan con la barra cerrada (no toman tu teclado)
        let apretado = origen == .nido ? PruebaRaton.apretado : origen == .atajo ? NSEvent.modifierFlags.contains([.option, .command]) : true
        switch VozLogica.vigia(origen: origen, donde: donde, cajaALaVista: cajaALaVista, sigueApretado: apretado) {
        case .bien:
            sinBarraDesde = nil
            soltadoDesde = nil
        case .soltado:
            sinBarraDesde = nil
            if let t = soltadoDesde {
                if Date().timeIntervalSince(t) >= VozLogica.graciaSoltar { soltadoDesde = nil; soltoSinAviso() }
            } else { soltadoDesde = Date() }
        case .sinCaja:
            soltadoDesde = nil
            if let t = sinBarraDesde {
                if Date().timeIntervalSince(t) >= VozLogica.graciaSinBarra { cancelar() }
            } else { sinBarraDesde = Date() }
        }
    }

    /// Fable · hallazgo 5 · llegó al tope (120 s) con la tecla o el botón todavía abajo (una tecla atorada, algo encima
    /// del teclado, gente hablando): NO se manda. Termina como el micrófono de la caja: lo oído se queda en la caja y una
    /// línea lo dice (VozLogica.notaTope).
    private func alTope() {
        monito.anotar("voz: llegó al tope de \(Int(VozLogica.tope)) s (no se manda)")
        llegoAlTope = true
        parar()
    }

    /// macOS no avisó que soltaste la tecla o el botón: es lo mismo que soltar (y el atajo o el nido no se quedan atorados).
    private func soltoSinAviso() {
        monito.anotar("voz: soltaste sin aviso (\(origen.rawValue))")
        if origen == .nido {
            relojNido?.invalidate()
            nido = VozLogica.PulsacionNido()
            monito.toque = nil
        } else {
            relojTeclas?.invalidate()
            teclas = VozLogica.PulsacionTeclas()
            teclasEmpezo = false
        }
        parar()
    }

    /// Abre el micrófono (o, en pruebas, el archivo) y manda cada trozo a la sesión. → el formato de lo que da.
    private func abrirFuente(_ s: SesionVoz, _ v: Int) throws -> AVAudioFormat {
        let alNivel: @Sendable (Double) -> Void = { [weak self] n in
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self = self, v == self.vuelta, self.fase == .oyendo else { return }
                let ahora = CACurrentMediaTime()
                if ahora - self.ultimoNivel < 0.06 { return }
                self.ultimoNivel = ahora
                self.decir("typeof WSMVoz!=='undefined'&&WSMVoz.nivel(\(String(format: "%.2f", n)))")
            } }
        }
        let trozo: @Sendable (AVAudioPCMBuffer) -> Void = { b in
            s.dar(b)
            if let c = b.floatChannelData { alNivel(VozLogica.nivel(UnsafeBufferPointer(start: c[0], count: Int(b.frameLength)))) }
        }
        if ensayo {
            let archivo = try AVAudioFile(forReading: URL(fileURLWithPath: monito.op.vozArchivo))
            let f = archivo.processingFormat
            lectorArchivo = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 300_000_000)
                while !Task.isCancelled, archivo.framePosition < archivo.length,
                      let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: 4096), (try? archivo.read(into: b)) != nil, b.frameLength > 0 {
                    trozo(b)
                    try? await Task.sleep(nanoseconds: UInt64(Double(b.frameLength) / f.sampleRate * 1_000_000_000))   // al paso de hablar
                }
                // «sin-parar»: como un micrófono abierto en un cuarto callado (sigue llegando silencio)
                while !Task.isCancelled, self?.casos.contains("sin-parar") == true,
                      let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: 4096) {
                    b.frameLength = 4096
                    trozo(b)
                    try? await Task.sleep(nanoseconds: UInt64(4096 / f.sampleRate * 1_000_000_000))
                }
                if Task.isCancelled { return }
                await MainActor.run { if let self = self, v == self.vuelta, self.fase == .oyendo, !self.casos.contains("sin-parar") { self.parar() } }
            }
            return f
        }
        let m = AVAudioEngine()
        let entrada = m.inputNode
        let f = entrada.outputFormat(forBus: 0)
        if f.sampleRate <= 0 || f.channelCount == 0 {
            throw NSError(domain: "Voz", code: 3, userInfo: [NSLocalizedDescriptionKey: "no encuentro un micrófono en esta Mac"])
        }
        entrada.installTap(onBus: 0, bufferSize: 2048, format: f) { b, _ in trozo(b) }
        m.prepare()
        do { try m.start() } catch { entrada.removeTap(onBus: 0); throw error }
        motor = m
        return f
    }

    private func cerrarFuente() {
        lectorArchivo?.cancel()
        lectorArchivo = nil
        if let m = motor {
            m.inputNode.removeTap(onBus: 0)
            m.stop()
        }
        motor = nil
        guardia?.invalidate()
        guardia = nil
    }

    /// Dejar de oír: el micrófono se apaga YA; lo que faltaba de escribirse termina de caer (en la caja o el globito). Si
    /// esta vuelta se manda sola (V5), luego viene la ventana para arrepentirse; si no, queda en la caja.
    func parar() {
        // M-4: si todavía está arrancando (aunque siga «en reposo»), se recuerda: en cuanto empiece a oír, termina
        switch VozLogica.alParar(fase: fase.rawValue, arrancando: arrancando) {
        case .recordar: pendienteDeParar = true; return
        case .nada: pendienteDeParar = false; return
        case .terminar: break
        }
        guard fase == .oyendo, let s = sesion else { return }
        cerrarFuente()
        sesion = nil
        let v = vuelta
        pintar(.escribiendo)
        Task { [weak self] in
            await s.terminar()
            try? await Task.sleep(nanoseconds: 80_000_000)      // el último texto llega por la cola principal
            guard let self = self, v == self.vuelta else { return }
            self.terminado(v)
        }
    }

    // MARK: V5 · al soltar: mandar (con 1.5 s para arrepentirte)
    /// Terminó de escribirse: a la caja (lo de antes), «no mandé nada» (menos de 2 palabras) o a mandar.
    private func terminado(_ v: Int) {
        let tope = llegoAlTope
        llegoAlTope = false
        switch VozLogica.alTerminar(oido, origen: origen, ajuste: alSoltar, tope: tope) {
        case .caja:
            pintar(.reposo, tope ? ["listo": true, "nota": VozLogica.notaTope, "al_tope": true] : ["listo": true])
            // con la barra cerrada (el globito), lo oído cae en la caja: que se vea, con la barra abierta
            if donde == .globo, !monito.barraAbierta { monito.abrirBarra() }
        case .corto(let nota):
            monito.anotar("voz: no se mandó (\(VozLogica.palabras(oido)) palabras)")
            pintar(.reposo, ["listo": true, "nota": nota, "corto": true])
        case .mandar:
            arrepentirse(v)
        }
    }

    /// «Mandando… · Esc cancela» durante 1.5 s; la barra no se abre. Lo que tienes enfrente ya se tomó al empezar a oír
    /// (ponerEnfrente) y se ve en el globo: no se vuelve a tomar aquí (viaja lo que viste, o nada).
    private func arrepentirse(_ v: Int) {
        pintar(.mandando, ["espera": VozLogica.arrepentirse])
        tomarEsc()
        relojEnvio?.invalidate()
        relojEnvio = Timer.scheduledTimer(withTimeInterval: VozLogica.arrepentirse, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.mandarYa(v) }
        }
    }

    /// Se acabó la ventana: la página lo manda por el camino de Enter (esta app no manda nada desde aquí).
    private func mandarYa(_ v: Int) {
        relojEnvio = nil
        soltarEsc()
        guard v == vuelta, fase == .mandando else { return }
        monito.anotar("voz: a mandar (\(VozLogica.palabras(oido)) palabras)")
        pintar(.reposo, ["mandar": true])
    }

    /// Esc o «Cancelar» (o tocar el micrófono) en la ventana para arrepentirse: no sale nada y lo dicho queda en la
    /// caja, a la vista (con el globito, la barra se abre con tu texto).
    func noMandar() {
        guard fase == .mandando else { return }
        relojEnvio?.invalidate()
        relojEnvio = nil
        soltarEsc()
        vuelta += 1
        let enGlobo = donde == .globo
        pintar(.reposo, ["cancelado": true])
        monito.anotar("voz: no se mandó (te arrepentiste)")
        if enGlobo, !monito.barraAbierta { monito.abrirBarra() }
    }

    /// ⌥ ⌘ con otra tecla, otro modificador o un clic a media voz: era un atajo de otra app, no hablar. El micrófono se
    /// apaga YA y no sale nada; lo que ya oyó queda en la caja (y su pastilla «Quedó en la caja, sin mandar»). La barra
    /// NO se abre (30-nov: el chat se abre solo cuando tú lo abres; ese atajo era de otra app).
    private func noEraHablar() {
        monito.anotar("voz: ⌥ ⌘ con otra tecla o un clic (no se manda)")
        vuelta += 1
        pendienteDeParar = false
        arrancando = false
        cerrarFuente()
        sesion?.cortar()
        sesion = nil
        if fase != .reposo { pintar(.reposo, ["cancelado": true]) }
    }

    /// El Esc de la ventana para arrepentirse: el mismo atajo global de los frenos (se consume solo esos 1.5 s; tus apps
    /// lo recuperan al acabar). En pruebas no se toma el Esc de nadie.
    private func tomarEsc() {
        guard !ensayo, !monito.op.fantasma, let e = monito.actuar?.esc else { return }
        e.alUno = { [weak self] in
            guard let self = self, self.fase == .mandando else { return false }
            self.noMandar()
            return true
        }
        if !e.tomar("voz") { monito.anotar("voz: no pude tomar el Esc (queda «Cancelar»)") }
    }

    private func soltarEsc() {
        guard let e = monito.actuar?.esc else { return }
        e.alUno = nil
        e.dejar("voz")
    }

    /// El ajuste `voz_diseno` (de fábrica S4; V0 para compararlo, en el menú). Con --voz-caso s4|v0, el de la corrida.
    var diseno: VozLogica.Diseno {
        get {
            if casos.contains("v0") { return .v0 }
            if casos.contains("s4") { return .s4 }
            return VozLogica.Diseno.de(UserDefaults.standard.string(forKey: "voz_diseno"))
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "voz_diseno") }
    }

    /// El ajuste `al_soltar` (de fábrica «mandar»; en el menú de Compañero). Con --voz-caso caja|mandar, el de la corrida.
    var alSoltar: VozLogica.AlSoltar {
        get {
            if casos.contains("caja") { return .caja }
            if casos.contains("mandar") { return .mandar }
            return VozLogica.AlSoltar.de(UserDefaults.standard.string(forKey: "al_soltar"))
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "al_soltar") }
    }

    /// Cortar sin esperar (cerraste la barra, «Ahora no», se cierra la app): el micrófono se apaga y no cae más texto.
    func cancelar() {
        vuelta += 1
        pendienteDeParar = false
        arrancando = false
        relojEnvio?.invalidate()                         // V5: lo que iba a mandarse ya no sale (la página lo deja en la caja)
        relojEnvio = nil
        soltarEsc()
        cerrarFuente()
        sesion?.cortar()
        sesion = nil
        if fase != .reposo { pintar(.reposo) }
    }

    // MARK: ⌥ Espacio (la barra, para escribir: un toque la abre o la cierra; mantenerlo es lo mismo)
    func atajoBaja() {
        monito.traerBolita(por: "⌥ Espacio")            // C3: escondida, ⌥ Espacio la vuelve a mostrar (y lo escribe)
        let ahora = CACurrentMediaTime()
        let hace = ahora - ultimaBaja
        ultimaBaja = ahora
        // (con algo en vuelo, el toque es el pánico: lo decide alternarBarra)
        if pulsacion.baja(desdeLaAnterior: hace).contains(.alternar) { monito.alternarBarra() }
    }

    func atajoSube() {
        _ = pulsacion.sube()
    }

    // MARK: ⌥ ⌘ (mantener las dos solas: hablar; lo que decide es VozLogica.PulsacionTeclas)
    /// Esta copia escucha ⌥ ⌘: no una segunda copia sin atajos ni una de pruebas (esas nunca miran tu teclado).
    var teclasPosibles: Bool { !monito.op.sinAtajo && !monito.op.fantasma && monito.op.guion.isEmpty && !ensayo }

    /// Lo que la página promete («suelta ⌥ ⌘»): que funcionan (o, en pruebas con --guion, que se mantienen de mentira).
    var teclasALaMano: Bool { teclasListas || !monito.op.guion.isEmpty }

    /// Al empezar a oír, otra vez: si quitaste la Accesibilidad con la app abierta, ya no veo las otras teclas ni los
    /// clics de otras apps, y ⌥ ⌘ estorbaría a sus atajos.
    private var teclasPermitidas: Bool { !monito.op.guion.isEmpty || Permiso.accesibilidad.concedido }

    /// Al arrancar: con Accesibilidad, los monitores; sin ella, ⌥ ⌘ no funciona (lo demás sí) y se revisa cada 3 s sin
    /// preguntarle nada a macOS: si lo das en Ajustes, empieza a funcionar sin reabrir la app.
    func armarTeclas() {
        guard teclasPosibles else { return }
        if Permiso.accesibilidad.concedido { ponerMonitores(); return }
        monito.anotar("voz: ⌥ ⌘ sin Accesibilidad (no funciona hasta que lo des)")
        esperaAccesibilidad = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self = self else { t.invalidate(); return }
                guard Permiso.accesibilidad.concedido else { return }
                t.invalidate()
                self.esperaAccesibilidad = nil
                self.ponerMonitores()
                self.saludar()                          // las dos páginas: ya pueden decir «suelta ⌥ ⌘»
            }
        }
    }

    /// Global (las otras apps) y local (esta, con la barra a la vista). Solo miran; nunca se comen un evento.
    private func ponerMonitores() {
        guard monitoresTeclas.isEmpty else { return }
        let tipos: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let global = NSEvent.addGlobalMonitorForEvents(matching: tipos) { [weak self] e in
            nonisolated(unsafe) let ev = e                    // llega en el hilo principal (AppKit)
            MainActor.assumeIsolated { self?.evento(ev) }
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: tipos) { [weak self] e in
            nonisolated(unsafe) let ev = e
            MainActor.assumeIsolated { self?.evento(ev) }
            return e
        }
        monitoresTeclas = [global, local].compactMap { $0 }
        teclasListas = !monitoresTeclas.isEmpty
        monito.anotar("voz: ⌥ ⌘ listas")
    }

    /// De los modificadores, cuáles; de las otras teclas y los clics, solo que hubo uno (nunca cuál).
    private func evento(_ e: NSEvent) {
        if e.type == .flagsChanged {
            hacerTeclas(teclas.modificadores(VozLogica.Modificadores(raw: e.modifierFlags.rawValue),
                                             enVuelo: monito.actuar?.enVuelo == true))
        } else {
            hacerTeclas(teclas.otra())
        }
    }

    private func hacerTeclas(_ acciones: [VozLogica.Accion]) {
        for a in acciones {
            switch a {
            case .armarReloj:
                relojTeclas?.invalidate()
                relojTeclas = Timer.scheduledTimer(withTimeInterval: VozLogica.mantener, repeats: false) { [weak self] _ in
                    MainActor.assumeIsolated { guard let self = self else { return }; self.hacerTeclas(self.teclas.vence()) }
                }
            case .quitarReloj:
                relojTeclas?.invalidate()
                relojTeclas = nil
            case .empezar:
                relojTeclas = nil
                guard fase == .reposo, teclasPermitidas else { return }   // ya hay voz en curso: ⌥ ⌘ no la tocan
                teclasEmpezo = true
                monito.traerBolita(por: "⌥ ⌘")          // escondida, se vuelve a ver (su globo sale de ahí)
                // con el chat grande a la vista se dicta ahí (su caja); si no, en la barra de la burbuja o (V5, «mandar»
                // con la barra cerrada) en el globito sobre el nido, sin abrirla
                prepararVuelta(.atajo)
                if donde == .barra, !monito.barraAbierta { monito.abrirBarra() }
                empezar()
            case .parar:
                if teclasEmpezo, origen == .atajo { parar() }
                teclasEmpezo = false
            case .cancelar:
                if teclasEmpezo, origen == .atajo { noEraHablar() }
                teclasEmpezo = false
            case .alternar:
                break
            }
        }
    }

    /// Pruebas (--guion): ⌥ ⌘ de mentira («abajo», «arriba») u otra tecla («otra»), por el mismo camino que las de verdad.
    func teclasDeGuion(_ que: String) {
        guard !monito.op.guion.isEmpty else { return }
        switch que {
        case "abajo":
            hacerTeclas(teclas.modificadores(VozLogica.Modificadores(opcion: true, comando: true), enVuelo: monito.actuar?.enVuelo == true))
        case "arriba": hacerTeclas(teclas.modificadores(VozLogica.Modificadores(), enVuelo: false))
        default: hacerTeclas(teclas.otra())
        }
    }

    /// V5 · una vuelta de «mantener»: de dónde vino y dónde se ve.
    private func prepararVuelta(_ o: VozLogica.Origen) {
        origen = o
        donde = VozLogica.donde(o, ajuste: alSoltar, barraAbierta: monito.barraAbierta, grandeVisible: grande?.visible == true)
        if donde == .globo { ponerEnfrente() }
    }

    /// Fable · hallazgo 6 · con la barra cerrada, lo que tienes enfrente (la app, su ventana, su dirección, tu selección)
    /// se toma AL EMPEZAR a oír y el globo lo enseña como chip con su ✕, para quitarlo antes de soltar: la misma regla
    /// que al escribir. La página solo lo manda si el chip estuvo a la vista (si no, va con sin_contexto). Apagado en el
    /// menú («Decirle a mi agente qué tengo enfrente»), no hay chip ni viaja nada.
    private func ponerEnfrente() {
        monito.tomarFoto()
        decir("typeof WSM!=='undefined'&&WSM.contexto&&WSM.contexto(\(monito.contextoParaBurbuja() ?? "null"))")
    }

    // MARK: V5 · mantener el clic en el nido (hablar con el mouse; Monito.raton toma el ratón del nido)
    /// Apretaste el nido: todavía no se sabe si es un clic, un arrastre o hablar.
    func nidoBaja() {
        hacerTeclas(teclas.otra())                      // ⌥ ⌘ y un clic en el Compañero: no son las dos solas
        nidoEmpezo = false
        nidoDesde = Date()
        hacerNido(nido.baja(enVuelo: monito.actuar?.enVuelo == true))
    }

    /// Lo moviste más que el umbral. → true: es un arrastre (Monito lo mueve); false: estás hablando (se queda quieto).
    func nidoArrastra() -> Bool {
        let r = nido.arrastra(oido: nidoEmpezo && VozLogica.palabras(oido) > 0, desde: Date().timeIntervalSince(nidoDesde))
        hacerNido(r.acciones)
        return r.arrastre
    }

    /// Soltaste el botón. → true: era hablar (no es un clic).
    func nidoSube() -> Bool {
        let era = nido.dictando
        hacerNido(nido.sube())
        return era
    }

    private func hacerNido(_ acciones: [VozLogica.Accion]) {
        for a in acciones {
            switch a {
            case .armarReloj:
                relojNido?.invalidate()
                relojNido = Timer.scheduledTimer(withTimeInterval: VozLogica.mantener, repeats: false) { [weak self] _ in
                    MainActor.assumeIsolated { guard let self = self else { return }; self.hacerNido(self.nido.vence()) }
                }
            case .quitarReloj:
                relojNido?.invalidate()
                relojNido = nil
            case .empezar:
                relojNido = nil
                guard fase == .reposo else { return }   // ya hay algo de voz en curso: mantener el nido no lo toca
                nidoEmpezo = true
                prepararVuelta(.nido)
                if donde == .barra, !monito.barraAbierta { monito.abrirBarra() }
                empezar()
            case .parar:
                if nidoEmpezo, origen == .nido { parar() }
                nidoEmpezo = false
            case .cancelar:
                if nidoEmpezo, origen == .nido { cancelar() }
                nidoEmpezo = false
            case .alternar:
                break
            }
        }
    }

    // MARK: «Léeme las respuestas» (V3-b: apagado de fábrica; la voz de la Mac)
    var leer: Bool {
        get { UserDefaults.standard.bool(forKey: "leerRespuestas") }
        set { UserDefaults.standard.set(newValue, forKey: "leerRespuestas") }
    }

    func agregarAlMenu(_ m: NSMenu) {
        let it = NSMenuItem(title: "Léeme las respuestas", action: #selector(menuLeer(_:)), keyEquivalent: "")
        it.target = self
        it.state = leer ? .on : .off
        it.toolTip = "Tu agente te lee su respuesta con la voz de tu Mac. Se calla si tocas el micrófono o lo apagas aquí."
        m.addItem(it)
        itemLeer = it
        // V5 · el ajuste `al_soltar` (de fábrica, prendido: «mandar»)
        let s = NSMenuItem(title: "Al soltar ⌥ ⌘, mandar lo que dije", action: #selector(menuAlSoltar(_:)), keyEquivalent: "")
        s.target = self
        s.state = alSoltar == .mandar ? .on : .off
        s.toolTip = "Mantén ⌥ ⌘ (o el clic en tu Compañero) y habla: al soltar se lo mando a tu agente, con 1.5 s para "
            + "cancelar con Esc. Apagado: lo que dices cae en la caja y tú lo mandas. El micrófono de la caja nunca manda. "
            + "⌥ ⌘ necesita el permiso de Accesibilidad; ⌥ Espacio abre la barra para escribir."
        m.addItem(s)
        itemSoltar = s
        // el diseño V0 (sin texto), para compararlo con el S4 de fábrica
        let d = NSMenuItem(title: "Al hablar, sin texto (solo te escucha)", action: #selector(menuDiseno(_:)), keyEquivalent: "")
        d.target = self
        d.state = diseno == .v0 ? .on : .off
        d.toolTip = "Mientras le hablas con la barra cerrada no ves lo que dices: solo tu Compañero te escucha, con el nivel de tu voz. "
            + "Apagado (de fábrica): un globo junto a tu Compañero con lo que vas diciendo."
        m.addItem(d)
    }

    @objc func menuDiseno(_ item: NSMenuItem) {
        diseno = diseno == .v0 ? .s4 : .v0
        item.state = diseno == .v0 ? .on : .off
        monito.anotar("voz: diseño → " + diseno.rawValue)
        saludar()
    }

    /// Ya lo viste (el aviso de la primera vez que mantener ⌥ ⌘ o el clic manda). En un ensayo (--voz-caso), solo en esta corrida.
    var avisoSoltarVisto: Bool {
        get { ensayo ? avisoEnsayo : UserDefaults.standard.bool(forKey: VozLogica.claveAvisoSoltar) }
        set { if ensayo { avisoEnsayo = newValue } else { UserDefaults.standard.set(newValue, forKey: VozLogica.claveAvisoSoltar) } }
    }

    /// Ya lo viste (sin Accesibilidad, ⌥ ⌘ no funciona: se dice una vez). Se recuerda en esta Mac.
    var avisoTeclasVisto: Bool {
        get { UserDefaults.standard.bool(forKey: VozLogica.claveAvisoTeclas) }
        set { UserDefaults.standard.set(newValue, forKey: VozLogica.claveAvisoTeclas) }
    }

    /// Abriste la barra: si ⌥ ⌘ no funciona por falta de Accesibilidad, la burbuja lo dice UNA vez, junto a la caja (sin
    /// un aviso de macOS: dónde se prende y qué sí sirve mientras).
    func alAbrirBarra() {
        guard fase == .reposo,
              VozLogica.avisarSinAccesibilidad(posibles: teclasPosibles, listas: teclasListas, visto: avisoTeclasVisto) else { return }
        avisoTeclasVisto = true
        origen = .boton                                 // (en reposo: la siguiente vuelta decide de nuevo los dos)
        donde = .barra                                  // en la burbuja, junto a su caja
        pintar(.reposo, ["nota": VozLogica.sinAccesibilidad])
    }

    /// «Cambiar el ajuste» del aviso: al soltar ⌥ ⌘ (o el clic), lo dicho cae en la caja (lo mismo que el renglón del menú).
    /// Si estabas hablando, esta vuelta tampoco se manda (con «caja», alTerminar la deja en la caja); si ya iba
    /// «Mandando…», no sale.
    func dictarSinMandar() {
        if alSoltar != .caja {
            alSoltar = .caja
            itemSoltar?.state = .off
            monito.anotar("voz: al soltar → caja (desde el aviso)")
            saludar()
        }
        if fase == .mandando { noMandar() }
        else if fase == .oyendo || fase == .escribiendo { pintar(fase) }      // la página: ya no «Suelta para mandar»
    }

    @objc func menuAlSoltar(_ item: NSMenuItem) {
        alSoltar = alSoltar == .mandar ? .caja : .mandar
        item.state = alSoltar == .mandar ? .on : .off
        monito.anotar("voz: al soltar → " + alSoltar.rawValue)
        saludar()                                      // las dos páginas: el pie dice lo que va a pasar
    }

    @objc func menuLeer(_ item: NSMenuItem) {
        leer.toggle()
        item.state = leer ? .on : .off
        if !leer { callar() }
    }

    func callar() {
        if habla.isSpeaking { habla.stopSpeaking(at: .immediate) }
    }

    /// Cada línea del puente pasa por aquí: la respuesta final de un turno se lee (si lo prendiste).
    func observar(_ linea: String) {
        guard leer || casos.contains("leer"), let t = VozLogica.respuesta(linea) else { return }
        let texto = VozLogica.paraLeer(t)
        if texto.isEmpty || fase == .oyendo { return }
        if ensayo || monito.op.fantasma { monito.anotar("voz: leería \(texto.count) letras · \(texto.prefix(80))"); return }    // las pruebas no suenan
        callar()
        let u = AVSpeechUtterance(string: texto)
        u.voice = AVSpeechSynthesisVoice(language: idioma) ?? AVSpeechSynthesisVoice(language: "es-MX")
        habla.speak(u)
    }
}
