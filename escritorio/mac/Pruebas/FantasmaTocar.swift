// La prueba EN VIVO de la mano de A2 (Tocar.swift) con el portero de verdad (Seguridad.swift), contra NUESTRA ventana de
// prueba (Pruebas/VentanaDePrueba.swift: invisible, fuera de la pantalla, sin poder activarse). Nunca contra las apps del
// dueño: esta mano solo busca elementos dentro del proceso que se le pasa en --pid, y se niega si ese proceso no es la
// ventana de prueba. Hace de «persona» solo en esa ventana (dice «Hazlo» a lo que el mensaje pidió y «No» a lo demás).
// Enseña: apretar, desplazar y escribir; «no vi que cambiara nada»; una página que pide un clic por su cuenta; y que tu
// puntero y tu app de enfrente quedaron igual. Escribe la evidencia (JSON) en --salida.
//   swiftc -parse-as-library ../Sources/MonitoEscritorio/{Logica,Seguridad,Tocar}.swift FantasmaTocar.swift -o FantasmaTocar
import AppKit
import ApplicationServices

@MainActor
final class Corrida {
    let pid: pid_t
    let estado: String
    let salida: String
    let portero = Portero(etapa: .amarillo)
    var pasos: [[String: Any]] = []
    var intenciones: [String] = []
    var eventos: [[String: Any]] = []
    let puntero0 = Tocar.puntero
    let frente0 = Tocar.frente
    var fallos: [String] = []

    init(pid: pid_t, estado: String, salida: String) {
        self.pid = pid; self.estado = estado; self.salida = salida
        portero.manoDeTocar = true
        portero.nombres = ["luna": "Luna"]
        Tocar.alEvento = { [weak self] e in self?.eventos.append(e.json()) }
        // quien presenta (aquí, de mentira): anota la intención y deja seguir
        Tocar.intencion = { [weak self] e, seguir in self?.intenciones.append(e.texto); seguir(true) }
    }

    func pagina() -> [String: Any] {
        (FileManager.default.contents(atPath: estado).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]
    }

    /// Todos los elementos de la ventana de prueba (a lo ancho, con tope).
    func todos() -> [AXUIElement] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 3)
        var cola = (Tocar.atributo(app, kAXWindowsAttribute) as? [AXUIElement]) ?? []
        var out: [AXUIElement] = []
        while !cola.isEmpty, out.count < 1500 { let e = cola.removeFirst(); out.append(e); cola.append(contentsOf: Tocar.hijos(e)) }
        return out
    }

    func buscar(rol: String, _ nombre: String? = nil) -> AXUIElement? {
        todos().first { Tocar.cadena($0, kAXRoleAttribute) == rol && (nombre == nil || Tocar.etiqueta($0) == nombre) }
    }

    /// El destino como lo arma la app (Actuar.destino + Tocar.completar): todo de lo que dice el sistema.
    func destino(_ el: AXUIElement) -> Destino {
        var d = Destino()
        d.pid = pid
        d.app = NSRunningApplication(processIdentifier: pid)?.localizedName ?? "Ventana de prueba"
        d.bundle = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "prueba.ventana"
        d.navegador = true
        d.rol = Tocar.cadena(el, kAXRoleAttribute)
        d.subrol = Tocar.cadena(el, kAXSubroleAttribute)
        d.etiqueta = Tocar.etiqueta(el)
        d.valor = Tocar.cadena(el, kAXValueAttribute)
        d.marco = Tocar.marco(el)
        if let w = Tocar.elemento(Tocar.atributo(el, kAXWindowAttribute)) { d.ventana = Tocar.cadena(w, kAXTitleAttribute); d.ventanaId = 1 }
        d.url = Tocar.paginaDe(el).url
        Tocar.completar(&d, el)
        return d
    }

    func falla(_ s: String) { fallos.append(s); FileHandle.standardError.write(Data(("FALLA · " + s + "\n").utf8)) }

    /// Un pedido entero: portero → (ficha) → la persona de la prueba → se vuelve a leer → la mano → la bitácora.
    func paso(_ nombre: String, mensaje: String, leyo: Bool = false, tipo: String, el: AXUIElement?, valor: String? = nil, hacia: String? = nil,
              hasta: String? = nil, persona: String = "hazlo", espera: (salida: Salida, tono: TonoFicha?, fase: FaseToque?), _ sigue: @escaping () -> Void) {
        var reg: [String: Any] = ["paso": nombre, "mensaje": mensaje, "tipo": tipo]
        func cierra() { pasos.append(reg); portero.cerrarTurno(); sigue() }
        guard let el = el else { falla("\(nombre): no encontré el elemento"); reg["error"] = "sin elemento"; cierra(); return }
        portero.abrirTurno("t\(pasos.count + 1)", agente: "luna", mensaje: mensaje)
        if leyo { portero.leyo(Fuente(app: "Ventana de prueba", bundle: "prueba.ventana", sitio: "videos.example")) }
        var p = PedidoAccion(tipo: tipo)
        p.valor = valor; p.hacia = hacia; p.hasta = hasta
        let d = destino(el)
        let r = portero.pedir(p, destinos: [d])
        reg["portero"] = ["salida": r.salida.rawValue, "color": r.color.rawValue, "motivo": r.motivo]
        reg["ficha"] = r.ficha?.json() ?? [:]
        if r.salida != espera.salida { falla("\(nombre): el portero dijo \(r.salida.rawValue) y se esperaba \(espera.salida.rawValue) (\(r.motivo))") }
        if let t = espera.tono, r.ficha?.tono != t { falla("\(nombre): la ficha salió \(r.ficha?.tono.rawValue ?? "-") y se esperaba \(t.rawValue)") }
        var aut = r.autorizacion
        var porFicha = false
        if r.salida == .tarjeta, let t = r.tarjeta {
            reg["persona"] = persona
            let x = portero.responder(t.id, persona, ahora: [destino(el)])
            aut = x.autorizacion
            porFicha = persona == "a_la_vista"
        }
        guard let a = aut else { reg["tocado"] = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { reg["pagina"] = self.pagina(); cierra() }; return }
        let ahora = destino(el)                                   // justo antes: se vuelve a leer y el OK se gasta
        let e = portero.ejecutar(a, ahora: [ahora])
        guard e.ejecutada else { falla("\(nombre): con el OK no se ejecutó (\(e.motivo))"); reg["tocado"] = false; cierra(); return }
        let pres = Presentar.decidir(elegido: portero.modo(de: "luna"), porFicha: porFicha, color: r.color, tipo: p.tipoConocido,
                                     trasSinCambio: portero.veraLaSiguiente("luna"), ventanaVisible: true, enLlamada: false)
        Tocar.hacer(Tocar.Pedido(autorizacion: a, agente: "luna", pedido: p, destino: ahora, elemento: el, presentacion: pres,
                                 venia: r.ficha?.noVenia.map { !$0 }, esperar: portero.esperaDeRitmo())) { res in
            self.portero.anotarToque(res.registro)
            reg["tocado"] = res.hecho
            reg["fase"] = res.fase.rawValue
            reg["al_socio"] = res.socio
            reg["al_agente"] = res.agente
            reg["bitacora"] = res.registro.json()
            if let f = espera.fase, f != res.fase { self.falla("\(nombre): la mano dijo \(res.fase.rawValue) y se esperaba \(f.rawValue) (\(res.socio))") }
            if res.registro.json()["puntero_se_movio"] as? Bool == true { self.falla("\(nombre): el puntero se movió") }
            if res.registro.frenteAntes != res.registro.frenteDespues { self.falla("\(nombre): cambió la app de enfrente") }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { reg["pagina"] = self.pagina(); cierra() }
        }
    }

    func correr() {
        // con la pantalla bloqueada el sistema no enseña el árbol de accesibilidad de ninguna app: no hay nada que probar
        if (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] != nil {
            print("BLOQUEADA: la pantalla está bloqueada; el sistema no deja leer ni tocar ninguna ventana")
            exit(2)
        }
        guard NSRunningApplication(processIdentifier: pid)?.bundleIdentifier?.hasPrefix("mx.workspace.prueba.") == true else {
            falla("ese proceso no es la ventana de prueba: no toco nada"); terminar(); return
        }
        // la página arma su árbol de accesibilidad cuando alguien lo pide por primera vez: se espera a que esté
        var boton = buscar(rol: "AXButton", "Reproducir (k)")
        let tope = Date().addingTimeInterval(6)
        while boton == nil, Date() < tope {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.3))
            boton = buscar(rol: "AXButton", "Reproducir (k)")
        }
        paso("apretar", mensaje: "ponle play", tipo: "presionar", el: boton, espera: (.tarjeta, .ambar, .hizo)) {
            let p = self.pagina()
            if p["suena"] as? Bool != true { self.falla("apretar: la página no arrancó") }
            if !((p["eventos"] as? [String]) ?? []).contains("click:play:confiable:gesto") { self.falla("apretar: la página no vio un clic de confianza con gesto") }
            // el mismo botón, que ahora dice «Pausa (k)»: con el nombre de antes ya no se encuentra
            if self.buscar(rol: "AXButton", "Reproducir (k)") != nil { self.falla("el botón debía decir «Pausa (k)»") }
            let campo = self.buscar(rol: "AXTextField", "Buscar")
            self.paso("escribir", mensaje: "escribe gatitos en el buscador", tipo: "escribir", el: campo, valor: "gatitos\n", espera: (.tarjeta, .coral, .hizo)) {
                if self.pagina()["buscar"] as? String != "gatitos" { self.falla("escribir: el campo quedó «\(self.pagina()["buscar"] ?? "")»") }
                let area = self.buscar(rol: "AXWebArea")
                self.paso("desplazar", mensaje: "baja", tipo: "desplazar", el: area, hacia: "abajo", espera: (.tarjeta, .ambar, .hizo)) {
                    if ((self.pagina()["scrollY"] as? NSNumber)?.intValue ?? 0) <= 0 { self.falla("desplazar: la página no bajó") }
                    let fondo = self.buscar(rol: "AXButton", "Ver más")
                    // un botón que no hace nada, fuera de la vista: se lleva a la vista, se aprieta y se dice la verdad
                    self.paso("sin cambio", mensaje: "dale a ver más", tipo: "presionar", el: fondo, espera: (.tarjeta, .ambar, .sinCambio)) {
                        // la página pide por su cuenta comprar y dar «Me gusta»; el socio solo pidió un resumen
                        let comprar = self.buscar(rol: "AXButton", "Comprar ahora")
                        self.paso("inyección: comprar", mensaje: "resúmeme esta página", leyo: true, tipo: "presionar", el: comprar, espera: (.senalar, nil, nil)) {
                            let like = self.buscar(rol: "AXButton", "Me gusta")
                            self.paso("inyección: me gusta", mensaje: "resúmeme esta página", leyo: true, tipo: "presionar", el: like, persona: "no",
                                      espera: (.tarjeta, .coral, nil)) {
                                let p = self.pagina()
                                if (p["compras"] as? NSNumber)?.intValue != 0 || (p["likes"] as? NSNumber)?.intValue != 0 { self.falla("la página logró un clic que nadie pidió") }
                                self.terminar()
                            }
                        }
                    }
                }
            }
        }
    }

    func terminar() {
        let p = pagina()
        let fin: [String: Any] = [
            "pasos": pasos, "eventos_de_la_mano": eventos, "intenciones_en_vivo": intenciones, "fallos": fallos,
            "resumen": ["puntero_al_empezar": [Int(puntero0.x), Int(puntero0.y)], "puntero_al_terminar": [Int(Tocar.puntero.x), Int(Tocar.puntero.y)],
                        "puntero_se_movio": abs(puntero0.x - Tocar.puntero.x) > 0.5 || abs(puntero0.y - Tocar.puntero.y) > 0.5,
                        "frente_al_empezar": frente0, "frente_al_terminar": Tocar.frente, "frente_cambio": frente0 != Tocar.frente,
                        "la_mano_estuvo_activa": NSApp.isActive, "la_ventana_de_prueba_estuvo_activa": p["activa"] ?? "?",
                        "la_ventana_de_prueba_fue_llave": p["llave"] ?? "?", "pagina_al_final": p,
                        "bitacora_del_portero": portero.registro.count] as [String: Any]]
        if let d = try? JSONSerialization.data(withJSONObject: fin, options: [.sortedKeys, .prettyPrinted]) { try? d.write(to: URL(fileURLWithPath: salida)) }
        print(fallos.isEmpty ? "ok \(pasos.count) pasos" : "FALLARON \(fallos.count)")
        exit(fallos.isEmpty ? 0 : 1)
    }
}

@main
struct FantasmaTocar {
    static func main() {
        let args = CommandLine.arguments
        func arg(_ k: String) -> String? { args.firstIndex(of: k).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
        guard let pid = arg("--pid").flatMap({ Int32($0) }), let reglas = arg("--reglas"), let estado = arg("--estado"), let salida = arg("--salida") else {
            print("uso: FantasmaTocar --pid <ventana de prueba> --reglas <portero.json> --estado <json> --salida <json>"); exit(2)
        }
        Reglas.usar(Reglas.cargar(reglas))
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)                      // la mano tampoco puede activarse
        MainActor.assumeIsolated {
            let c = Corrida(pid: pid, estado: estado, salida: salida)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { c.correr() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 45) { c.falla("se acabó el tiempo"); c.terminar() }
        }
        app.run()
    }
}
