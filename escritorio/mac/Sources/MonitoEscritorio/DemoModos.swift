// El demo de los dos modos (A2 · carril 3): solo con `abrir.py --demo fantasma` (nunca por el puerto local). Todo pasa
// sobre una VENTANA DE PRUEBA PROPIA de Compañero (un botón de mentira «Reproducir (k)») y con una mano de mentira que
// solo le cambia el letrero a ese botón: no toca ninguna app tuya, no mueve tu puntero y no toma el teclado.
//   1 la ficha «a punto de tocar» (con «Hazlo y lo veo») · 2 callado: la línea «hice X» con «Míralo» · 3 la repetición
//   (no vuelve a actuar) · 4 en vivo: el fantasma vuela, anillo y etiqueta, toque y resultado · 5 la pausa «estás
//   aquí» y su «Parar» rojo · 6 en una llamada: callado, sin fantasma · 7 «Parar» antes de tocar · 8 «Puede tocar y
//   desplazar» apagado para ese agente · 9 la píldora «Callado | Míralo» y lo de fábrica.
// Con --foto <prefijo> guarda cada pieza a un PNG (lo que pinta, sin grabar la pantalla) y <prefijo>_modos.json con lo
// medido (¿alguna ventana tomó el teclado?, ¿se activó la app?, ¿cambió la app de enfrente?, ¿se movió tu puntero?,
// ¿cuántas ventanas del fantasma quedan?). Con --fantasma, casi invisible mientras tanto.
import AppKit
import Carbon.HIToolbox

/// El botón de mentira de la ventana de prueba: un letrero que cambia cuando la mano de mentira lo «aprieta».
final class BotonDePrueba: NSView {
    var letrero = "Reproducir (k)" { didSet { needsDisplay = true } }
    /// (paso 14) lo que «desplazó» y lo que «escribió» la mano de mentira
    var desplazo = 0 { didSet { needsDisplay = true } }
    var escrito = "" { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    static let boton = NSRect(x: 36, y: 250, width: 56, height: 40)

    override func draw(_ r: NSRect) {
        NSColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 1).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 12, yRadius: 12).fill()
        NSColor(red: 0.13, green: 0.13, blue: 0.16, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 20, y: 44, width: bounds.width - 40, height: 190), xRadius: 8, yRadius: 8).fill()
        let gris: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor(white: 0.62, alpha: 1)]
        ("Ventana de prueba de Compañero · youtube.com" as NSString).draw(at: NSPoint(x: 20, y: 16), withAttributes: gris)
        ("(video)" as NSString).draw(at: NSPoint(x: bounds.midX - 22, y: 130), withAttributes: gris)
        NSColor(red: 0.2, green: 0.2, blue: 0.24, alpha: 1).setFill()
        NSBezierPath(roundedRect: BotonDePrueba.boton, xRadius: 8, yRadius: 8).fill()
        let pausa = letrero.hasPrefix("Pausa")
        (pausa ? "❚❚" : "▶" as NSString).draw(at: NSPoint(x: BotonDePrueba.boton.minX + (pausa ? 16 : 21), y: BotonDePrueba.boton.minY + 10),
                                              withAttributes: [.font: NSFont.systemFont(ofSize: 16), .foregroundColor: NSColor.white])
        (letrero as NSString).draw(at: NSPoint(x: BotonDePrueba.boton.maxX + 12, y: BotonDePrueba.boton.minY + 12), withAttributes: gris)
        if desplazo > 0 || !escrito.isEmpty {
            ("Bajó \(desplazo) · Buscar: «\(escrito)»" as NSString).draw(at: NSPoint(x: 260, y: BotonDePrueba.boton.minY + 12), withAttributes: gris)
        }
    }
}

extension Monito {
    func demoModos() {
        let foto = op.foto
        let modos = bandeja.modos!
        let h0 = NSScreen.screens.first?.frame.height ?? 0
        let vf = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        // la ventana de prueba: nuestra, sin teclado, sin clics; casi invisible con --fantasma
        let marcoV = NSRect(x: vf.midX - 260, y: vf.midY - 160, width: 520, height: 320)
        let v = PanelCapa(contentRect: marcoV, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        v.isOpaque = false
        v.backgroundColor = .clear
        v.ignoresMouseEvents = true
        v.isReleasedWhenClosed = false
        v.sharingType = .none
        v.alphaValue = op.fantasma ? 0.02 : 1
        let lienzo = BotonDePrueba(frame: NSRect(origin: .zero, size: marcoV.size))
        v.contentView = lienzo
        v.orderFrontRegardless()
        let botonAK = NSRect(x: marcoV.minX + BotonDePrueba.boton.minX, y: marcoV.maxY - BotonDePrueba.boton.maxY,
                             width: BotonDePrueba.boton.width, height: BotonDePrueba.boton.height)
        func destino() -> Destino {
            var d = Destino()
            d.app = "Safari"; d.bundle = Bundle.main.bundleIdentifier ?? ""; d.pid = ProcessInfo.processInfo.processIdentifier
            d.ventana = "Me at the zoo – YouTube"; d.ventanaId = UInt32(v.windowNumber)
            d.rol = "AXButton"; d.etiqueta = lienzo.letrero; d.url = "https://www.youtube.com/watch?v=jNQXAC9IVRw"; d.navegador = true
            d.marco = Coordenadas.aGlobal(botonAK, altoPrincipal: h0)
            // (lo que pondría Tocar.completar para un botón web: sus puertas, habilitado y su ventana; sin eso el portero
            // de verdad contesta «no tiene puerta», que es lo correcto si no se pudo leer)
            d.acciones = ["AXPress", "AXScrollToVisible"]
            d.habilitado = true
            d.marcoVentana = Coordenadas.aGlobal(marcoV, altoPrincipal: h0)
            return d
        }
        // la mano de MENTIRA: solo le cambia el letrero al botón de la ventana de prueba, y cuenta cuántas veces la llamaron
        var manoLlamadas = 0
        let mano: (@escaping (ResultadoToque) -> Void) -> Void = { fin in
            manoLlamadas += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                lienzo.letrero = lienzo.letrero.hasPrefix("Pausa") ? "Reproducir (k)" : "Pausa (k)"
                fin(.cambio(ahoraDice: lienzo.letrero))
            }
        }
        func accion(_ id: String) -> AccionTocar {
            AccionTocar(id: id, tipo: .presionar, destino: destino(), agente: "luna", deshacer: "Deshacer")
        }

        var R: [String: Any] = ["pid": Int(ProcessInfo.processInfo.processIdentifier)]
        // con la sesión bloqueada el sistema no anima la capa (el fantasma no llega) ni deja leer ventanas: se anota
        R["pantalla_bloqueada"] = (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] != nil
        // MF-6 · lo que decidió el cerco en ESTE arranque (y MF-5: si es el ensayo de tocar)
        R["mano"] = ["estado": op.mano.rawValue, "por_que_no": op.manoPorQueNo ?? "", "mano_de_tocar": actuar.portero.manoDeTocar,
                     "solo_ensayo": actuar.soloEnsayo, "portero_etapa": actuar.portero.etapa.rawValue, "renglon": CercoMano.renglon(op.mano) ?? "",
                     "marca": CercoMano.marca(op.mano)]
        // «Puede tocar y desplazar» para luna: su único dueño es el permiso por agente del portero (aquí, en lugar de tu clic
        // en su primera ficha o en su palomita del menú)
        actuar.ponerTocar(["luna"], true)
        // lo que dice el sistema DE VERDAD (solo se pregunta: no abre el micrófono ni la cámara, no pide permisos)
        R["silencio_de_verdad"] = ["micro_en_uso": SilencioApp.microEnUso(), "camara_en_uso": SilencioApp.camaraEnUso()]
        #if PERSONA_DE_PRUEBA
        SilencioApp.fijo = "no"                 // la copia de prueba no depende de si hay una llamada de verdad
        #endif
        var medidas: [[String: Any]] = []
        let frente0 = FocoApp.frente()
        let puntero0 = NSEvent.mouseLocation
        R["frente_al_empezar"] = Int(frente0)
        R["puntero_al_empezar"] = [Double(puntero0.x), Double(puntero0.y)]
        modos.fantasma.alMedir = { que, d in
            var x = d
            x["que"] = que
            medidas.append(x)
        }
        var anotado: [[String: Any]] = []
        modos.alAnotar = { que, d in anotado.append(["que": que, "d": d]) }
        func despues(_ s: Double, _ f: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + s) { f() } }
        func guardar() {
            R["medidas"] = medidas
            R["anotado"] = anotado
            R["mano_llamadas"] = manoLlamadas
            R["ventanas_al_final"] = Fantasma.ventanas
            R["frente_al_final"] = Int(FocoApp.frente())
            R["puntero_al_final"] = [Double(NSEvent.mouseLocation.x), Double(NSEvent.mouseLocation.y)]
            R["app_activa_al_final"] = NSApp.isActive
            R["foco_devuelto"] = modos.foco.devueltas
            guard !foto.isEmpty, let d = try? JSONSerialization.data(withJSONObject: R, options: [.prettyPrinted, .sortedKeys]) else { return }
            try? d.write(to: URL(fileURLWithPath: foto + "_modos.json"))
        }
        /// La captura de prueba: la ventana de prueba (lo que pinta) con la capa del fantasma encima, recortada a su zona.
        func captura(_ nombre: String, _ listo: (() -> Void)? = nil) {
            guard !foto.isEmpty else { listo?(); return }
            modos.fantasma.foto(nombre) { capa in
                guard let rep = lienzo.bitmapImageRepForCachingDisplay(in: lienzo.bounds) else { listo?(); return }
                lienzo.cacheDisplay(in: lienzo.bounds, to: rep)
                let sf = (NSScreen.screens.first { $0.frame.intersects(marcoV) } ?? NSScreen.screens[0]).frame
                let zona = marcoV.insetBy(dx: -150, dy: -90)
                let img = NSImage(size: zona.size)
                img.lockFocus()
                NSColor(red: 0.16, green: 0.14, blue: 0.24, alpha: 1).setFill()
                NSRect(origin: .zero, size: zona.size).fill()
                rep.draw(in: NSRect(x: marcoV.minX - zona.minX, y: marcoV.minY - zona.minY, width: marcoV.width, height: marcoV.height))
                capa?.draw(in: NSRect(x: sf.minX - zona.minX, y: sf.minY - zona.minY, width: sf.width, height: sf.height))
                img.unlockFocus()
                if let t = img.tiffRepresentation, let r = NSBitmapImageRep(data: t), let png = r.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: foto + "_A2_" + nombre + ".png"))
                }
                listo?()
            }
        }
        func fotoBandeja(_ nombre: String) { if !foto.isEmpty { bandeja.foto(foto + "_A2_" + nombre + ".png") } }

        // lo que se vio en vivo: una foto en cada momento que avisa la capa
        var enVivoN = 0
        let medirBase = modos.fantasma.alMedir
        var etiquetaFoto = ""
        modos.fantasma.alMedir = { que, d in
            medirBase?(que, d)
            guard !etiquetaFoto.isEmpty else { return }
            let e = etiquetaFoto
            if que == "armado" { despues(0.42) { captura(e + "_vuelo") } }
            if que == "llego" { enVivoN += 1; despues(0.22) { captura(e + "_llego") } }
            if que == "tocado" { despues(0.05) { captura(e + "_toque") }; despues(0.5) { captura(e + "_resultado") } }
        }

        // 1 · la ficha «a punto de tocar» (el agente ofreció verlo: sale «Hazlo y lo veo»)
        // (un momento después de abrir la ventana de prueba: que el sistema ya la tenga en su lista de ventanas)
        var f1 = modos.ficha(accion("d1"), modoDelAgente: "a_la_vista", leyo: nil)
        despues(0.5) {
            f1 = modos.ficha(accion("d1"), modoDelAgente: "a_la_vista", leyo: nil)
            R["ficha"] = f1.json()
            self.bandeja.poner(f1) { _, _ in }
        }
        despues(1.2) {
            fotoBandeja("ficha_tocar")
            self.bandeja.quitar(f1.id)
            // la misma, coral (se sostiene, se ve pasar, sin «y lo veo»)
            var c = accion("d1c"); c.coral = true
            let f1c = modos.ficha(c, modoDelAgente: "a_la_vista")
            R["ficha_coral"] = f1c.json()
            self.bandeja.poner(f1c) { _, _ in }
            despues(0.8) { fotoBandeja("ficha_coral"); self.bandeja.quitar(f1c.id) }
        }

        // 2 · callado: se hace y deja UNA línea, con «Míralo». Ni una ventana del fantasma.
        despues(2.2) {
            modos.presentar(accion("d2"), tocar: mano) { r, como in
                R["callado"] = ["resultado": "\(r)", "como": "\(como)", "ventanas": Fantasma.ventanas, "mano": manoLlamadas]
                despues(0.5) { fotoBandeja("aviso_hice") }
            }
        }

        // 3 · la repetición «Míralo»: el fantasma pasa por donde actuó; la mano NO se vuelve a llamar
        despues(3.6) {
            let antes = manoLlamadas
            etiquetaFoto = "repeticion"
            let ok = modos.repetir("h:d2")
            R["repeticion_empezo"] = ok
            R["repeticion_ventanas_en_vuelo"] = Fantasma.ventanas
            despues(3.4) {
                etiquetaFoto = ""
                R["repeticion"] = ["mano_antes": antes, "mano_despues": manoLlamadas, "ventanas_despues": Fantasma.ventanas,
                                   "letrero": lienzo.letrero]
            }
        }

        // 4 · en vivo («Hazlo y lo veo»): vuela, anillo y etiqueta, toque, resultado; y su ventana deja de existir
        despues(7.6) {
            self.bandeja.quitar("h:d2")
            etiquetaFoto = "vivo"
            R["vivo_ventanas_antes"] = Fantasma.ventanas
            modos.presentar(accion("d4"), enLaFicha: .aLaVista, tocar: mano) { r, como in
                etiquetaFoto = ""
                R["vivo"] = ["resultado": "\(r)", "como": "\(como)", "mano": manoLlamadas]
                despues(0.3) { R["vivo_ventanas_despues"] = Fantasma.ventanas }
            }
            despues(0.25) { R["vivo_ventanas_en_vuelo"] = Fantasma.ventanas; R["vivo_esc_tomado"] = self.actuar.esc.armado }
        }

        // 5 · la pausa «estás aquí» y el «Parar» rojo pegado a su etiqueta (la lógica del freno va en sus pruebas sueltas:
        // aquí no se mueve el puntero de nadie; se le pide al fantasma su cara de pausa)
        despues(11.4) {
            let d = destino()
            let paso = PasoFantasma(marco: d.marco ?? .zero, verbo: TipoTocar.presionar.voyA, nombre: lienzo.letrero)
            modos.fantasma.mostrar([paso], quien: ("Luna", "#8b5cf6", "gatito"), espera: true, alLlegar: { _ in
                modos.fantasma.pausa(true)
                despues(0.35) { captura("pausa"); if !foto.isEmpty { modos.fantasma.fotoParar(foto + "_A2_parar_y_sigo.png") } }
                despues(0.9) { modos.fantasma.cortar() }
            }, alParar: {}, fin: { f in R["pausa_fin"] = "\(f)"; R["pausa_ventanas_despues"] = Fantasma.ventanas })
        }

        // 6 · en una llamada: aunque pidas verlo, va callado (sin fantasma ni capa) y lo dice
        despues(14.0) {
            #if PERSONA_DE_PRUEBA
            SilencioApp.fijo = "llamada"
            #endif
            let antes = medidas.count
            let f6 = modos.ficha(accion("d6"), modoDelAgente: "a_la_vista")
            R["ficha_en_llamada"] = f6.json()
            modos.presentar(accion("d6"), enLaFicha: .aLaVista, tocar: mano) { r, como in
                R["llamada"] = ["resultado": "\(r)", "como": "\(como)", "ventanas": Fantasma.ventanas, "se_armo_el_fantasma": medidas.count != antes]
                despues(0.5) {
                    fotoBandeja("aviso_llamada")
                    // y «Míralo» tampoco se pinta en una llamada
                    R["repeticion_en_llamada"] = ["empezo": modos.repetir("h:d6"), "ventanas": Fantasma.ventanas]
                    self.bandeja.quitar("h:d6")
                    #if PERSONA_DE_PRUEBA
                    SilencioApp.fijo = "no"
                    #endif
                }
            }
        }

        // 7 · «Parar» antes de tocar: no se hace, y se dice
        despues(16.0) {
            let antes = manoLlamadas
            modos.presentar(accion("d7"), enLaFicha: .aLaVista, tocar: mano) { r, como in
                R["parar"] = ["resultado": "\(r)", "mano_antes": antes, "mano_despues": manoLlamadas]
                despues(0.3) { R["parar_ventanas_despues"] = Fantasma.ventanas; R["parar_esc_suelto"] = !self.actuar.esc.armado; self.bandeja.quitar("h:d7") }
            }
            despues(0.3) { fotoBandeja("parar_bandeja"); self.actuar.panico("la prueba (como Esc Esc)") }
        }

        // 8 · «Puede tocar y desplazar» (UN dueño: el permiso por agente del portero; su renglón del menú es de Actuar)
        despues(17.6) {
            let antes = manoLlamadas
            self.actuar.ponerTocar(["luna"], false)                         // como tu clic en su palomita del menú
            modos.presentar(accion("d8"), tocar: mano) { r, _ in R["apagado"] = ["resultado": "\(r)", "mano_antes": antes, "mano_despues": manoLlamadas] }
            self.actuar.ponerTocar(["luna"], true)
            R["prendido_otra_vez"] = self.actuar.portero.puedeTocar.contains("luna")
        }

        // 9 · elegir el modo: la píldora (por agente, se queda) y lo de fábrica (la barra de menú)
        despues(18.2) {
            var e: [String: Any] = ["antes": modos.de("luna").rawValue]
            self.jsManos("typeof WSMModo!=='undefined'&&WSMModo.elegir('luna','a_la_vista')")      // como tu clic en la píldora
            despues(0.5) {
                e["tras_la_pildora"] = modos.de("luna").rawValue
                e["sol_sigue"] = modos.de("sol").rawValue
                e["portero_lo_sabe"] = self.actuar.portero.modo(de: "luna").rawValue
                modos.elegirDeFabrica(.aLaVista)
                e["de_fabrica_miralo_sol"] = modos.de("sol").rawValue
                modos.elegirDeFabrica(.segundoPlano)
                modos.deLaBurbuja(["op": "ficha_modo", "agente": "luna", "modo": "con_tu_cursor"])
                e["no_acepta_tu_mouse"] = modos.de("luna").rawValue
                modos.rehacerMenu()
                R["elegir"] = e
            }
        }

        #if PERSONA_DE_PRUEBA
        // 10 · Esc Esc se consume: con el Esc tomado, el manejador de atajos contesta «lo atendí» (noErr) a un aviso de
        // atajo entregado DENTRO de este proceso (no es una tecla: no pasa por el sistema ni por ninguna otra app), y dos
        // seguidos paran todo. Con una tecla de verdad se prueba contigo, en la ronda de evidencia.
        despues(19.4) {
            func aviso() -> OSStatus {
                var ev: EventRef?
                guard CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &ev) == noErr, let e = ev else { return -1 }
                var id = EventHotKeyID(signature: OSType(0x5753_4D4F), id: 2)
                SetEventParameter(e, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &id)
                let r = SendEventToEventTarget(e, GetApplicationEventTarget())
                ReleaseEvent(e)
                return r
            }
            func panicos() -> Int { anotado.filter { ($0["que"] as? String) == "parar" && (($0["d"] as? [String: Any])?["por"] as? String) == "Esc Esc" }.count }
            let antes = panicos()
            let tomado = self.actuar.esc.tomar("prueba")
            let r1 = aviso(), r2 = aviso()
            despues(0.4) {
                let despuesN = panicos()
                self.actuar.esc.dejar("prueba")
                R["esc"] = ["tomado": tomado, "respuesta_1": Int(r1), "respuesta_2": Int(r2), "consumido": r1 == noErr && r2 == noErr,
                            "panicos_antes": antes, "panicos_despues": despuesN, "suelto_al_final": !self.actuar.esc.armado]
            }
        }
        #endif

        // 11 · con la forma del contrato (la mano manda): `intencion` contesta «sigue» cuando el fantasma ya enseñó qué va a
        // apretar, y `termino` trae lo que pasó. Aquí, «no vi que cambiara nada»: lo dice, y la siguiente se ve.
        despues(21.0) {
            etiquetaFoto = "sin_cambio"
            var c: [String: Any] = [:]
            let t0 = Date()
            modos.intencion(accion("d11")) { sigue in
                c["sigue"] = sigue
                c["tardo_s"] = Double(Int(Date().timeIntervalSince(t0) * 100)) / 100
                c["ventanas_al_seguir"] = Fantasma.ventanas
                despues(0.2) { modos.termino(accion("d11"), .sinCambio, como: .enVivo(nil), texto: "Lo apreté; no vi que cambiara nada.") }
            }
            despues(3.2) {
                etiquetaFoto = ""
                c["ventanas_despues"] = Fantasma.ventanas
                c["la_siguiente_se_ve"] = modos.momento(accion("d12")).antesNoCambio
                c["ficha_siguiente_pie"] = modos.ficha(accion("d12")).pie
                fotoBandeja("aviso_sin_cambio")
                R["contrato"] = c
                self.bandeja.quitar("h:d11")
            }
        }
        // 12 · y si un freno lo para antes de tocar, `intencion` contesta «no sigas»
        despues(24.6) {
            var c: [String: Any] = [:]
            modos.intencion(accion("d13")) { sigue in c["sigue"] = sigue }
            despues(0.35) { modos.parar("la prueba") }
            despues(0.9) { c["ventanas_despues"] = Fantasma.ventanas; R["contrato_parado"] = c; self.bandeja.quitar("h:d13") }
        }

        // 13 · JUNTO con la mano (CONTRATO_A2): por SUS ganchos de verdad (Tocar.intencion / Tocar.alEvento), con sus tipos
        despues(26.2) {
            var j: [String: Any] = ["ganchos": Tocar.intencion != nil && Tocar.alEvento != nil && Tocar.enLlamada != nil && Tocar.ventanaVisible != nil]
            j["en_llamada"] = Tocar.enLlamada?() ?? true
            j["ventana_visible"] = Tocar.ventanaVisible?(destino()) ?? false
            let pres = Presentar.decidir(elegido: .aLaVista, porFicha: false, color: .amarillo, tipo: .presionar, trasSinCambio: false,
                                         ventanaVisible: true, enLlamada: false)
            let dj = destino()
            func ev(_ id: String, _ fase: FaseToque, _ texto: String, _ p: Presentacion) -> EventoToque {
                EventoToque(id: id, fase: fase, agente: "luna", tipo: .presionar, presentacion: p, objetivo: dj, texto: texto)
            }
            Tocar.alEvento?(ev("j1", .aPunto, "", pres))
            let t0 = Date()
            var contestoJ = false
            // (lo que hace la mano si nadie le contesta a tiempo —Tocar.topeIntencion, 30 s—, aquí a los 2.4 s, antes de medir
            // lo callado: no toca y lo dice)
            despues(2.4) {
                guard !contestoJ else { return }
                contestoJ = true
                j["se_rindio"] = true
                Tocar.alEvento?(ev("j1", .paro, "No lo toqué: no pude enseñártelo a tiempo.", pres))
                despues(0.5) { j["ventanas_tras_rendirse"] = Fantasma.ventanas }
            }
            Tocar.intencion?(ev("j1", .aPunto, "", pres)) { sigue in
                guard !contestoJ else { return }
                contestoJ = true
                j["sigue"] = sigue
                j["tardo_s"] = Double(Int(Date().timeIntervalSince(t0) * 100)) / 100
                j["ventanas_al_seguir"] = Fantasma.ventanas
                despues(0.15) { Tocar.alEvento?(ev("j1", .hizo, "Apreté «Pausa (k)» en Safari. Ahora dice «Reproducir (k)».", pres)) }
            }
            // callada: la mano solo cuenta lo que pasó, y sale la línea con «Míralo»
            let callada = Presentar.decidir(elegido: .segundoPlano, porFicha: false, color: .amarillo, tipo: .presionar, trasSinCambio: false,
                                            ventanaVisible: true, enLlamada: false)
            despues(2.6) {
                j["ventanas_despues"] = Fantasma.ventanas
                Tocar.alEvento?(ev("j2", .hizo, "Apreté «Reproducir (k)» en Safari. Ahora dice «Pausa (k)».", callada))
                despues(0.4) {
                    fotoBandeja("junto_aviso")
                    j["ventanas_callada"] = Fantasma.ventanas
                    // la ficha de tocar, del veredicto del portero de verdad
                    let p = Portero(etapa: .amarillo)
                    p.manoDeTocar = true
                    p.nombres = ["luna": "Luna"]
                    p.abrirTurno("demo-junto", agente: "luna", mensaje: "ponle play")
                    var pd = PedidoAccion(tipo: "presionar")
                    // (el agente no elige el modo: solo SUGIERE verlo —sugiere_en_vivo en sus manos—, y la ficha lo ofrece)
                    pd.sugiereVivo = true
                    let r = p.pedir(pd, destinos: [destino()])
                    j["portero_salida"] = r.salida.rawValue
                    j["portero_motivo"] = r.motivo
                    if let f = r.ficha {
                        j["portero_ficha"] = f.json()
                        let b = TextoFicha.dePortero(f, nombre: "Luna", color: "#8b5cf6", ahora: Date())
                        j["ficha"] = b.json()
                        self.bandeja.poner(b) { _, _ in }
                        despues(0.6) { fotoBandeja("junto_ficha"); self.bandeja.quitar(b.id); self.bandeja.quitar("h:j2") }
                    }
                    R["junto"] = j
                }
            }
        }

        // 14 · JUNTO: apretar, desplazar y escribir, cada uno callado y en vivo, en el orden de la mano (Tocar.hacer):
        // a_punto → (en vivo: Tocar.intencion, y solo con su «sigue») UN toque → hizo. Por los ganchos de verdad; la mano es
        // la de mentira (la de verdad no puede tocar nada con la pantalla bloqueada ni fuera de la ronda contigo). Después,
        // «Míralo» de lo callado: el fantasma pasa y la mano NO se vuelve a llamar.
        let casos: [(TipoAccion, Modo)] = [(.presionar, .segundoPlano), (.presionar, .aLaVista), (.desplazar, .segundoPlano),
                                           (.desplazar, .aLaVista), (.escribir, .segundoPlano), (.escribir, .aLaVista)]
        var tres: [[String: Any]] = []
        func tocarCaso(_ i: Int, _ listo: @escaping () -> Void) {
            guard i < casos.count else { listo(); return }
            let (tipo, elegido) = casos[i]
            let id = "t\(i)"
            var d = destino()
            switch tipo {
            case .desplazar: d.rol = "AXScrollArea"; d.etiqueta = "Comentarios"; d.acciones = ["AXScrollBar"]
            case .escribir: d.rol = "AXTextField"; d.etiqueta = "Buscar"; d.acciones = ["AXValue", "AXFocused"]
            default: break
            }
            let dd = d
            let pres = Presentar.decidir(elegido: elegido, porFicha: false, color: .amarillo, tipo: tipo, trasSinCambio: false,
                                         ventanaVisible: true, enLlamada: false)
            func ev(_ fase: FaseToque, _ texto: String, _ ahora: String? = nil) -> EventoToque {
                EventoToque(id: id, fase: fase, agente: "luna", tipo: tipo, presentacion: pres, objetivo: dd, texto: texto, ahoraDice: ahora)
            }
            var x: [String: Any] = ["tipo": tipo.rawValue, "elegido": elegido.rawValue, "modo": pres.modo.rawValue, "quien": pres.quien,
                                    "forzado": pres.forzadoPor, "ventanas_antes": Fantasma.ventanas]
            let antes = manoLlamadas
            let medidasAntes = medidas.count
            etiquetaFoto = "tres_\(tipo.rawValue)_\(elegido == .aLaVista ? "miralo" : "callado")"
            func tocaYCuenta() {
                // MF-5 · en el ensayo de tocar la mano de verdad se queda aquí: ni una puerta. Cuenta lo que HABRÍA hecho
                if self.actuar.soloEnsayo {
                    var pd = PedidoAccion(tipo: tipo.rawValue)
                    pd.valor = "gatitos"; pd.hacia = "abajo"
                    x["ventanas_al_tocar"] = Fantasma.ventanas
                    despues(0.12) {
                        Tocar.alEvento?(ev(.ensayo, TextoToque.ensayo(tipo, dd, pedido: pd)))
                        despues(1.6) {
                            etiquetaFoto = ""
                            x["ensayo"] = true
                            x["ventanas_despues"] = Fantasma.ventanas
                            x["mano"] = manoLlamadas - antes
                            x["vuelo_medido"] = medidas[medidasAntes...].contains { ($0["que"] as? String) == "llego" }
                            x["linea"] = self.bandeja.ficha("h:" + id)?.json()
                            tres.append(x)
                            tocarCaso(i + 1, listo)
                        }
                    }
                    return
                }
                // UN toque (de mentira: cambia lo que pinta la ventana de prueba)
                manoLlamadas += 1
                var frase = "", ahora: String? = nil
                switch tipo {
                case .desplazar: lienzo.desplazo += 1; frase = "Bajé una pantalla en Comentarios."
                case .escribir: lienzo.escrito = "gatitos"; frase = "Escribí «gatitos» en Buscar (sin Enter)."
                default:
                    lienzo.letrero = lienzo.letrero.hasPrefix("Pausa") ? "Reproducir (k)" : "Pausa (k)"
                    ahora = lienzo.letrero; frase = "Apreté el botón. Ahora dice «\(lienzo.letrero)»."
                }
                x["ventanas_al_tocar"] = Fantasma.ventanas
                despues(0.12) {
                    Tocar.alEvento?(ev(.hizo, frase, ahora))
                    despues(1.6) {
                        etiquetaFoto = ""
                        x["ventanas_despues"] = Fantasma.ventanas
                        x["mano"] = manoLlamadas - antes
                        x["vuelo_medido"] = medidas[medidasAntes...].contains { ($0["que"] as? String) == "llego" }
                        x["linea"] = self.bandeja.ficha("h:" + id)?.json()
                        tres.append(x)
                        tocarCaso(i + 1, listo)
                    }
                }
            }
            Tocar.alEvento?(ev(.aPunto, ""))
            if pres.enVivo, let presentar = Tocar.intencion {
                let t0 = Date()
                var contesto = false
                // (si nadie contesta: lo que hace la mano a sus 30 s, aquí a los 6 s; no toca, y el fantasma se quita)
                despues(6.0) {
                    guard !contesto else { return }
                    contesto = true
                    x["se_rindio"] = true
                    x["ventanas_al_rendirse"] = Fantasma.ventanas
                    Tocar.alEvento?(ev(.paro, "No lo toqué: no pude enseñártelo a tiempo."))
                    despues(0.6) {
                        etiquetaFoto = ""
                        x["ventanas_despues"] = Fantasma.ventanas
                        x["mano"] = manoLlamadas - antes
                        x["vuelo_medido"] = medidas[medidasAntes...].contains { ($0["que"] as? String) == "llego" }
                        x["linea"] = self.bandeja.ficha("h:" + id)?.json()
                        tres.append(x)
                        tocarCaso(i + 1, listo)
                    }
                }
                presentar(ev(.aPunto, "")) { sigue in
                    guard !contesto else { return }
                    contesto = true
                    x["sigue"] = sigue
                    x["tardo_s"] = Double(Int(Date().timeIntervalSince(t0) * 100)) / 100
                    x["ventanas_al_seguir"] = Fantasma.ventanas
                    if sigue { tocaYCuenta() } else { tres.append(x); tocarCaso(i + 1, listo) }
                }
            } else {
                x["ventanas_al_seguir"] = Fantasma.ventanas
                tocaYCuenta()
            }
        }
        despues(32.0) {
            tocarCaso(0) {
                R["tres"] = tres
                // «Míralo» de lo callado (apretar, por la ruta de la mano): el fantasma pasa y la mano no se llama
                let antes = manoLlamadas
                let letrero = lienzo.letrero
                etiquetaFoto = "tres_repeticion"
                let ok = modos.repetir("h:t0")
                var rep: [String: Any] = ["empezo": ok, "ventanas_en_vuelo": Fantasma.ventanas]
                despues(3.4) {
                    etiquetaFoto = ""
                    rep["seguia_en_vuelo"] = Fantasma.ventanas > 0
                    if Fantasma.ventanas > 0 { modos.parar("la prueba: la repetición no pudo animarse") }
                }
                despues(3.9) {
                    rep["ventanas_despues"] = Fantasma.ventanas
                    rep["mano_antes"] = antes
                    rep["mano_despues"] = manoLlamadas
                    rep["letrero_igual"] = lienzo.letrero == letrero
                    R["tres_repeticion"] = rep
                    // el permiso de tocar: UN dueño (ajustes.json, por agente); modos.json no guarda otro
                    let est = self.carpetaEstado as NSString
                    R["ajustes_json"] = (FileManager.default.contents(atPath: est.appendingPathComponent("ajustes.json"))
                        .flatMap { try? JSONSerialization.jsonObject(with: $0) }) ?? NSNull()
                    for k in ["h:t0", "h:t2", "h:t4", "h:t1", "h:t3", "h:t5"] { self.bandeja.quitar(k) }
                    v.orderOut(nil)
                    v.close()
                    guardar()
                }
            }
        }
    }
}
