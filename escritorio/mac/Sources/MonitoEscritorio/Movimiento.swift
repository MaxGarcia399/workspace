// El movimiento de las ventanas del Compañero (AppKit): aparecer y desaparecer con el lenguaje de LogicaMovimiento.swift
// (el mismo de la burbuja). Un solo dueño por ventana: cada entrada o salida toma un turno; la salida solo la quita
// (orderOut) si nadie la volvió a llamar mientras se iba, y una entrada a media salida sigue desde donde iba (sin
// volver a empezar ni pelearse con la otra animación).
//
//   · La opacidad: la de la ventana (alphaValue, con su curva).
//   · La escala: una animación de la capa de su contenido (no su valor: AppKit sigue siendo el dueño de la capa), con el
//     punto fijo en el nido (Movimiento.ancla). Medido sin enseñar nada (una ventana fuera de las pantallas): la capa
//     del contenido tiene su ancla en (0, 0) y no está volteada, así que la cuenta va en coordenadas de la vista.
//   · Sin parpadeos: lo que aparece entra con opacidad 0 y se pide al frente ya armado; si su página tiene que pintarse
//     antes (la burbuja al volver), `espera` le da un par de cuadros.
import AppKit
import QuartzCore

final class CopiaQuieta: NSImageView {
    /// La foto de lo que había (el relevo de una ficha o de las cabecitas): se ve, pero no toma clics.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@MainActor
extension Movimiento {
    /// Las pruebas que corren la app casi invisible (--fantasma): nada se anima ni cambia su opacidad.
    static var apagado = false
    /// «Reducir movimiento» del sistema.
    static var quietoSistema: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    static func funcion(_ p: Paso) -> CAMediaTimingFunction {
        let c = curva(p).map { Float($0) }
        return CAMediaTimingFunction(controlPoints: c[0], c[1], c[2], c[3])
    }

    private static var turnos: [ObjectIdentifier: Int] = [:]
    private static var yendose: Set<ObjectIdentifier> = []
    private static var alfas: [ObjectIdentifier: CGFloat] = [:]
    private static let llave = "ws-escala"

    /// ¿Se está yendo? (a la vista todavía, pero ya cuenta como quitada)
    static func saliendo(_ w: NSWindow?) -> Bool { w.map { yendose.contains(ObjectIdentifier($0)) } ?? false }

    /// Aparece: si no estaba a la vista entra con opacidad 0, `ordenar` la pone al frente, y sube a `alfa` mientras su
    /// contenido crece desde el nido. Si ya estaba a la vista y entera, solo `ordenar` (nada se vuelve a animar). Si se
    /// estaba yendo, regresa desde donde iba.
    static func entrar(_ w: NSWindow, paso: Paso = .entra, desde nido: CGRect?, alfa: CGFloat = 1, grande: Bool = false,
                       espera: TimeInterval = 0, ordenar: () -> Void) {
        let id = ObjectIdentifier(w)
        if apagado { ordenar(); return }
        let volvia = yendose.remove(id) != nil
        alfas[id] = alfa
        if w.isVisible && !volvia && w.alphaValue >= alfa - 0.001 {
            ordenar()
            return
        }
        let n = (turnos[id] ?? 0) + 1
        turnos[id] = n
        if !w.isVisible { w.alphaValue = 0 }
        ordenar()
        let q = quietoSistema
        let anima = {
            guard turnos[id] == n else { return }
            if q { quitarEscala(w) } else { escalar(w, hasta: 1, desde: escala(paso, grande: grande), nido: nido, paso: paso) }
            NSAnimationContext.runAnimationGroup { c in
                c.duration = duracion(paso, quieto: q)
                c.timingFunction = funcion(paso)
                w.animator().alphaValue = alfa
            }
        }
        if espera > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + espera) { MainActor.assumeIsolated { anima() } } }
        else { anima() }
    }

    /// Aparece sin animarse: lo anima su página (la pizarra trae su propia entrada). Opacidad 0 hasta pintarse (`espera`)
    /// y luego entera de una vez; si se estaba yendo, la salida se cancela.
    static func mostrarYa(_ w: NSWindow, alfa: CGFloat = 1, espera: TimeInterval = 0, ordenar: () -> Void) {
        let id = ObjectIdentifier(w)
        if apagado { ordenar(); return }
        let volvia = yendose.remove(id) != nil
        alfas[id] = alfa
        let n = (turnos[id] ?? 0) + 1
        turnos[id] = n
        quitarEscala(w)
        if w.isVisible && !volvia && w.alphaValue >= alfa - 0.001 { ordenar(); return }
        if !w.isVisible { w.alphaValue = 0 }
        ordenar()
        let pon = {
            guard turnos[id] == n else { return }
            NSAnimationContext.runAnimationGroup { c in         // (de una vez: también corta la salida que iba)
                c.duration = 0
                w.animator().alphaValue = alfa
            }
        }
        if espera > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + espera) { MainActor.assumeIsolated { pon() } } }
        else { pon() }
    }

    /// Se va: baja a 0 encogiéndose hacia el nido y, si nadie la llamó mientras, `luego` (su orderOut). Ya quitada,
    /// recupera su opacidad (oculta no se ve) para que un orderFront de siempre no la deje invisible.
    static func salir(_ w: NSWindow, paso: Paso = .sale, hacia nido: CGRect?, grande: Bool = false, luego: @escaping () -> Void) {
        let id = ObjectIdentifier(w)
        guard !apagado, w.isVisible, w.alphaValue > 0.001 else {
            yendose.remove(id)
            turnos[id] = (turnos[id] ?? 0) + 1                 // lo que estuviera por entrar ya no
            luego()
            return
        }
        if yendose.contains(id) { return }                    // ya se va: una sola salida
        let n = (turnos[id] ?? 0) + 1
        turnos[id] = n
        yendose.insert(id)
        let q = quietoSistema
        if !q { escalar(w, hasta: escala(paso, grande: grande), desde: nil, nido: nido, paso: paso) }
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = duracion(paso, quieto: q)
            c.timingFunction = funcion(paso)
            w.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated {
                guard turnos[id] == n else { return }         // volvió a entrar mientras se iba: se queda
                yendose.remove(id)
                luego()
                quitarEscala(w)
                w.alphaValue = alfas[id] ?? 1
            }
        })
    }

    /// Se quita YA (una llamada, compartir la pantalla, cerrar la app): sin salida; lo que estuviera animándose se olvida.
    static func deGolpe(_ w: NSWindow?, luego: () -> Void) {
        guard let w = w else { luego(); return }
        let id = ObjectIdentifier(w)
        turnos[id] = (turnos[id] ?? 0) + 1
        let iba = yendose.remove(id) != nil
        luego()
        quitarEscala(w)
        if iba && !apagado { w.alphaValue = alfas[id] ?? 1 }
    }

    /// La foto de lo que la ventana enseña ahora y dónde (en la pantalla), para el relevo. Se toma ANTES de cambiar su
    /// contenido. Nada si no se ve (o se está yendo).
    static func foto(_ w: NSWindow) -> (imagen: NSImage, marco: CGRect)? {
        guard !apagado, w.isVisible, !saliendo(w), w.alphaValue > 0.5, let v = w.contentView, v.bounds.width > 0, v.bounds.height > 0,
              let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return nil }
        v.cacheDisplay(in: v.bounds, to: rep)
        let img = NSImage(size: v.bounds.size)
        img.addRepresentation(rep)
        return (img, w.frame)
    }

    /// El relevo dentro de una ventana que ya se veía (la siguiente ficha, otras cabecitas): la foto de lo de antes se
    /// desvanece encima (salida chica) mientras lo nuevo aparece (entrada chica). Solo opacidad: nada se mueve bajo tu
    /// clic. Va después de poner lo nuevo y su marco.
    static func relevo(_ foto: (imagen: NSImage, marco: CGRect)?, en w: NSWindow) {
        guard let foto = foto, !apagado, let nuevo = w.contentView else { return }
        let q = quietoSistema
        // lo nuevo (lo que ya está en la ventana, sin la foto): de 0 a 1
        for s in nuevo.subviews {
            s.wantsLayer = true
            guard let l = s.layer else { continue }
            let a = CABasicAnimation(keyPath: "opacity")
            a.fromValue = 0
            a.toValue = 1
            a.duration = duracion(.entraChica, quieto: q)
            a.timingFunction = funcion(.entraChica)
            a.fillMode = .backwards
            l.add(a, forKey: "ws-relevo")
        }
        let f = w.frame
        let copia = CopiaQuieta(frame: NSRect(x: foto.marco.minX - f.minX, y: foto.marco.minY - f.minY,
                                              width: foto.marco.width, height: foto.marco.height))
        copia.image = foto.imagen
        copia.imageScaling = .scaleAxesIndependently
        nuevo.addSubview(copia, positioned: .above, relativeTo: nil)
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = duracion(.saleChica, quieto: q)
            c.timingFunction = funcion(.saleChica)
            copia.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated { copia.removeFromSuperview() }
        })
    }

    /// Una pieza que llega dentro de una ventana que ya se ve (una cabecita nueva): crece desde su centro y aparece.
    static func llega(_ v: NSView) {
        guard !apagado, !quietoSistema else { return }
        v.wantsLayer = true
        guard let l = v.layer else { return }
        let s = CGFloat(escalaCabecita)
        let p = CGPoint(x: v.bounds.midX, y: v.bounds.midY)
        let e = CABasicAnimation(keyPath: "transform")
        e.fromValue = NSValue(caTransform3D: transformada(escala: s, ancla: p, capa: l))
        e.toValue = NSValue(caTransform3D: CATransform3DIdentity)
        let o = CABasicAnimation(keyPath: "opacity")
        o.fromValue = 0
        o.toValue = 1
        let g = CAAnimationGroup()
        g.animations = [e, o]
        g.duration = entraChica
        g.timingFunction = funcion(.entraChica)
        g.fillMode = .backwards
        l.add(g, forKey: "ws-llega")
    }

    // MARK: la escala de la capa del contenido
    /// Escalar `s` con `p` (coordenadas de la vista) fijo y luego recorrerse `mas`, para una capa con su ancla donde
    /// AppKit la puso.
    static func transformada(escala s: CGFloat, ancla p: CGPoint, capa l: CALayer, mas: CGPoint = .zero) -> CATransform3D {
        let a = CGPoint(x: l.anchorPoint.x * l.bounds.width, y: l.anchorPoint.y * l.bounds.height)
        var t = CATransform3DMakeTranslation(p.x - a.x + mas.x, p.y - a.y + mas.y, 0)
        t = CATransform3DScale(t, s, s, 1)
        return CATransform3DTranslate(t, a.x - p.x, a.y - p.y, 0)
    }

    /// De la escala de ahora (o `desde`) a `hasta`, con el punto fijo en el nido. Al entrar, termina en la identidad y se
    /// quita sola; al salir, se queda en `hasta` hasta que la ventana se quita (quitarEscala).
    private static func escalar(_ w: NSWindow, hasta: Double, desde: Double?, nido: CGRect?, paso: Paso) {
        guard let v = w.contentView else { return }
        v.wantsLayer = true
        guard let l = v.layer else { return }
        let q = Movimiento.ancla(marco: w.frame, nido: nido)
        let p = v.convert(NSPoint(x: q.x, y: q.y), from: nil)
        let mas = desplazamiento(paso, marco: w.frame, nido: nido)        // (de/hacia el nido: 8 pt al entrar, 6 al salir)
        let fin = hasta == 1 ? CATransform3DIdentity : transformada(escala: CGFloat(hasta), ancla: p, capa: l, mas: mas)
        let inicio: CATransform3D
        if l.animation(forKey: llave) != nil, let pr = l.presentation() { inicio = pr.transform }      // sigue desde donde iba
        else if let d = desde { inicio = transformada(escala: CGFloat(d), ancla: p, capa: l, mas: mas) }
        else { inicio = CATransform3DIdentity }
        let a = CABasicAnimation(keyPath: "transform")
        a.fromValue = NSValue(caTransform3D: inicio)
        a.toValue = NSValue(caTransform3D: fin)
        a.duration = duracion(paso)
        a.timingFunction = funcion(paso)
        if hasta == 1 {
            a.fillMode = .backwards
            a.isRemovedOnCompletion = true
        } else {
            a.fillMode = .forwards
            a.isRemovedOnCompletion = false
        }
        l.add(a, forKey: llave)
    }

    private static func quitarEscala(_ w: NSWindow) {
        w.contentView?.layer?.removeAnimation(forKey: llave)
        w.invalidateShadow()
    }
}
