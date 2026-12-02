// La capa de señalar: un panel transparente por pantalla, encima de todo (también de los menús y de las apps en
// pantalla completa), en todos los escritorios y sin tomar clics. Carga escritorio/web/senalar.html: el mismo monito
// vuela ahí desde donde lo hayas dejado, ilumina lo que te enseña y regresa. Nunca hace clic ni escribe. Un punto suelto
// (sin elemento ni texto) se pinta distinto: «por aquí», más amplio, sin prometer precisión.
//
// Varias pantallas: los pasos se parten en tramos (uno por pantalla seguida); el monito sale del nido si el primer
// tramo es en la pantalla del nido (si no, sale con un «puf» y aparece en la otra), y regresa volando al nido si el
// último tramo es ahí (si no, desaparece allá y reaparece en la esquina).
import AppKit
import WebKit

/// Un panel de la capa: no toma el teclado ni el ratón.
final class PanelCapa: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Recibe lo que dice cada capa (un objeto aparte para que WebKit no retenga la app).
final class OidoCapa: NSObject, WKScriptMessageHandler {
    weak var capa: Capa?
    let pantalla: Int
    init(_ capa: Capa, _ pantalla: Int) { self.capa = capa; self.pantalla = pantalla }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        let cuerpo = m.body
        MainActor.assumeIsolated { capa?.mensaje(pantalla, cuerpo) }
    }
}

/// Lo que se enseña: un rectángulo global (puntos, arriba-izquierda), su etiqueta y si es un punto suelto.
struct Objetivo {
    var marco: CGRect
    var etiqueta: String
    var punto: Bool
}

@MainActor
final class Capa: NSObject {
    let html: URL
    /// Fotos de los cuadros mientras vuela (para revisar el movimiento sin grabar la pantalla): <prefijo>_capaNNN.png
    var fotos = ""
    /// Pruebas: la capa casi transparente (que nadie la vea mientras se mide).
    var alfa: CGFloat = 1
    private var paneles: [(panel: PanelCapa, web: WKWebView, marco: CGRect, listo: Bool, espera: [String])] = []
    private var sucia = true
    private var enCurso: (id: Int, tramos: [Tramo], i: Int, spec: [[String: Any]], fin: (Bool) -> Void)?
    private var turno = 0
    private var foto = 0
    private var reloj: Timer?
    /// A2 · delta 3: ¿estás en una llamada o compartiendo tu pantalla? Entonces Compañero calla: ni capa ni vuelo.
    var silencio: () -> MotivoSilencio? = { nil }

    init(html: URL) {
        self.html = html
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(cambiaron), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    @objc func cambiaron() { sucia = true }

    /// Una capa por pantalla (se arman la primera vez que hacen falta y se rehacen si cambian las pantallas).
    func preparar() {
        let ps = NSScreen.screens.map { $0.frame }
        if !sucia && ps == paneles.map({ $0.marco }) { return }
        paneles.forEach { $0.panel.orderOut(nil); $0.web.configuration.userContentController.removeScriptMessageHandler(forName: "capa") }
        paneles = []
        for (i, f) in ps.enumerated() {
            let p = PanelCapa(contentRect: f, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.level = .screenSaver                     // encima de los menús y de lo que esté en pantalla completa
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            p.ignoresMouseEvents = true                // nunca toma un clic: todo pasa a la app de abajo
            p.hidesOnDeactivate = false
            p.isReleasedWhenClosed = false
            p.sharingType = .none                      // fuera de NUESTRAS fotos (de las de otras apps ya no, desde macOS 15.4: por eso calla)
            p.alphaValue = alfa
            let conf = WKWebViewConfiguration()
            conf.userContentController.add(OidoCapa(self, i), name: "capa")
            // que WebKit no la frene mientras no tiene el foco (la etiqueta se escribe con temporizadores: frenada, en la
            // otra pantalla salía a medias o vacía)
            conf.preferences.inactiveSchedulingPolicy = .none
            let w = WKWebView(frame: NSRect(origin: .zero, size: f.size), configuration: conf)
            w.autoresizingMask = [.width, .height]
            w.setValue(false, forKey: "drawsBackground")
            p.contentView = w
            p.setFrame(f, display: false)
            w.loadFileURL(html, allowingReadAccessTo: html.deletingLastPathComponent())
            paneles.append((p, w, f, false, []))
        }
        sucia = false
    }

    func mensaje(_ i: Int, _ cuerpo: Any) {
        guard i < paneles.count, let d = cuerpo as? [String: Any], let op = d["op"] as? String else { return }
        switch op {
        case "listo":
            paneles[i].listo = true
            let e = paneles[i].espera
            paneles[i].espera = []
            e.forEach { paneles[i].web.evaluateJavaScript($0, completionHandler: nil) }
        case "fin":
            siguiente(desde: i)
        default:
            break
        }
    }

    private func js(_ i: Int, _ s: String) {
        guard i < paneles.count else { return }
        if paneles[i].listo { paneles[i].web.evaluateJavaScript(s, completionHandler: nil) } else { paneles[i].espera.append(s) }
    }

    /// Recorre los objetivos. `quien`: color y forma del monito; `nido`: dónde está el de la esquina (global).
    /// `fin(true)` cuando terminó, `fin(false)` si lo cortó otro señalar. `alNido(pop)` devuelve al monito de la
    /// esquina (pop: reaparece con un brinco porque no regresó volando).
    func recorrer(_ objetivos: [Objetivo], quien: (c: String, f: String), nido: CGRect, ms: [Double],
                  fin: @escaping (Bool) -> Void) {
        cortar()
        if silencio() != nil { fin(false); return }      // en una llamada o compartiendo: no se pinta nada encima
        preparar()
        let h0 = NSScreen.screens.first?.frame.height ?? 0
        let ps = paneles.map { $0.marco }
        guard !ps.isEmpty else { fin(false); return }
        let deCada = objetivos.map { Coordenadas.pantalla(de: CGPoint(x: $0.marco.midX, y: $0.marco.midY), pantallas: ps, altoPrincipal: h0) ?? 0 }
        let pNido = Coordenadas.pantalla(de: CGPoint(x: nido.midX, y: nido.midY), pantallas: ps, altoPrincipal: h0) ?? 0
        let tramos = Tramos.partir(deCada, nido: pNido)
        var spec: [[String: Any]] = []
        for t in tramos {
            let sf = ps[t.pantalla]
            func local(_ r: CGRect) -> [String: Any] {
                let l = Coordenadas.local(r, pantalla: sf, altoPrincipal: h0)
                return ["x": l.minX, "y": l.minY, "w": l.width, "h": l.height]
            }
            var pasos: [[String: Any]] = []
            for k in t.pasos {
                var p = local(objetivos[k].marco)
                p["etiqueta"] = objetivos[k].etiqueta
                p["punto"] = objetivos[k].punto
                p["n"] = k + 1
                p["de"] = objetivos.count
                p["ms"] = Int((k < ms.count ? ms[k] : 2.6) * 1000)
                pasos.append(p)
            }
            var s: [String: Any] = ["c": quien.c, "f": quien.f, "pasos": pasos]
            if t.desdeNido { s["desde"] = local(nido) }
            if t.alNido { s["hasta"] = local(nido) }
            spec.append(s)
        }
        turno += 1
        enCurso = (turno, tramos, -1, spec, fin)
        // todas las capas del recorrido, a la vista desde el principio (transparentes y sin clics): así cada página ya
        // está despierta cuando le toca su tramo (antes la de la otra pantalla entraba en frío y su etiqueta no salía)
        for k in Set(tramos.map { $0.pantalla }) where k < paneles.count { paneles[k].panel.orderFrontRegardless() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in self?.siguiente(desde: nil) }
    }

    private func siguiente(desde i: Int?) {
        guard var e = enCurso else { return }
        if let i = i {
            guard e.i >= 0, e.i < e.tramos.count, e.tramos[e.i].pantalla == i else { return }
        }
        e.i += 1
        enCurso = e
        if e.i >= e.tramos.count {
            enCurso = nil
            pararFotos()
            let ps = paneles.map { $0.panel }, t = turno
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in                 // ya sin nada…
                guard let self = self, Vuelo.esconderCapas(programado: t, ahora: self.turno, enCurso: self.enCurso != nil) else { return }
                ps.forEach { $0.orderOut(nil) }                                                       // …si no empezó otro
            }
            e.fin(true)
            return
        }
        let k = e.tramos[e.i].pantalla
        paneles[k].panel.orderFrontRegardless()
        if let d = try? JSONSerialization.data(withJSONObject: e.spec[e.i]), let s = String(data: d, encoding: .utf8) {
            js(k, "WSS.tramo(\(s))")
        }
        empezarFotos(k)
    }

    /// Corta lo que esté señalando (llegó otro señalar o se cierra la app).
    func cortar() {
        if let e = enCurso {
            enCurso = nil
            e.fin(false)
        }
        pararFotos()
        for i in paneles.indices {
            js(i, "WSS.cortar()")
            paneles[i].panel.orderOut(nil)
        }
    }

    var ocupada: Bool { enCurso != nil }

    // MARK: fotos de los cuadros (revisión del movimiento)
    private func empezarFotos(_ k: Int) {
        guard !fotos.isEmpty else { return }
        reloj?.invalidate()
        reloj = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self = self, k < self.paneles.count, self.foto < 400 else { return }
                let ruta = String(format: "%@_capa%03d_p%d.png", self.fotos, self.foto, k)
                self.foto += 1
                self.paneles[k].web.takeSnapshot(with: nil) { img, _ in
                    guard let img = img, let t = img.tiffRepresentation, let r = NSBitmapImageRep(data: t),
                          let png = r.representation(using: .png, properties: [:]) else { return }
                    try? png.write(to: URL(fileURLWithPath: ruta))
                }
            }
        }
    }

    private func pararFotos() {
        reloj?.invalidate()
        reloj = nil
    }
}

// MARK: - el cursor fantasma (A2 · modo «Míralo», en vivo)
//
// SU cursor, nunca el tuyo: una flecha pixel del color del agente (web/manos/senalar.js: WSS.fantasma) que vuela al
// elemento, dice qué va a apretar, hace el «toque» y enseña el resultado. Aquí solo se PINTA: quien toca de verdad es
// la mano de la app, por accesibilidad; este archivo no manda ningún evento ni mueve el puntero.
//   · Efímero (delta 2): su ventana se arma al empezar la acción y se DESTRUYE al terminar (Fantasma.ventanas vuelve a
//     0). Entre acciones no queda ninguna capa encima de tu pantalla.
//   · Nunca toma el teclado ni se vuelve la ventana activa (delta 7): es un PanelCapa (canBecomeKey = false), que no
//     activa la app, deja pasar todos los clics y solo se ordena al frente «sin importar» (nunca como ventana clave).
//   · En una llamada o compartiendo tu pantalla (delta 3) no se arma: contesta `.callado` y la acción se hace callada.
//     (Su `sharingType = .none` ya no la esconde de las capturas de otras apps desde macOS 15.4: por eso calla.)
//   · El «Parar» rojo va pegado a su etiqueta, en un panelito aparte que sí recibe clics (solo de una persona).

/// Recibe lo que dice la capa del fantasma (un objeto aparte para que WebKit no retenga la app).
final class OidoFantasma: NSObject, WKScriptMessageHandler {
    weak var fantasma: Fantasma?
    let turno: Int
    init(_ f: Fantasma, _ turno: Int) { fantasma = f; self.turno = turno }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        let cuerpo = m.body
        MainActor.assumeIsolated { fantasma?.mensaje(turno, cuerpo) }
    }
}

@MainActor
final class Fantasma: NSObject {
    enum Fin: Equatable {
        /// tocó (o repitió) todo y se fue · lo pararon · no se armó (una llamada, compartes pantalla) · el elemento no
        /// está en ninguna pantalla · la capa no contestó a tiempo
        case termino, cortado, callado(MotivoSilencio), sinPantalla, tiempo
    }

    let html: URL
    /// Pruebas (--fantasma): casi transparente, que nadie la vea.
    var alfa: CGFloat = 1
    /// Pruebas: fotos de lo que pinta la capa (sin grabar la pantalla): <prefijo>_fantasma_<estado>.png
    var fotos = ""
    var silencio: () -> MotivoSilencio? = { nil }
    /// Pruebas: lo que se midió en cada momento (¿tomó el teclado?, ¿se activó la app?, ¿dónde está tu puntero?).
    var alMedir: ((String, [String: Any]) -> Void)?
    /// Cuántas ventanas del fantasma existen AHORA (delta 2: cero cuando no está actuando).
    private(set) static var ventanas = 0
    /// La última foto de la capa (para armar la captura de prueba sobre su ventana).
    private(set) var ultimaFoto: NSImage?

    private struct Vuelo {
        var pantalla: CGRect
        var listo = false
        var cola: [String] = []
        var alLlegar: (Int) -> Void
        var alParar: (() -> Void)?
        var alSeguir: (() -> Void)?
        var fin: (Fin) -> Void
    }
    private var vuelo: Vuelo?
    private var panel: PanelCapa?
    private var web: WKWebView?
    private var parar: PanelParar?
    private var turno = 0
    private var guardia: Timer?
    private var pausado = false

    init(html: URL) {
        self.html = html
        super.init()
    }

    var ocupado: Bool { vuelo != nil }

    /// El fantasma hace su recorrido. `espera`: se queda parado en cada elemento hasta `toque(...)` (la mano terminó);
    /// sin `espera` es una REPETICIÓN: el toque sale solo y no pasa nada de verdad. `alLlegar(n)`: ya está sobre el
    /// elemento n con su anillo. `fin`: una sola vez, termine como termine (y la ventana ya no existe).
    func mostrar(_ pasos: [PasoFantasma], quien: (nombre: String, c: String, f: String), desde: CGPoint? = nil, espera: Bool,
                 alLlegar: @escaping (Int) -> Void = { _ in }, alParar: (() -> Void)? = nil, fin: @escaping (Fin) -> Void) {
        cortar()
        if let s = silencio() { fin(.callado(s)); return }
        let h0 = NSScreen.screens.first?.frame.height ?? 0
        let ps = NSScreen.screens.map { $0.frame }
        guard let p0 = pasos.first,
              let k = Coordenadas.pantalla(de: CGPoint(x: p0.marco.midX, y: p0.marco.midY), pantallas: ps, altoPrincipal: h0) else {
            fin(.sinPantalla)
            return
        }
        let sf = ps[k]
        turno += 1
        vuelo = Vuelo(pantalla: sf, alLlegar: alLlegar, alParar: alParar, fin: fin)
        pausado = false
        montar(sf)
        var spec: [String: Any] = ["c": quien.c, "f": quien.f, "quien": quien.nombre, "espera": espera,
                                   "pasos": pasos.map { $0.json(pantalla: sf, altoPrincipal: h0) }]
        if let d = desde {
            let l = Coordenadas.local(CGRect(origin: d, size: .zero), pantalla: sf, altoPrincipal: h0)
            spec["desde"] = ["x": l.minX, "y": l.minY]
        }
        js("WSS.fantasma(\(Permisos.json(spec)))")
        let t = turno
        // si la capa no contesta, no se queda una ventana encima para siempre
        guardia = Timer.scheduledTimer(withTimeInterval: espera ? 90 : Double(pasos.count) * 6 + 4, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { if let self = self, self.turno == t { self.terminar(.tiempo) } }
        }
        medir("armado")
    }

    /// La ventana del fantasma: transparente, encima de todo, sin clics y sin teclado. Existe solo durante la acción.
    private func montar(_ f: CGRect) {
        let p = PanelCapa(contentRect: f, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .screenSaver
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.ignoresMouseEvents = true                // nunca toma un clic: todo pasa a la app de abajo
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.sharingType = .none                      // fuera de NUESTRAS fotos (de las de otras apps ya no: por eso calla en llamadas)
        p.alphaValue = alfa
        let conf = WKWebViewConfiguration()
        conf.userContentController.add(OidoFantasma(self, turno), name: "capa")
        conf.preferences.inactiveSchedulingPolicy = .none
        let w = WKWebView(frame: NSRect(origin: .zero, size: f.size), configuration: conf)
        w.autoresizingMask = [.width, .height]
        w.setValue(false, forKey: "drawsBackground")
        p.contentView = w
        p.setFrame(f, display: false)
        w.loadFileURL(html, allowingReadAccessTo: html.deletingLastPathComponent())
        p.orderFrontRegardless()                   // al frente SIN volverse la ventana clave ni activar la app
        panel = p
        web = w
        Fantasma.ventanas += 1
    }

    /// Se destruye la ventana (no solo se esconde): entre acciones no queda nada encima de tu pantalla.
    private func desmontar() {
        guardia?.invalidate()
        guardia = nil
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "capa")
        web?.stopLoading()
        if let p = panel {
            p.orderOut(nil)
            p.contentView = nil
            p.close()
            Fantasma.ventanas -= 1
        }
        panel = nil
        web = nil
        if let p = parar {
            p.cerrar()
            Fantasma.ventanas -= 1
        }
        parar = nil
        pausado = false
    }

    private func terminar(_ f: Fin) {
        guard let v = vuelo else { return }
        medir("fin")
        vuelo = nil
        desmontar()
        v.fin(f)
    }

    func mensaje(_ t: Int, _ cuerpo: Any) {
        guard t == turno, vuelo != nil, let d = cuerpo as? [String: Any], let op = d["op"] as? String else { return }
        switch op {
        case "listo":
            vuelo?.listo = true
            let c = vuelo?.cola ?? []
            vuelo?.cola = []
            c.forEach { web?.evaluateJavaScript($0, completionHandler: nil) }
        case "llego":
            medir("llego")
            vuelo?.alLlegar((d["n"] as? NSNumber)?.intValue ?? 1)
        case "etq":
            func n(_ k: String) -> CGFloat { CGFloat((d[k] as? NSNumber)?.doubleValue ?? 0) }
            pegarParar(CGRect(x: n("x"), y: n("y"), width: n("w"), height: n("h")))
        case "tocado":
            medir("tocado")
        case "fin":
            terminar(.termino)
        default:
            break
        }
    }

    private func js(_ s: String) {
        guard vuelo != nil else { return }
        if vuelo?.listo == true { web?.evaluateJavaScript(s, completionHandler: nil) } else { vuelo?.cola.append(s) }
    }

    /// La mano terminó: el «toque» (la onda pixel) y lo que se comprobó, con palabras de la app.
    func toque(ok: Bool, texto: String) { js("WSS.toque(\(Permisos.json(["ok": ok, "texto": texto])))") }

    /// Cambia su frase («quiere apretar» → «voy a apretar»).
    func decir(_ verbo: String) { js("WSS.decir(\(Permisos.json(["v": verbo])).v)") }

    /// «Pausé: estás aquí. ¿Sigo?» (tu mouse encima): el fantasma se detiene y su panelito ofrece «Sigo».
    func pausa(_ si: Bool, texto: String = FrenoMouse.texto, alSeguir: (() -> Void)? = nil) {
        guard vuelo != nil else { return }
        pausado = si
        vuelo?.alSeguir = alSeguir
        js("WSS.pausa(\(Permisos.json(["si": si, "texto": texto])))")
        parar?.pausado(si)
    }

    /// Lo paran (Parar, Esc Esc, otro vuelo, se cierra la app): se quita ya, con su ventana.
    func cortar() {
        guard vuelo != nil else { return }
        web?.evaluateJavaScript("typeof WSS!=='undefined'&&WSS.cortar()", completionHandler: nil)
        terminar(.cortado)
    }

    // MARK: el «Parar» rojo, pegado a su etiqueta

    private func pegarParar(_ etq: CGRect) {
        guard let v = vuelo, v.alParar != nil, etq.width > 0 else { return }
        if parar == nil {
            let p = PanelParar()
            p.alParar = { [weak self] in
                guard let self = self else { return }
                let f = self.vuelo?.alParar
                f?()
            }
            p.alSeguir = { [weak self] in
                guard let self = self else { return }
                let f = self.vuelo?.alSeguir
                f?()
            }
            if alfa < 1 { p.fantasma(alfa) }
            parar = p
            Fantasma.ventanas += 1
        }
        // de la capa (arriba-izquierda de su pantalla) a AppKit: a la derecha de la etiqueta; si no cabe, a su izquierda
        let sf = v.pantalla
        let tam = parar?.tam ?? CGSize(width: 96, height: 36)
        var x = sf.minX + etq.maxX + 8
        if x + tam.width > sf.maxX - 6 { x = sf.minX + etq.minX - 8 - tam.width }
        let y = sf.maxY - etq.midY - tam.height / 2
        parar?.poner(CGPoint(x: max(sf.minX + 6, x), y: min(max(sf.minY + 6, y), sf.maxY - tam.height - 6)))
        parar?.pausado(pausado)
    }

    // MARK: pruebas (sin grabar la pantalla)

    private func medir(_ que: String) {
        guard let f = alMedir else { return }
        let ps = [panel as NSWindow?, parar?.ventana].compactMap { $0 }
        f(que, ["clave": ps.contains { $0.isKeyWindow }, "principal": ps.contains { $0.isMainWindow },
                "puede_ser_clave": ps.contains { $0.canBecomeKey }, "app_activa": NSApp.isActive,
                "frente": Int(NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0),
                "puntero": [Double(NSEvent.mouseLocation.x), Double(NSEvent.mouseLocation.y)],
                "ventanas": Fantasma.ventanas, "sin_clics": panel?.ignoresMouseEvents ?? true])
    }

    /// El panelito de «Parar» (y «Sigo») como se ve ahora, a un PNG.
    func fotoParar(_ ruta: String) { parar?.foto(ruta) }

    /// Lo que pinta la capa ahora, a <fotos>_fantasma_<nombre>.png (y en `ultimaFoto`).
    func foto(_ nombre: String, _ listo: ((NSImage?) -> Void)? = nil) {
        guard let w = web else { listo?(nil); return }
        let ruta = fotos.isEmpty ? "" : fotos + "_fantasma_" + nombre + ".png"
        w.takeSnapshot(with: nil) { [weak self] img, _ in
            MainActor.assumeIsolated {
                self?.ultimaFoto = img
                if !ruta.isEmpty, let img = img, let t = img.tiffRepresentation, let r = NSBitmapImageRep(data: t),
                   let png = r.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: ruta))
                }
                listo?(img)
            }
        }
    }
}

/// El panelito de «Parar» (y «Sigo», cuando se pausó): pegado a la etiqueta del fantasma. No toma el teclado ni activa
/// la app; sus botones solo aceptan clics de una persona (BotonTarjeta).
@MainActor
final class PanelParar {
    private let panel: PanelTarjeta
    private let parar = BotonTarjeta("■  Parar", primario: true, color: PielFicha.rojo)
    private let seguir = BotonTarjeta("Sigo", primario: true, color: PielFicha.de(.ambar).boton)
    private let fila: NSStackView
    var alParar: (() -> Void)?
    var alSeguir: (() -> Void)?
    var ventana: NSWindow { panel }
    var tam: CGSize { panel.frame.size }

    init() {
        panel = PanelTarjeta(contentRect: NSRect(x: 0, y: 0, width: 96, height: 36), styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.sharingType = .none
        for b in [parar, seguir] { b.alto = 36; b.radio = 18; b.letra = 13.5 }
        parar.tintaClara = true
        seguir.isHidden = true
        fila = NSStackView(views: [seguir, parar])
        fila.orientation = .horizontal
        fila.spacing = 8
        fila.translatesAutoresizingMaskIntoConstraints = false
        let caja = NSView()
        caja.addSubview(fila)
        NSLayoutConstraint.activate([fila.leadingAnchor.constraint(equalTo: caja.leadingAnchor), fila.trailingAnchor.constraint(equalTo: caja.trailingAnchor),
                                     fila.topAnchor.constraint(equalTo: caja.topAnchor), fila.bottomAnchor.constraint(equalTo: caja.bottomAnchor)])
        panel.contentView = caja
        parar.alPulsar = { [weak self] in self?.alParar?() }
        seguir.alPulsar = { [weak self] in self?.alSeguir?() }
        ajustar()
    }

    private func ajustar() {
        panel.contentView?.layoutSubtreeIfNeeded()
        let t = fila.fittingSize
        panel.setContentSize(NSSize(width: ceil(t.width), height: 36))
    }

    func pausado(_ si: Bool) {
        guard seguir.isHidden == si else { return }
        seguir.isHidden = !si
        ajustar()
    }

    /// Pruebas (--fantasma): casi invisible y sin comerse un clic de nadie.
    func fantasma(_ alfa: CGFloat) { panel.alphaValue = alfa; panel.ignoresMouseEvents = true }

    func poner(_ origen: CGPoint) {
        panel.setFrameOrigin(origen)
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func cerrar() {
        panel.orderOut(nil)
        panel.contentView = nil
        panel.close()
    }

    /// Para las pruebas: lo que pinta, a un PNG.
    func foto(_ ruta: String) {
        guard let v = panel.contentView, v.bounds.width > 0, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: ruta))
    }
}

// MARK: - los recorridos guiados (29-nov · diseño decidido, sección 7) — bloque aparte, al final
//
// El monito se queda en su nido (su globo lo pinta la burbuja); aquí solo se PINTAN las marcas de cada paso, ya
// acomodadas por la app (LogicaRecorrido.swift · Acomodador), en la misma capa de señalar: transparente, sin clics y
// fuera de las fotos. Nunca hace clic ni escribe.
extension Capa {
    /// Lo que pinta cada pantalla (WSS.recorrido); las que no traen nada se apagan. En una llamada o compartiendo tu
    /// pantalla no se pinta nada encima.
    func pintarRecorrido(_ porPantalla: [Int: [String: Any]]) {
        if silencio() != nil { apagarRecorrido(); return }
        preparar()
        for i in paneles.indices {
            if let d = porPantalla[i], let j = try? JSONSerialization.data(withJSONObject: d), let s = String(data: j, encoding: .utf8) {
                paneles[i].panel.orderFrontRegardless()
                js(i, "WSS.recorrido(\(s))")
            } else {
                js(i, "WSS.recorrido(null)")
            }
        }
    }

    func apagarRecorrido() {
        for i in paneles.indices { js(i, "WSS.recorrido(null)") }
    }

    /// Al terminar: las marcas se apagan y, un poco después, las capas se esconden, si en ese rato no empezó otro
    /// señalar ni otro recorrido (`sigueSinNada`).
    func quitarRecorrido(sigueSinNada: @escaping () -> Bool) {
        apagarRecorrido()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self = self, !self.ocupada, sigueSinNada() else { return }
            self.paneles.forEach { $0.panel.orderOut(nil) }
        }
    }
}
