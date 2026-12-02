// La pizarra de explicaciones (P4-a · P5-a · P3-c · P2-a): su propia ventanita, que SÍ toma clics.
//
//   · El agente la pide con la herramienta `pizarra` (escritorio/manos_mcp.py → el puerto local → Manos.atender): solo
//     la plantilla y el contenido. La app no le cree al agente: revisa la forma del pedido (PedidoPizarra), le pone el
//     nombre, el color y la forma del agente DEL TURNO (los de la bandeja, nunca los que diga él) y lo manda a su página
//     (escritorio/web/pizarra.html), que valida con sus reglas, acomoda, mide y contesta cuánto mide. Con eso se le
//     contesta al agente qué hizo («la partí en 3», «recorté…»), o que lo mande como texto al chat.
//   · Sale cerca del monito, en un lugar libre (LugarPizarra: sin tapar el nido, la columna de sus globos ni las fichas),
//     del tamaño de su contenido (de 360 a 520 de ancho). Sin temporizador: «Sigue», «Atrás», «Listo» y ✕ son de la
//     página. Se arrastra de su cabecera. Es su propia ventana, encima de las demás: se queda fija aunque la página de
//     abajo se mueva.
//   · «Retoma la pizarra»: la misma pizarra otra vez (o retomar=true) reaparece en el paso donde iba, mientras la plática
//     siga (RecuerdoPizarra): solo en memoria, ni capturas ni archivos.
//   · Sigue el modo de Workspace (claro, oscuro o el del sistema; lo dice el puente con {"t": "tema"}); ☀/☾ lo cambia
//     solo en esa pizarra.
//   · Sin permisos: solo explica. Ningún botón suyo hace algo en la Mac; no toma el teclado ni activa la app.
// Lo que se prueba suelto (la forma del pedido, el tamaño, el lugar, el recuerdo, la respuesta) vive en LogicaPizarra.swift.
import AppKit
import WebKit

/// La ventanita: no toma el teclado ni activa la app; los clics le llegan igual (acceptsFirstMouse en su página).
final class PanelPizarra: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Su página: el primer clic cuenta aunque la ventanita no tenga el teclado (no se lo quita a tu app).
final class WebPizarra: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// De dónde se toma para moverla: su cabecera (la página dice dónde), encima de la página.
final class AsaPizarra: NSView {
    override var mouseDownCanMoveWindow: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with e: NSEvent) { window?.performDrag(with: e) }
}

/// Lo que dice su página por `window.webkit.messageHandlers.pizarra` (un objeto aparte: WebKit no retiene la app).
final class OidoPizarra: NSObject, WKScriptMessageHandler {
    weak var dueno: Pizarra?
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        let cuerpo = m.body
        let origen = m.frameInfo.request.url, principal = m.frameInfo.isMainFrame
        MainActor.assumeIsolated {
            guard let d = dueno, Navegacion.delCanal(origen, propia: d.html, marcoPrincipal: principal) else { return }
            d.mensaje(cuerpo)
        }
    }
}

@MainActor
final class Pizarra: NSObject, WKNavigationDelegate, NSWindowDelegate {
    unowned let monito: Monito
    /// Su página (la arma escritorio/web/build.py junto a monito.html).
    let html: URL
    private var panel: PanelPizarra?
    private var web: WebPizarra?
    private var asas: [AsaPizarra] = []
    private let oido = OidoPizarra()
    private var lista = false
    private var cola: [String] = []
    /// El modo de Workspace: «claro», «oscuro» o «sistema» (lo dice el puente).
    private(set) var modoWorkspace = "sistema"
    /// El paso donde iba cada una (en memoria).
    private(set) var recuerdo = RecuerdoPizarra()
    /// La que está a la vista: su agente, su llave y su número.
    private var puesta: (agente: String, llave: String, id: Int)?
    /// La que espera que su página la mida, para contestarle al agente.
    private var espera: (id: Int, agente: String, llave: String, retomada: Bool, reloj: Timer, fin: (Int, [String: Any]) -> Void)?
    private var n = 0
    private var moviendoYo = false
    /// Lo más que se espera a que la página la arme y la mida.
    static let tope: TimeInterval = 8

    init(monito: Monito) {
        self.monito = monito
        html = URL(fileURLWithPath: monito.op.html).deletingLastPathComponent().appendingPathComponent("pizarra.html")
        super.init()
        oido.dueno = self
    }

    /// A la vista (la que se está yendo ya cuenta como quitada).
    var visible: Bool { panel?.isVisible == true && !Movimiento.saliendo(panel) }
    /// Dónde está la que está puesta (o por salir), en AppKit: las marcas de un recorrido no se pintan encima.
    var marco: CGRect? { puesta != nil ? panel?.frame : nil }

    private func anotar(_ d: [String: Any]) { monito.manos?.anotar(d) }

    // MARK: armar
    private func armar() {
        let p = PanelPizarra(contentRect: NSRect(x: 0, y: 0, width: TamPizarra.anchoMax + 2 * TamPizarra.margen, height: 480),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false                        // la sombra la pinta la página, dentro de su margen
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.isMovableByWindowBackground = false
        p.sharingType = .none                      // fuera de NUESTRAS fotos (de las de otras apps ya no, desde macOS 15.4: por eso se quita en una llamada)
        p.title = "Workspace Compañero · pizarra"
        p.delegate = self
        p.animationBehavior = .none                // su entrada y su salida son las nuestras (Movimiento)
        if monito.op.fantasma {
            // pruebas: casi invisible y sin tomar los clics de quien está usando la Mac
            p.alphaValue = 0.02
            p.ignoresMouseEvents = true
        }
        let conf = WKWebViewConfiguration()
        conf.userContentController.add(oido, name: "pizarra")
        conf.preferences.inactiveSchedulingPolicy = .none     // que arme y mida aunque no tenga el foco
        let caja = NSView(frame: NSRect(origin: .zero, size: p.frame.size))
        caja.autoresizingMask = [.width, .height]
        let w = WebPizarra(frame: caja.bounds, configuration: conf)
        w.autoresizingMask = [.width, .height]
        w.setValue(false, forKey: "drawsBackground")
        w.navigationDelegate = self                // solo su página
        caja.addSubview(w)
        p.contentView = caja
        w.loadFileURL(html, allowingReadAccessTo: html.deletingLastPathComponent())
        panel = p
        web = w
    }

    private func correr(_ codigo: String) {
        guard lista, let w = web else { cola.append(codigo); return }
        w.evaluateJavaScript(codigo, completionHandler: nil)
    }

    private static func js(_ o: Any) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: o), let s = String(data: d, encoding: .utf8) else { return "null" }
        return s
    }

    /// M-3 · solo carga SU página: nada de navegar a otra.
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        let ok = Navegacion.permitida(a.request.url, propia: html, marcoPrincipal: a.targetFrame?.isMainFrame ?? false)
        if !ok { monito.anotar("✗ navegación negada (pizarra): " + String((a.request.url?.scheme ?? "?").prefix(20))) }
        decisionHandler(ok ? .allow : .cancel)
    }

    // MARK: lo que pide el agente (Manos.atender, por el puerto local)
    func atender(_ args: [String: Any], quien: Llamador, _ fin: @escaping (Int, [String: Any]) -> Void) {
        // el mismo candado de señalar: dentro del turno abierto, con su id, y solo de las manos
        if let porque = CandadoPizarra.revisar(turno: monito.turno, pedido: quien.turno, comando: quien.comando,
                                               conPid: quien.pid != nil, ahora: Date()) {
            anotar(["herramienta": "pizarra", "negado": porque])
            fin(200, ["ok": false, "error": porque, "sin_turno": true])
            return
        }
        guard let agente = monito.turno?.agente, !agente.isEmpty else {
            fin(200, ["ok": false, "texto": "No sé de qué agente es este turno: explícalo como texto en el chat."])
            return
        }
        if let porque = callada() {
            fin(200, ["ok": false, "texto": porque])
            return
        }
        let (spec, retomar, error) = PedidoPizarra.leer(args)
        if let e = error { fin(200, ["ok": false, "error": e]); return }
        let ahora = Date()
        let llave: String
        if retomar {
            guard let u = recuerdo.ultima(agente: agente, ahora: ahora) else {
                fin(200, ["ok": false, "texto": "No hay una pizarra que retomar en esta plática: mándala otra vez con su plantilla y su contenido."])
                return
            }
            llave = u.llave
        } else {
            llave = PedidoPizarra.llave(spec ?? [:])
        }
        let previo = recuerdo.buscar(agente: agente, llave: llave, ahora: ahora)
        guard let datos = PedidoPizarra.deLlave(llave) else {
            fin(200, ["ok": false, "error": "No entendí la pizarra. Mándalo como texto en el chat."])
            return
        }
        mostrar(datos, agente: agente, llave: llave, previo: previo, fin)
    }

    /// Escondido, en una llamada o compartiendo la pantalla: no se pone (→ lo que se le dice al agente); si no, nil.
    private func callada() -> String? {
        if monito.bolitaOculta { return "Compañero está escondido: no le puse la pizarra. Explícalo como texto en el chat." }
        if let m = monito.silencio() {                 // (lo pregunta la app al sistema, con o sin las manos de pantalla)
            let por = m == .llamada ? "está en una llamada" : "está compartiendo su pantalla"
            return "El socio \(por): no le puse la pizarra. Explícalo como texto en el chat."
        }
        return nil
    }

    private func mostrar(_ datos: [String: Any], agente: String, llave: String, previo: RecuerdoPizarra.Una?,
                         _ fin: @escaping (Int, [String: Any]) -> Void) {
        if let e = espera {                            // otra que esperaba su medida: esta la reemplaza
            e.reloj.invalidate()
            espera = nil
            e.fin(200, ["ok": false, "texto": "Otra pizarra reemplazó a esta antes de salir."])
        }
        if panel == nil { armar() }
        n += 1
        let id = n
        let b = monito.bandeja
        let ag: [String: Any] = ["n": b?.nombre(agente) ?? agente, "c": b?.color(agente) ?? "#8b5cf6", "f": b?.forma(agente) ?? "bolita"]
        var d: [String: Any] = ["id": id, "spec": datos, "agente": ag, "modo": modoWorkspace, "paso": previo?.paso ?? 0]
        if let m = previo?.modo { d["propio"] = m }
        let reloj = Timer(timeInterval: Pizarra.tope, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self = self, let e = self.espera, e.id == id else { return }
                self.espera = nil
                self.anotar(["herramienta": "pizarra", "resultado": "tarde"])
                e.fin(200, ["ok": false, "texto": "La pizarra no se pudo armar a tiempo: explícalo como texto en el chat."])
            }
        }
        RunLoop.main.add(reloj, forMode: .common)
        espera = (id, agente, llave, previo != nil, reloj, fin)
        correr("WSP.mostrar(\(Pizarra.js(d)))")
    }

    // MARK: lo que dice su página
    func mensaje(_ cuerpo: Any) {
        guard let d = cuerpo as? [String: Any], let op = d["op"] as? String else { return }
        let id = (d["id"] as? NSNumber)?.intValue ?? -1
        switch op {
        case "listo":
            lista = true
            let c = cola
            cola = []
            c.forEach { web?.evaluateJavaScript($0, completionHandler: nil) }
        case "medida":
            medida(d, id: id)
        case "paso":
            guard let p = puesta, p.id == id, let i = (d["i"] as? NSNumber)?.intValue else { return }
            recuerdo.paso(i, agente: p.agente, llave: p.llave, ahora: Date())
        case "cerrar":
            guard let p = puesta, p.id == id else { return }
            if let i = (d["i"] as? NSNumber)?.intValue { recuerdo.paso(i, agente: p.agente, llave: p.llave, ahora: Date()) }
            anotar(["herramienta": "pizarra", "cerrada": (d["como"] as? String) == "listo" ? "listo" : "cerrar"])
            esconder()
        case "modo":
            guard let p = puesta, p.id == id else { return }
            recuerdo.modo(d["m"] as? String, agente: p.agente, llave: p.llave, ahora: Date())
        default:
            return
        }
    }

    private func medida(_ d: [String: Any], id: Int) {
        guard let e = espera, e.id == id else { return }
        e.reloj.invalidate()
        espera = nil
        guard (d["ok"] as? Bool) == true, let p = panel else {
            // no se dibujó: la que está a la vista (si hay) se queda como está
            let motivo = (d["motivo"] as? String) ?? "No la pude dibujar. Mándalo como texto en el chat."
            anotar(["herramienta": "pizarra", "resultado": "no", "agente": e.agente])
            e.fin(200, ["ok": false, "texto": String(motivo.prefix(400))])
            return
        }
        // mientras se medía se escondió el Compañero o empezó una llamada: no sale (ni se queda la de antes)
        if let porque = callada() {
            anotar(["herramienta": "pizarra", "resultado": "callada", "agente": e.agente])
            esconder()
            e.fin(200, ["ok": false, "texto": porque])
            return
        }
        let num = { (k: String) -> Double in (d[k] as? NSNumber)?.doubleValue ?? 0 }
        let partes = max(1, Int(num("partes"))), paso = max(0, Int(num("paso")))
        let avisos = ((d["avisos"] as? [Any]) ?? []).compactMap { $0 as? String }.prefix(8).map { String($0.prefix(240)) }
        let titulo = String(((d["titulo"] as? String) ?? "").prefix(120))
        let z = zonas()
        let tam = TamPizarra.ajustar(CGSize(width: num("w"), height: num("h")), visible: z.visible)
        let previo = recuerdo.buscar(agente: e.agente, llave: e.llave, ahora: Date())
        let marco = previo?.origen.flatMap { LugarPizarra.donde(origen: $0, tam: tam, visibles: NSScreen.screens.map { $0.visibleFrame }) }
            ?? LugarPizarra.elegir(tam: tam, cerca: z.cerca, evitar: z.evitar, ventana: z.ventana, visible: z.visible)
        moviendoYo = true
        p.setFrame(marco, display: true)
        moviendoYo = false
        ponerAsas(d["asas"])
        puesta = (e.agente, e.llave, e.id)
        monito.ventanasCambiaron()                     // antes de verse: ninguna marca de un recorrido queda encima
        // ya medida y pintada: su página la hace entrar (pizarra.css, pzEntra); aquí solo se pone entera cuando su
        // página llegó a la ventana (un par de cuadros), sin animar encima: una sola entrada
        Movimiento.mostrarYa(p, espera: 0.03) { p.orderFrontRegardless() }
        recuerdo.guardar(.init(agente: e.agente, llave: e.llave, paso: paso, partes: partes, modo: previo?.modo,
                               origen: previo?.origen, cuando: Date()))
        anotar(["herramienta": "pizarra", "resultado": "puesta", "agente": e.agente, "partes": partes, "paso": paso,
                "retomada": e.retomada, "avisos": avisos.count, "marco": [Int(marco.minX), Int(marco.minY), Int(marco.width), Int(marco.height)]])
        e.fin(200, ["ok": true, "texto": RespuestaPizarra.puesta(titulo: titulo, partes: partes, paso: paso, avisos: Array(avisos),
                                                                  retomada: e.retomada)])
    }

    /// Lo que no tapa y de dónde sale (en coordenadas de AppKit): lo que se ve del monito (el nido, o la burbuja si está
    /// abierta), lo que le sale al nido (la columna de sus globos: la respuesta del agente sale ahí en cuanto cierra su
    /// turno, y el globo de un recorrido; lo que la burbuja tiene a la vista; las fichas y sus cabecitas), el chat grande
    /// si está a la vista y la ventana del turno (la que explica), en la pantalla del monito.
    private func zonas() -> (cerca: CGRect, evitar: [CGRect], ventana: CGRect?, visible: CGRect) {
        let nido = monito.nidoActual
        let cerca = monito.barraAbierta ? monito.panel.frame : nido
        var evitar = [cerca, nido, LugarPizarra.columnaGlobos(nido: nido, panel: monito.panel.frame)]
        if let b = monito.burbujaEnPantalla() { evitar.append(b) }
        evitar += monito.bandeja?.marcosALaVista ?? []
        if let g = monito.entregas?.ventana?.panel, g.isVisible { evitar.append(g.frame) }
        let h0 = NSScreen.screens.first?.frame.height ?? 0
        var ventana: CGRect? = nil
        if let o = monito.manos?.objetivo, o.marco.width > 0, o.marco.height > 0 {
            ventana = Coordenadas.aAppKit(o.marco, altoPrincipal: h0)
        }
        let centro = CGPoint(x: cerca.midX, y: cerca.midY)
        let visible = NSScreen.screens.first(where: { $0.frame.contains(centro) })?.visibleFrame
            ?? (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        return (cerca, evitar, ventana, visible)
    }

    /// Las franjas de donde se toma (en puntos de la página, desde arriba a la izquierda), encima de la página.
    private func ponerAsas(_ crudo: Any?) {
        guard let caja = panel?.contentView else { return }
        asas.forEach { $0.removeFromSuperview() }
        asas = []
        for z in ((crudo as? [[Any]]) ?? []).prefix(2) {
            let n = z.compactMap { ($0 as? NSNumber)?.doubleValue }
            guard n.count == 4, n[2] > 8, n[3] > 4, n.allSatisfy({ $0.isFinite }) else { continue }
            let a = AsaPizarra(frame: NSRect(x: n[0], y: Double(caja.bounds.height) - n[1] - n[3], width: n[2], height: n[3]))
            a.autoresizingMask = [.minYMargin]
            caja.addSubview(a, positioned: .above, relativeTo: web)
            asas.append(a)
        }
    }

    /// Se escondió el Compañero o empezó una llamada: la que está a la vista se quita (lo que se recuerda se queda: se
    /// puede retomar) y la que esperaba su medida ya no sale. Al agente que esperaba se le dice `porque`.
    func quitar(por porque: String) {
        if let e = espera {
            e.reloj.invalidate()
            espera = nil
            e.fin(200, ["ok": false, "texto": porque])
        }
        guard puesta != nil || visible else { return }
        anotar(["herramienta": "pizarra", "quitada": String(porque.prefix(60))])
        esconder()
    }

    /// ¿Hay algo de la pizarra a la vista o por salir?
    var ocupada: Bool { puesta != nil || espera != nil || visible }

    /// Se quita (la página ya la quitó o la va a quitar); lo que se recuerda se queda. Se va hacia el nido
    /// (Movimiento.sale); en una llamada o compartiendo la pantalla, de una vez (que no salga en lo que se comparte).
    func esconder() {
        puesta = nil
        guard let p = panel else { correr("WSP.cerrar()"); return }
        if monito.silencio() != nil {
            Movimiento.deGolpe(p) { p.orderOut(nil) }
            correr("WSP.cerrar()")
            return
        }
        Movimiento.salir(p, hacia: monito.nidoActual) { [weak self] in
            p.orderOut(nil)
            self?.correr("WSP.cerrar()")
        }
    }

    // MARK: la ventanita
    /// La arrastraste: la próxima vez que salga (si la retomas), sale donde la dejaste.
    func windowDidMove(_ n: Notification) {
        guard !moviendoYo, let p = panel, p.isVisible, let pu = puesta else { return }
        recuerdo.lugar(p.frame.origin, agente: pu.agente, llave: pu.llave, ahora: Date())
    }

    // MARK: el modo de Workspace (lo dice el puente)
    func tema(_ m: String?) {
        let nuevo = PedidoPizarra.modo(m)
        guard nuevo != modoWorkspace else { return }
        modoWorkspace = nuevo
        if panel != nil { correr("WSP.tema('\(nuevo)')") }          // (uno de tres: claro, oscuro o sistema)
    }
}
