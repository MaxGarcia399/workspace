// A2 · carril 3: los dos modos en la app. La lógica vive en LogicaModos.swift; el cursor fantasma, en Capa.swift; los
// frenos, en FrenosApp.swift; las fichas, en Bandeja.swift. Aquí se juntan:
//   · ELEGIR el modo, en tres lugares y sin fricción: la píldora «Callado | Míralo» de la burbuja (op «ficha_modo»: se
//     queda pegada por agente), «Hazlo y lo veo» en una ficha (esa vez) y lo de fábrica en la barra de menú («Cómo hace
//     las cosas»). El agente nunca lo elige. Se guarda en <estado>/modos.json (que ningún agente lee ni escribe).
//   · PRESENTAR una acción de tocar (`presentar`): callada (se hace y deja UNA línea «hice X» con «Míralo») o en vivo
//     (el fantasma vuela, se queda con su anillo, la mano toca, y enseña lo que se comprobó). Quien toca es SIEMPRE la
//     mano que le pasan (carril 2: Tocar.swift); este archivo no toca nada.
//   · La REPETICIÓN «Míralo» (`repetir`): vuelve a pintar el fantasma donde actuó. No recibe ninguna mano: no puede
//     volver a hacerlo.
//   · Los frenos mientras vuela: Esc Esc (consumido), el «Parar» rojo (en la bandeja y pegado a su etiqueta), «tu mouse
//     encima» con margen de gracia y «Puede tocar y desplazar» (su ÚNICO dueño es el permiso por agente del portero;
//     su renglón del menú vive en Actuar: aquí solo se lee).
import AppKit

/// Lo que la mano le da a este carril para presentar UNA acción de tocar. Todo viene del portero y del sistema.
struct AccionTocar {
    /// El id de su tarjeta del portero (o uno propio): con él se junta su aviso.
    var id: String
    var tipo: TipoTocar
    /// Lo que resolvió el portero: su marco, su rol, su nombre, su app, su sitio, su ventana.
    var destino: Destino
    var agente: String
    /// Lo coral (no se deshace o sale de tu compu): se ve pasar.
    var coral = false
    /// Lo que escribiría (lo único que viene del agente): entero, como dato.
    var texto: String? = nil
    /// (n, de) cuando son varios pasos de una intención.
    var paso: (Int, Int)? = nil
    /// El título de su «Deshacer», si la mano sabe regresarlo («Deshacer (lo vuelve a apretar)»).
    var deshacer: String? = nil
    var alDeshacer: (() -> Void)? = nil
}

@MainActor
final class ModosApp: NSObject, NSMenuDelegate {
    unowned let monito: Monito
    private(set) var elegidos = ModosElegidos()
    let fantasma: Fantasma
    let foco = FocoApp()
    private var repeticiones = Repeticiones()
    /// La forma de cada agente (su carita), como la tiene la burbuja.
    private var formas: [String: String] = [:]
    /// Los agentes cuya última acción «no cambió nada»: la siguiente se ve.
    private var sinCambio: Set<String> = []
    private var vigia: VigiaMouse?
    private var alParar: (() -> Void)?
    private let menu = NSMenu(title: "Cómo hace las cosas")
    /// Pruebas: lo que se anota (para la persona de prueba y las mediciones).
    var alAnotar: ((String, [String: Any]) -> Void)?

    init(monito: Monito) {
        self.monito = monito
        fantasma = Fantasma(html: URL(fileURLWithPath: monito.op.html).deletingLastPathComponent().appendingPathComponent("senalar.html"))
        super.init()
        if monito.op.fantasma { fantasma.alfa = 0.02 }
        if !monito.op.foto.isEmpty { fantasma.fotos = monito.op.foto }
        fantasma.silencio = { [weak self] in self?.silencio() }
        monito.capa?.silencio = { [weak self] in self?.silencio() }       // señalar también calla en una llamada
        cargar()
        enchufar()
    }

    // MARK: el enchufe con la mano (CONTRATO_A2.md §2 y §3)

    /// La mano manda: pregunta por la llamada y por la ventana, pide la intención en vivo y cuenta lo que pasó.
    private func enchufar() {
        Tocar.enLlamada = { [weak self] in self?.silencio() != nil }
        Tocar.ventanaVisible = { ModosApp.seVe($0) }
        Tocar.intencion = { [weak self] ev, seguir in
            guard let self = self else { seguir(false); return }
            let por = ev.presentacion.forzadoPor
            self.intencion(ModosApp.accion(ev), forzado: por.contains("coral") ? .coral : (por.contains("escribir") ? .escribir
                           : (por.contains("tras_sin_cambio") ? .sinCambio : nil)), seguir: seguir)
        }
        Tocar.alEvento = { [weak self] ev in self?.evento(ev) }
        TextoFicha.escena = { [weak self] agente, destino in
            guard let self = self else { return (.segundoPlano, Momento()) }
            return (self.de(agente), Momento(ventanaVisible: ModosApp.seVe(destino), silencio: self.silencio()))
        }
    }

    static func accion(_ ev: EventoToque) -> AccionTocar {
        AccionTocar(id: ev.id, tipo: TipoTocar(rawValue: ev.tipo.rawValue) ?? .presionar, destino: ev.objetivo, agente: ev.agente,
                    coral: ev.presentacion.forzadoPor.contains("coral"), paso: ev.de > 1 ? (ev.paso, ev.de) : nil)
    }

    /// Una fase de la mano. `a_punto` no pinta nada (en vivo, enseguida llega `intencion`); las demás dicen lo que pasó.
    func evento(_ ev: EventoToque) {
        let p = ev.presentacion
        let como: ComoSeVe = p.enVivo ? .enVivo(nil) : .callado(p.quien == "llamada" ? .llamada : (p.detras ? .detras : nil))
        let a = ModosApp.accion(ev)
        switch ev.fase {
        case .aPunto: break
        // (el «ahora dice» suelto, si el elemento cambió de nombre: el fantasma dice solo eso; la línea lleva la frase entera)
        case .hizo: termino(a, .cambio(ahoraDice: ev.ahoraDice), como: como, texto: ev.texto)
        case .sinCambio: termino(a, .sinCambio, como: como, texto: ev.texto)
        // MF-5 · el ensayo: el fantasma hace su «toque» sin que nada pase, y siempre queda la línea de lo que habría hecho
        case .ensayo: termino(a, .ensayo(ev.texto), como: como, texto: ev.texto)
        case .cancelo, .paro:
            // la mano se rindió (no le contestó a tiempo: 30 s) o canceló ESTA acción mientras su fantasma seguía en el aire
            // (una página que no deja animar, la pantalla bloqueada…): el fantasma se quita YA; su ventana no se queda encima
            // hasta su propio tope. Primero se corta y luego se dice lo de la mano (su frase es la que queda en la línea).
            if ev.id == idEnVivo, fantasma.ocupado, pendientes[ev.id] == nil { fantasma.cortar() }
            termino(a, .fallo(ev.texto), como: como, texto: ev.texto)
        }
    }

    // MARK: lo que guarda

    private var archivo: String { (monito.carpetaEstado as NSString).appendingPathComponent("modos.json") }

    private func cargar() {
        if let d = FileManager.default.contents(atPath: archivo), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            elegidos = ModosElegidos.deJSON(o)
        }
    }

    private func guardar() {
        guard let d = try? JSONSerialization.data(withJSONObject: elegidos.json(), options: [.prettyPrinted, .sortedKeys]) else { return }
        try? FileManager.default.createDirectory(atPath: monito.carpetaEstado, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let tmp = archivo + ".tmp"
        guard FileManager.default.createFile(atPath: tmp, contents: d, attributes: [.posixPermissions: 0o600]) else { return }
        _ = try? FileManager.default.replaceItemAt(URL(fileURLWithPath: archivo), withItemAt: URL(fileURLWithPath: tmp))
    }

    // MARK: elegir el modo (tres lugares)

    func de(_ agente: String) -> Modo { elegidos.de(agente) }
    func resolver(agente: String, enLaFicha: Modo?) -> Modo { elegidos.resolver(agente: agente, enLaFicha: enLaFicha) }
    /// «Puede tocar y desplazar» para ESE agente: lo dice su único dueño, el portero (por agente, en ajustes.json).
    /// → por qué no, o nil.
    func apagado(_ agente: String) -> String? {
        Interruptor.motivo(puede: monito.actuar?.portero.puedeTocar.contains(agente) == true)
    }
    /// El agente cuya acción se está viendo ahora (para que apagarle «Puede tocar y desplazar» la pare), o nil.
    private var agenteEnVivo: String?
    /// Y el id de esa acción (si la mano se rinde con ella, el fantasma se quita).
    private var idEnVivo: String?
    var deQuienVuela: String? { fantasma.ocupado ? agenteEnVivo : nil }

    /// La píldora de la burbuja (o el menú): se queda pegado para ese agente.
    func elegir(_ m: Modo, agente: String) {
        guard elegidos.elegir(m, agente: agente) else { return }
        guardar()
        publicar()
    }

    func elegirDeFabrica(_ m: Modo) {
        guard ModoVisto.visibles.contains(m) else { return }
        elegidos.deFabrica = m
        guardar()
        publicar()
    }

    /// Lo que la burbuja necesita para pintar la píldora, y lo que ya leía el portero (`portero.modo(de:)`): una sola
    /// verdad (modos.json), proyectada a los dos.
    func publicar() {
        guard let a = monito.actuar else { return }
        var modos: [String: String] = [:]
        for x in a.agentes {
            let m = elegidos.de(x.id)
            a.portero.modos[x.id] = m
            modos[x.id] = m.rawValue
        }
        // (al chat abierto, chico o grande: la píldora vive en su barra y se guarda con todo)
        monito.jsAbierto("typeof WSMModo!=='undefined'&&WSMModo.poner(\(Permisos.json(["modos": modos, "de_fabrica": elegidos.deFabrica.rawValue])))")
    }

    /// Llegaron los agentes: lo que alguien ya había elegido antes de este archivo (ajustes.json) se respeta una vez.
    func agentesLlegaron() {
        guard let a = monito.actuar else { return }
        if !FileManager.default.fileExists(atPath: archivo) {
            for (k, m) in a.portero.modos where ModoVisto.visibles.contains(m) && m != elegidos.deFabrica { elegidos.porAgente[k] = m }
        }
        publicar()
        monito.web?.evaluateJavaScript("typeof WSM!=='undefined'&&WSM.s?JSON.stringify(WSM.s.agentes.map(function(a){return [a.id,a.f]})):'[]'") { [weak self] r, _ in
            MainActor.assumeIsolated {
                guard let s = r as? String, let d = s.data(using: .utf8), let l = try? JSONSerialization.jsonObject(with: d) as? [[String]] else { return }
                for x in l where x.count == 2 { self?.formas[x[0]] = x[1] }
            }
        }
    }

    /// Lo que pide la burbuja con op «ficha_modo» (la píldora). Cambiar de modo no aprueba nada: no pide un clic revisado.
    func deLaBurbuja(_ d: [String: Any]) {
        guard let m = (d["modo"] as? String).flatMap(Modo.init(rawValue:)) else { return }
        let a = (d["agente"] as? String) ?? ""
        elegir(m, agente: a)
    }

    // MARK: el menú de la barra: lo de fábrica (el interruptor «Puede tocar y desplazar» es de Actuar: por agente)

    func agregarAlMenu(_ m: NSMenu) {
        let it = NSMenuItem(title: "Cómo hace las cosas", action: nil, keyEquivalent: "")
        it.toolTip = "Callado: lo hace sin interrumpirte y te deja una línea. Míralo: lo ves pasar con su cursor. Tu mouse siempre es tuyo."
        menu.delegate = self
        menu.autoenablesItems = false
        it.submenu = menu
        m.addItem(it)
    }

    nonisolated func menuNeedsUpdate(_ menu: NSMenu) {
        MainActor.assumeIsolated { rehacerMenu() }
    }

    private func item(_ t: String, _ sel: Selector?, _ rep: Any? = nil, on: Bool = false) -> NSMenuItem {
        let i = NSMenuItem(title: t, action: sel, keyEquivalent: "")
        i.target = self
        i.representedObject = rep
        i.state = on ? .on : .off
        i.isEnabled = sel != nil
        return i
    }

    func rehacerMenu() {
        menu.removeAllItems()
        for m in ModoVisto.visibles {
            let i = item(ModoVisto.nombre(m), #selector(menuDeFabrica(_:)), m.rawValue, on: elegidos.deFabrica == m)
            i.toolTip = ModoVisto.ayuda(m)
            menu.addItem(i)
        }
        // los agentes que tienen el suyo (su píldora): se ve aquí, y se cambia de un clic
        let propios = (monito.actuar?.agentes ?? []).filter { elegidos.porAgente[$0.id] != nil && elegidos.porAgente[$0.id] != elegidos.deFabrica }
        if !propios.isEmpty {
            menu.addItem(.separator())
            for a in propios {
                menu.addItem(item("\(a.nombre): \(ModoVisto.nombre(elegidos.de(a.id))) · Dejarlo como los demás", #selector(menuComoLosDemas(_:)), a.id))
            }
        }
    }

    @objc func menuDeFabrica(_ i: NSMenuItem) {
        if let m = (i.representedObject as? String).flatMap(Modo.init(rawValue:)) { elegirDeFabrica(m) }
    }

    @objc func menuComoLosDemas(_ i: NSMenuItem) {
        guard let a = i.representedObject as? String else { return }
        elegidos.porAgente[a] = nil
        guardar()
        publicar()
    }

    // MARK: el silencio (una llamada o compartir la pantalla le gana a todo)

    func silencio() -> MotivoSilencio? {
        SilencioApp.motivo(nuestroMicro: monito.voz.map { $0.fase != .reposo } ?? false)
    }

    // MARK: la ficha «a punto de tocar»

    private func quien(_ agente: String) -> (nombre: String, c: String, f: String) {
        (monito.bandeja.nombre(agente), monito.bandeja.color(agente), formas[agente] ?? "bolita")
    }

    func momento(_ a: AccionTocar) -> Momento {
        Momento(coral: a.coral, escribe: a.tipo == .escribir, manejando: false, antesNoCambio: sinCambio.contains(a.agente),
                primeraVezEnSitio: false, ventanaVisible: ModosApp.seVe(a.destino), silencio: silencio())
    }

    /// La ficha, armada por la app con la identidad que dio el sistema. `ofrecido`: el agente pidió «en vivo» (solo es
    /// una oferta: sale el botón «Hazlo y lo veo»).
    func ficha(_ a: AccionTocar, modoDelAgente: String? = nil, tono: TonoBandeja? = nil, leyo: String? = nil, casilla: String? = nil) -> FichaBandeja {
        let q = quien(a.agente)
        return TextoFicha.deTocar(id: a.id, tipo: a.tipo, objetivo: IdentidadObjetivo.de(a.destino), tono: tono ?? (a.coral ? .coral : .ambar),
                                  agente: a.agente, nombre: q.nombre, color: q.c, elegido: de(a.agente), momento: momento(a),
                                  ofreceVerlo: Oferta.verlo(modoDelAgente: modoDelAgente, pasos: a.paso?.1 ?? 1), texto: a.texto, leyo: leyo,
                                  casilla: casilla, deshacer: a.deshacer == nil ? "" : "Se puede deshacer", ahora: Date())
    }

    /// ¿La ventana del elemento se ve? (no tapada ni en otro escritorio). Solo marcos y números de ventana: no hace
    /// falta permiso de grabar la pantalla. Si no se sabe cuál es su ventana, se da por visible.
    static func seVe(_ d: Destino) -> Bool {
        guard d.ventanaId != 0, let m = d.marco else { return true }
        let centro = CGPoint(x: m.midX, y: m.midY)
        guard let l = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return true }
        let yo = ProcessInfo.processInfo.processIdentifier
        for w in l {
            let n = (w[kCGWindowNumber as String] as? NSNumber)?.uint32Value ?? 0
            if n == d.ventanaId { return true }                         // llegamos a ella sin que nada la tapara ahí
            guard (w[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  (w[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value != yo,
                  ((w[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1) > 0.05,
                  let b = w[kCGWindowBounds as String] as? [String: Any], let r = CGRect(dictionaryRepresentation: b as CFDictionary) else { continue }
            if r.contains(centro) { return false }                      // otra ventana encima de ese punto
        }
        return false                                                     // no está en este escritorio
    }

    // MARK: presentar una acción (callada o en vivo)

    var enVuelo: Bool { fantasma.ocupado }

    /// Presenta UNA acción ya aprobada. `enLaFicha`: el modo que pidió TU botón («Hazlo y lo veo» → en vivo esa vez).
    /// `tocar`: la mano (carril 2); se le llama UNA vez y contesta lo que comprobó. `fin`: lo que pasó y cómo se vio.
    func presentar(_ a: AccionTocar, enLaFicha: Modo? = nil, tocar: @escaping (@escaping (ResultadoToque) -> Void) -> Void,
                   fin: @escaping (ResultadoToque, ComoSeVe) -> Void) {
        if let no = apagado(a.agente) { fin(.fallo(no), .callado(nil)); return }
        let como = Escena.decidir(elegido: resolver(agente: a.agente, enLaFicha: enLaFicha), momento(a))
        guard como.conFantasma, let marco = a.destino.marco else { callada(a, como, tocar, fin); return }
        enVivo(a, como, marco, tocar, fin)
    }

    private func callada(_ a: AccionTocar, _ como: ComoSeVe, _ tocar: @escaping (@escaping (ResultadoToque) -> Void) -> Void,
                         _ fin: @escaping (ResultadoToque, ComoSeVe) -> Void) {
        foco.tomar()
        tocar { [weak self] r in
            guard let self = self else { return }
            self.foco.devolver(objetivo: a.destino.pid)
            self.avisar(a, r, como)
            fin(r, como)
        }
    }

    private func enVivo(_ a: AccionTocar, _ como: ComoSeVe, _ marco: CGRect, _ tocar: @escaping (@escaping (ResultadoToque) -> Void) -> Void,
                        _ fin: @escaping (ResultadoToque, ComoSeVe) -> Void) {
        let o = IdentidadObjetivo.de(a.destino)
        let paso = PasoFantasma(marco: marco, verbo: a.tipo.voyA, nombre: o.nombre, n: a.paso?.0 ?? 1, de: a.paso?.1 ?? 1)
        var resultado: ResultadoToque? = nil
        var tocando = false, dicho = false, llegado = false
        let aprobado = Date()
        let esc = monito.actuar?.esc
        agenteEnVivo = a.agente
        idEnVivo = a.id
        let h0 = NSScreen.screens.first?.frame.height ?? 0
        let nido = Coordenadas.aGlobal(monito.nidoActual, altoPrincipal: h0)
        let terminar: (ResultadoToque, ComoSeVe) -> Void = { [weak self] r, c in
            guard !dicho else { return }
            dicho = true
            self?.vigia?.parar()
            self?.vigia = nil
            self?.alParar = nil
            esc?.dejar("fantasma")
            self?.monito.bandeja.repintar()                                // el «Parar» rojo de la bandeja se va
            self?.avisar(a, r, c)
            fin(r, c)
        }
        let hacer: () -> Void = { [weak self] in
            guard let self = self, llegado, !tocando, !dicho, self.vigia?.estado != .pausado else { return }
            tocando = true
            self.vigia?.parar()
            self.foco.tomar()
            tocar { [weak self] r in
                guard let self = self else { return }
                self.foco.devolver(objetivo: a.destino.pid)
                resultado = r
                // ya pasó de verdad: si el fantasma sigue ahí, enseña lo que se comprobó; si lo pararon, igual se dice
                // (si el sistema dio el «ahora dice» suelto, el fantasma dice solo eso; si no, la frase de la mano)
                let corto: Bool = { if case .cambio(let d) = r { return d != nil }; return false }()
                let dice = corto ? ModosApp.dice(r, a.tipo) : (self.textos[a.id] ?? ModosApp.dice(r, a.tipo))
                if self.fantasma.ocupado { self.fantasma.toque(ok: r == .sinCambio ? false : r.bien, texto: dice) }
                else { terminar(r, como) }
            }
        }
        esc?.tomar("fantasma")
        alParar = { [weak self] in self?.fantasma.cortar() }
        // «tu mouse encima», con margen de gracia (desde tu «Hazlo»): si ENTRAS al elemento o te acercas a su punta y te
        // quedas, se pausa; moverte nunca cancela
        let v = VigiaMouse(zona: marco, fantasma: CGPoint(x: marco.midX, y: marco.minY + marco.height * 0.62), ventana: nil, desde: aprobado)
        v.alPausar = { [weak self] in self?.fantasma.pausa(true, alSeguir: { [weak self] in
            self?.vigia?.seguir()
            self?.fantasma.pausa(false)
            hacer()
        }) }
        v.alVencer = { [weak self] in self?.fantasma.cortar() }
        vigia = v
        v.empezar()
        fantasma.mostrar([paso], quien: quien(a.agente), desde: CGPoint(x: nido.midX, y: nido.midY), espera: true, alLlegar: { _ in
            llegado = true
            // se queda un momento con su anillo y su frase («voy a apretar: …») antes de tocar
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { hacer() }
        }, alParar: { [weak self] in self?.parar("el botón Parar del fantasma") }, fin: { [weak self] f in
            guard let self = self else { return }
            switch f {
            case .termino:
                terminar(resultado ?? .fallo("no se hizo"), como)
            case .callado(let s):
                // empezó una llamada: la misma acción, callada (si la mano todavía no tocaba)
                esc?.dejar("fantasma")
                self.alParar = nil
                if !tocando && !dicho { dicho = true; self.callada(a, .callado(s == .llamada ? .llamada : .compartiendo), tocar, fin) }
            case .sinPantalla:
                esc?.dejar("fantasma")
                self.alParar = nil
                if !tocando && !dicho { dicho = true; self.callada(a, .callado(.detras), tocar, fin) }
            case .cortado, .tiempo:
                if let r = resultado { terminar(r, como) }
                else if !tocando { terminar(.fallo(self.vigia?.estado == .vencido ? "se pausó porque el socio estaba ahí y no contestó: no lo hice"
                                                                                  : "el socio lo paró antes de tocar: no lo hice"), como) }
                // (si la mano ya iba, su respuesta llega arriba y ahí se dice lo que pasó de verdad)
            }
        })
        monito.bandeja.repintar()                                          // sale el «Parar» rojo de la bandeja
    }

    // MARK: con la forma de CONTRATO_A2.md (la mano manda: `Tocar.intencion` y `Tocar.alEvento`)

    /// Lo que cada acción en vivo espera de la mano: su resultado (llega por `termino`).
    private var pendientes: [String: (ResultadoToque) -> Void] = [:]

    /// `Tocar.intencion`: EN VIVO, antes de tocar. El fantasma vuela, enseña «voy a apretar: …» y entonces contesta
    /// `seguir(true)`. `seguir(false)`: un freno lo paró (Esc Esc, Parar, tu mouse encima sin contestar, el interruptor)
    /// y la mano NO toca. Contesta siempre, una sola vez. Lo que pasó llega después por `termino`.
    func intencion(_ a: AccionTocar, forzado: MotivoEnVivo? = nil, seguir: @escaping (Bool) -> Void) {
        if apagado(a.agente) != nil { seguir(false); return }
        guard let marco = a.destino.marco else { seguir(true); return }
        var siguio = false
        enVivo(a, .enVivo(forzado), marco, { [weak self] fin in
            siguio = true
            self?.pendientes[a.id] = fin
            seguir(true)
        }, { [weak self] _, _ in
            self?.pendientes[a.id] = nil
            if !siguio { siguio = true; seguir(false) }
        })
    }

    /// `Tocar.alEvento` (fases hizo · sin_cambio · cancelo · paro): lo que PASÓ. Si el fantasma estaba esperando esa
    /// acción, hace su «toque» y enseña el resultado; si fue callada, deja su línea «hice X» con «Míralo». `texto`: la
    /// frase que armó la mano con lo que comprobó (va como dato, en el detalle).
    func termino(_ a: AccionTocar, _ r: ResultadoToque, como: ComoSeVe, texto: String? = nil) {
        if let f = pendientes.removeValue(forKey: a.id) { textos[a.id] = texto; f(r); return }
        textos[a.id] = texto
        avisar(a, r, como)
    }

    /// La frase de la mano para cada acción (su «Apreté «…» en Safari. Ahora dice «…».»), si la dio.
    private var textos: [String: String] = [:]

    /// Lo que dice el fantasma tras tocar (palabras de la app; el «ahora dice» lo dio el sistema).
    static func dice(_ r: ResultadoToque, _ t: TipoTocar) -> String {
        switch r {
        case .cambio(let d): return Texto.limpio(d, tope: 60).map { "Ahora dice «" + $0 + "»" } ?? "Listo"
        case .sinCambio: return t == .presionar ? "Lo apreté; no vi que cambiara nada" : "Hecho; no vi que cambiara nada"
        case .fallo(let por): return "No se pudo: " + (Texto.limpio(por, tope: 60) ?? "")
        case .ensayo: return "En ensayo: no toqué nada"
        }
    }

    /// Para todo lo que este carril tenga en vuelo (Esc Esc, el «Parar» rojo, el interruptor). Lo que la mano ya hizo
    /// no se deshace solo: se dice.
    func parar(_ por: String) {
        alAnotar?("parar", ["por": por])
        let f = alParar
        alParar = nil
        f?()
        fantasma.cortar()
    }

    // MARK: el aviso «hice X» y su repetición

    private func avisar(_ a: AccionTocar, _ r: ResultadoToque, _ como: ComoSeVe) {
        if r == .sinCambio { sinCambio.insert(a.agente) } else if r.bien { sinCambio.remove(a.agente) }
        let q = quien(a.agente), o = IdentidadObjetivo.de(a.destino)
        // lo que viste en vivo y salió bien no necesita otra línea; lo demás deja la suya
        if como.conFantasma, case .cambio = r, a.paso == nil { textos[a.id] = nil; return }
        let id = a.paso == nil ? a.id : "pasos:" + a.agente
        var b = TextoFicha.hizo(id: id, tipo: a.tipo, objetivo: o, resultado: r, como: como, agente: a.agente, nombre: q.nombre, color: q.c,
                                paso: a.paso, deshacer: a.deshacer, ahora: Date())
        // la frase de la mano (lo que comprobó), si la dio: es el detalle de la línea; el título sigue siendo del catálogo
        if let t = textos.removeValue(forKey: a.id).flatMap({ Texto.limpio($0, tope: 240) }) {
            b.detalle = t + { if case .callado(let p) = como, let x = p { return " · " + x.frase } else { return "" } }()
        }
        if r.bien, let m = a.destino.marco {
            repeticiones.guardar(HechoVisto(id: b.id, marco: m, verbo: a.tipo.pasado, nombre: o.nombre, agente: a.agente, cuando: Date()))
        }
        alAnotar?("aviso", b.json())
        monito.bandeja.poner(b) { [weak self] boton, _ in
            guard let self = self else { return }
            switch boton {
            case "miralo": self.repetir(b.id)                              // la ficha se queda: puedes verlo otra vez
            case "deshacer": self.monito.bandeja.quitar(b.id); a.alDeshacer?()
            default: self.monito.bandeja.quitar(b.id)
            }
        }
    }

    /// «Míralo»: el fantasma vuelve a pasar por donde actuó. NO actúa: aquí no hay mano, ni pedido, ni autorización.
    /// → false si no se puede (ya pasó su rato, o estás en una llamada).
    @discardableResult
    func repetir(_ id: String) -> Bool {
        guard let h = repeticiones.tomar(id, ahora: Date()) else { return false }
        let esc = monito.actuar?.esc
        esc?.tomar("repeticion")
        alParar = { [weak self] in self?.fantasma.cortar() }
        let paso = PasoFantasma(marco: h.marco, verbo: "Repetición · aquí " + h.verbo, nombre: h.nombre, repeticion: true)
        var visto = false
        fantasma.mostrar([paso], quien: quien(h.agente), espera: false, alParar: { [weak self] in self?.parar("el botón Parar de la repetición") }, fin: { [weak self] f in
            esc?.dejar("repeticion")
            self?.alParar = nil
            self?.monito.bandeja.repintar()
            visto = f == .termino
            self?.alAnotar?("repeticion", ["id": id, "fin": "\(f)", "vista": visto])
        })
        monito.bandeja.repintar()
        return fantasma.ocupado
    }
}
