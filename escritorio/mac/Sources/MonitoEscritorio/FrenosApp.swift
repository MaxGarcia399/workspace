// Los frenos (A0): pánico y la banda «en vivo».
//   · Pánico: Esc Esc, ⌥ Espacio o un clic en el monito paran TODO lo que está en vuelo (la tarjeta abierta, lo que se
//     estaba haciendo, la banda). Esc va como atajo global de Carbon (RegisterEventHotKey: no pide Monitoreo de
//     entrada) y SOLO mientras hace algo (o con la banda en vivo); con una tarjeta esperando y el resto del tiempo, tus
//     apps tienen su Esc.
//   · La banda «en vivo» es del modo «con tu cursor» (A4, apagado de fábrica: «Puede tomar mi mouse: nunca»): arriba
//     dice «<agente> está usando tu mouse · paso 3 de 6 · 0:14 · Parar», con los bordes de la pantalla en su color y
//     una cuenta regresiva de 3 s antes de empezar; si mueves el mouse, se pausa. En A0 no mueve nada (no hay mano):
//     es la interfaz y el freno, listos para cuando exista.
//   · A2 (los dos modos): Esc Esc se CONSUME (atajo de Carbon: la tecla no llega a la app de abajo) y lo toman la mano
//     y el fantasma por separado (Tomas: se suelta cuando ya nadie lo necesita); «tu mouse encima» con margen de
//     gracia (VigiaMouse: la app PREGUNTA dónde está tu puntero, no escucha eventos); el silencio en llamadas
//     (SilencioApp: micrófono o cámara en uso, sin abrirlos ni pedir permisos) y el guardia del foco (FocoApp).
//     Nada de aquí fabrica eventos, mueve el puntero ni escucha el teclado.
import AppKit
import Carbon.HIToolbox
import CoreAudio
import CoreMediaIO

@MainActor
final class EscDeEmergencia {
    private var ref: EventHotKeyRef?
    private var previo: Date?
    var alPanico: (() -> Void)?
    /// V5 · un solo Esc para quien lo tomó por un momento (la voz: «Mandando… · Esc cancela»). → true si lo atendió: ese
    /// Esc no cuenta para el doble (así cancelar lo dictado nunca dispara el pánico).
    var alUno: (() -> Bool)?
    var armado: Bool { ref != nil }
    /// A2 · quién lo tiene tomado (la mano, el fantasma…): se suelta cuando ya NADIE lo necesita.
    private var tomas = Tomas()

    /// Lo toma `quien` (mientras hace algo). El Esc queda consumido: tus apps no lo reciben hasta que se suelte.
    @discardableResult
    func tomar(_ quien: String) -> Bool {
        _ = tomas.tomar(quien)
        return registrar()
    }

    /// `quien` ya terminó. Si era el último, tus apps vuelven a recibir su Esc.
    func dejar(_ quien: String) {
        if tomas.soltar(quien) { quitar() }
    }

    /// Toma el Esc (mientras algo está en vuelo). → false si macOS no lo dio.
    @discardableResult
    func armar() -> Bool { tomar("actuar") }

    /// Lo regresa (nada en vuelo): tus apps vuelven a recibir su Esc. (A2: si el fantasma todavía vuela, sigue tomado
    /// hasta que él termine.)
    func soltar() {
        _ = tomas.soltar("actuar")
        if !tomas.alguien { quitar() }
    }

    /// Un atajo global de Carbon: el sistema entrega la tecla SOLO a Compañero (se consume: no llega a la app de abajo).
    private func registrar() -> Bool {
        guard ref == nil else { return true }
        Atajo.instalar()
        Atajo.alEsc = { [weak self] in self?.pulso() }
        let id = EventHotKeyID(signature: OSType(0x5753_4D4F), id: 2)       // «WSMO» · 2 = Esc
        let r = RegisterEventHotKey(UInt32(kVK_Escape), 0, id, GetApplicationEventTarget(), 0, &ref)
        if r != noErr { ref = nil }
        return r == noErr
    }

    private func quitar() {
        if let r = ref { UnregisterEventHotKey(r) }
        ref = nil
        previo = nil
    }

    private func pulso() {
        if alUno?() == true { previo = nil; return }
        let ahora = Date()
        if Frenos.esDobleEsc(previo: previo, ahora: ahora) {
            previo = nil
            alPanico?()
        } else {
            previo = ahora
        }
    }
}

/// Un borde de la pantalla en el color del agente (no toma clics).
final class BordeVista: NSView {
    var color: NSColor = .white
    override func draw(_ r: NSRect) {
        color.withAlphaComponent(0.9).setStroke()
        let p = NSBezierPath(rect: bounds.insetBy(dx: 3, dy: 3))
        p.lineWidth = 6
        p.stroke()
    }
}

@MainActor
final class BandaEnVivo {
    let agente: String
    let color: NSColor
    let pasos: Int
    var alParar: (() -> Void)?
    var alEmpezar: (() -> Void)?
    /// Pruebas: casi transparente (--fantasma), para fotografiarla sin que nadie la vea.
    var alfa: CGFloat = 1
    private let panel: PanelTarjeta
    private var bordes: [NSPanel] = []
    private let texto: NSTextField
    private let parar = BotonTarjeta("Parar")
    private let seguir = BotonTarjeta("Seguir")
    private var reloj: Timer?
    private(set) var paso = 0
    private var desde: Date?
    private var cuenta = Frenos.cuentaRegresiva
    private(set) var pausada = false
    /// Donde el monito dejó el mouse (en A0, donde estaba al empezar): si se mueve más que la tolerancia, se pausa.
    var esperado = NSEvent.mouseLocation

    init(agente: String, color: NSColor, pasos: Int) {
        self.agente = agente
        self.color = color
        self.pasos = max(1, pasos)
        panel = PanelTarjeta(contentRect: NSRect(x: 0, y: 0, width: 560, height: 46), styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.sharingType = .none
        texto = NSTextField(labelWithString: "")
        texto.font = NSFont.systemFont(ofSize: 13.5, weight: .medium)
        texto.textColor = NSColor(white: 0.96, alpha: 1)
        let fondo = FondoTarjeta(frame: NSRect(x: 0, y: 0, width: 560, height: 46))
        fondo.tinta = color
        fondo.radio = 23
        fondo.grosor = 2
        let fila = NSStackView(views: [texto, seguir, parar])
        fila.orientation = .horizontal
        fila.spacing = 10
        fila.translatesAutoresizingMaskIntoConstraints = false
        fondo.addSubview(fila)
        NSLayoutConstraint.activate([fila.centerYAnchor.constraint(equalTo: fondo.centerYAnchor),
                                     fila.leadingAnchor.constraint(equalTo: fondo.leadingAnchor, constant: 18),
                                     fila.trailingAnchor.constraint(lessThanOrEqualTo: fondo.trailingAnchor, constant: -8)])
        seguir.isHidden = true
        panel.contentView = fondo
        parar.alPulsar = { [weak self] in self?.detener() }
        seguir.alPulsar = { [weak self] in self?.reanudar() }
    }

    /// Bordes de su color en cada pantalla, la banda arriba y la cuenta regresiva de 3 s.
    func empezar() {
        for s in NSScreen.screens {
            let p = NSPanel(contentRect: s.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false
            p.backgroundColor = .clear
            p.ignoresMouseEvents = true
            p.level = .screenSaver
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
            p.sharingType = .none
            let b = BordeVista(frame: NSRect(origin: .zero, size: s.frame.size))
            b.color = color
            p.contentView = b
            p.alphaValue = alfa
            p.orderFrontRegardless()
            bordes.append(p)
        }
        let s = NSScreen.main ?? NSScreen.screens.first
        let vf = s?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        panel.setFrameOrigin(NSPoint(x: vf.midX - panel.frame.width / 2, y: vf.maxY - panel.frame.height - 10))
        panel.alphaValue = alfa
        panel.ignoresMouseEvents = alfa < 1          // casi invisible (pruebas): que no se coma un clic de nadie
        panel.orderFrontRegardless()
        cuenta = Frenos.cuentaRegresiva
        pintar()
        reloj = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.latido() }
        }
    }

    private var tics = 0

    private func latido() {
        tics += 1
        if cuenta > 0 {
            if tics % 10 == 0 {
                cuenta -= 1
                if cuenta == 0 { desde = Date(); paso = 1; esperado = NSEvent.mouseLocation; alEmpezar?() }
                pintar()
            }
            return
        }
        if !pausada, Frenos.movioElMouse(esperado: esperado, real: NSEvent.mouseLocation) { pausar() }
        if let d = desde, Date().timeIntervalSince(d) > Frenos.topeCursor { detener(); return }
        if tics % 10 == 0 { pintar() }
    }

    func siguientePaso() {
        paso = min(pasos, paso + 1)
        esperado = NSEvent.mouseLocation
        pintar()
    }

    func pausar() {
        pausada = true
        seguir.isHidden = false
        pintar()
    }

    func reanudar() {
        pausada = false
        seguir.isHidden = true
        esperado = NSEvent.mouseLocation
        pintar()
    }

    private func pintar() {
        let seg = desde.map { Int(Date().timeIntervalSince($0)) } ?? 0
        if cuenta > 0 {
            texto.stringValue = "\(agente) va a usar tu mouse · empiezo en \(cuenta)…"
        } else if pausada {
            texto.stringValue = "Pausé: moviste el mouse. ¿Sigo?"
        } else {
            texto.stringValue = Frenos.banda(agente: agente, paso: paso, de: pasos, segundos: seg)
        }
        panel.contentView?.needsDisplay = true
        let ancho = min(640, max(380, texto.intrinsicContentSize.width + 200))
        if abs(panel.frame.width - ancho) > 1 {
            var f = panel.frame
            f.origin.x += (f.width - ancho) / 2
            f.size.width = ancho
            panel.setFrame(f, display: true)
            panel.contentView?.frame = NSRect(origin: .zero, size: f.size)
        }
    }

    /// Parar (el botón, Esc Esc, ⌥ Espacio o el tope de 60 s): se quita todo y te devuelve el mouse.
    func detener() {
        reloj?.invalidate()
        reloj = nil
        panel.orderOut(nil)
        bordes.forEach { $0.orderOut(nil) }
        bordes = []
        alParar?()
        alParar = nil
    }

    /// Para las pruebas: lo que pinta la banda, a un PNG.
    func foto(_ ruta: String) {
        guard let v = panel.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: ruta))
    }
}

// MARK: - 29-nov · ¿desplazaste? (las marcas de un recorrido tomadas de una foto)

/// ¿Desplazaste algo (con la rueda o el trackpad) desde `t`? La app le PREGUNTA al sistema hace cuánto fue el último
/// desplazamiento (una lectura, sin permisos): no escucha eventos ni los manda. Lo usan las marcas de un recorrido
/// tomadas del texto de una foto: si desplazaste, ese texto ya no está donde estaba (Recorrido.swift).
enum Desplazo {
    static func desde(_ t: Date) -> Bool {
        let hace = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .scrollWheel)
        return !Quieta.fotoVigente(desdeFoto: Date().timeIntervalSince(t), ultimoDesplazamiento: hace)
    }
}

// MARK: - A2 · tu mouse encima (con margen de gracia)

/// Mientras el fantasma está por tocar: 30 veces por segundo la app PREGUNTA dónde está tu puntero y si tienes un
/// botón apretado (NSEvent.mouseLocation / pressedMouseButtons: no escucha eventos ni pide permisos) y se lo pasa a
/// FrenoMouse, que decide con su margen de gracia. Si pausa, avisa una vez; si te vas sin contestar, vence.
@MainActor
final class VigiaMouse {
    private var freno: FrenoMouse
    private let ventana: CGRect?
    private var reloj: Timer?
    private var dicho = FrenoMouse.Estado.libre
    var alPausar: (() -> Void)?
    var alVencer: (() -> Void)?
    var estado: FrenoMouse.Estado { freno.estado }

    /// Tu puntero en coordenadas globales (arriba-izquierda, como los marcos de accesibilidad).
    static func puntero() -> CGPoint {
        Coordenadas.aGlobal(NSEvent.mouseLocation, altoPrincipal: NSScreen.screens.first?.frame.height ?? 0)
    }

    /// `zona`: el elemento · `fantasma`: su punta · `ventana`: la ventana del elemento (todo global).
    /// `desde`: cuándo dijiste «Hazlo» (de ahí cuenta el margen de gracia).
    init(zona: CGRect, fantasma: CGPoint?, ventana: CGRect?, desde: Date = Date()) {
        freno = FrenoMouse(zona: zona, fantasma: fantasma, puntero: VigiaMouse.puntero(), ahora: desde)
        self.ventana = ventana
    }

    func empezar() {
        reloj?.invalidate()
        reloj = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.latido() }
        }
    }

    private func latido() {
        let p = VigiaMouse.puntero()
        let e = freno.tic(puntero: p, ahora: Date(), clic: NSEvent.pressedMouseButtons & 1 == 1, enVentana: ventana?.contains(p) ?? false)
        guard e != dicho else { return }
        dicho = e
        if e == .pausado { alPausar?() }
        if e == .vencido { parar(); alVencer?() }
    }

    func seguir() {
        freno.seguir(ahora: Date())
        dicho = freno.estado
    }

    func parar() {
        reloj?.invalidate()
        reloj = nil
    }
}

// MARK: - A2 · el silencio en llamadas (delta 3)

/// ¿Estás en una llamada o compartiendo tu pantalla? Entonces Compañero calla: ni fantasma ni capa. Se PREGUNTA al
/// sistema si tu micrófono o alguna cámara están en uso por alguien (CoreAudio / CoreMediaIO: una propiedad de solo
/// lectura; no los abre, no graba nada y no pide permisos). macOS no ofrece una pregunta pública para «alguien está
/// capturando mi pantalla»: eso se cubre por la llamada (casi siempre va con micrófono) y queda anotado como límite.
enum SilencioApp {
    /// La respuesta fijada («no», «llamada», «compartiendo») en vez de preguntarle al sistema. Solo la pone el demo de la
    /// COPIA DE PRUEBA (DemoModos.swift, cercado): no se lee de ningún archivo ni variable; de fábrica, nil.
    static var fijo: String? = nil

    static func senales(nuestroMicro: Bool) -> Senales {
        if let f = fijo {
            return Senales(micro: f == "llamada", camara: false, nuestroMicro: false, compartiendo: f == "compartiendo")
        }
        return Senales(micro: microEnUso(), camara: camaraEnUso(), nuestroMicro: nuestroMicro, compartiendo: false)
    }

    static func motivo(nuestroMicro: Bool) -> MotivoSilencio? { Silencio.de(senales(nuestroMicro: nuestroMicro)) }

    /// El micrófono de entrada de fábrica, ¿lo está usando alguien? (kAudioDevicePropertyDeviceIsRunningSomewhere)
    static func microEnUso() -> Bool {
        var dev = AudioDeviceID(0)
        var n = UInt32(MemoryLayout<AudioDeviceID>.size)
        var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice, mScope: kAudioObjectPropertyScopeGlobal,
                                           mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &dev) == noErr, dev != 0 else { return false }
        var corre = UInt32(0)
        n = UInt32(MemoryLayout<UInt32>.size)
        a.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
        guard AudioObjectGetPropertyData(dev, &a, 0, nil, &n, &corre) == noErr else { return false }
        return corre != 0
    }

    /// Alguna cámara, ¿la está usando alguien? (kCMIODevicePropertyDeviceIsRunningSomewhere)
    static func camaraEnUso() -> Bool {
        var a = CMIOObjectPropertyAddress(mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
                                          mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
                                          mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
        var tam = UInt32(0)
        guard CMIOObjectGetPropertyDataSize(CMIOObjectID(kCMIOObjectSystemObject), &a, 0, nil, &tam) == 0, tam > 0 else { return false }
        var ids = [CMIODeviceID](repeating: 0, count: Int(tam) / MemoryLayout<CMIODeviceID>.size)
        var usado = UInt32(0)
        guard CMIOObjectGetPropertyData(CMIOObjectID(kCMIOObjectSystemObject), &a, 0, nil, tam, &usado, &ids) == 0 else { return false }
        a.mSelector = CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere)
        for id in ids {
            var corre = UInt32(0)
            var u = UInt32(0)
            if CMIOObjectGetPropertyData(id, &a, 0, nil, UInt32(MemoryLayout<UInt32>.size), &u, &corre) == 0, corre != 0 { return true }
        }
        return false
    }
}

// MARK: - A2 · el guardia del foco (delta 7)

/// Antes de una acción se anota qué app tienes enfrente; si después es otra POR la acción (la app tocada se vino al
/// frente, o Compañero se activó), se te devuelve. Si tú te fuiste a otra app, no se pelea contigo (GuardiaDeFoco).
@MainActor
final class FocoApp {
    private var antes: pid_t = 0
    /// Pruebas: cuántas veces tuvo que devolverlo.
    private(set) var devueltas = 0

    static func frente() -> pid_t { NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0 }

    func tomar() { antes = FocoApp.frente() }

    /// → true si lo devolvió.
    @discardableResult
    func devolver(objetivo: pid_t) -> Bool {
        let nuestra = ProcessInfo.processInfo.processIdentifier
        guard GuardiaDeFoco.devolver(antes: antes, despues: FocoApp.frente(), nuestra: nuestra, objetivo: objetivo),
              let app = NSRunningApplication(processIdentifier: antes) else { return false }
        app.activate()
        devueltas += 1
        return true
    }
}
