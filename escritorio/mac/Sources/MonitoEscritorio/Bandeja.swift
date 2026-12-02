// La bandeja de fichas (Monito ronda 2 · bloque P; diseño decidido el 28-nov: B con el medidor R2). Dos ventanitas de la
// app, pegadas al monito y siempre en el mismo lugar (LugarBandeja): la ficha ABIERTA, como globo que le sale al nido
// (sin marco de ventana) y del color de su agente, y, si hay varias, sus cabecitas en columna arriba del nido. Una ficha
// por cada cosa que espera tu clic: lo que quiere hacer el monito (el portero), los permisos de su motor (la página), lo
// que quedó para después y lo que ya hizo. La lógica vive en LogicaBandeja.swift.
//   · Las arma la APP con datos del portero o de la página (TextoFicha); nada de lo que pinta es texto del agente,
//     salvo el DATO del pedido (la dirección, el comando), que va aparte y como dato: escondido de fábrica (también lo
//     delicado) tras un enlace chico («Ver comando», «Ver archivo», «Ver página», «Ver detalle») que lo abre ENTERO,
//     como texto, con su barrita hasta ~120 de alto.
//   · Solo cuentan los clics de una persona (BotonTarjeta: EventoReal.dePersona; por accesibilidad no se aprietan), su
//     botón se activa a los 0.6 s de verse y todo se contesta con UN clic (ya no hay «mantener apretado» ni hay que
//     bajar hasta el final de lo delicado). No toma el teclado ni sale en las fotos.
//   · El diseño (28-nov, con lo que pidió el dueño el 1-dic): arriba, en un renglón chico, el nombre del agente en su
//     color y el medidor de riesgo (3 barritas y su palabra); luego el mensaje, grande y hasta 3 renglones; el enlace del
//     dato; y abajo «Sí» (lleno de su color) y «No» (neutro), grandes y del ancho de la ficha. Las opciones de más, en su
//     renglón aparte y más discretas. Todo va del color de su agente (R1-a); el riesgo, aparte. Sin emojis: lo que no
//     es letra está dibujado aquí.
//   · Al llegar una: el monito brinca y enseña su número (la burbuja: WSMActuar.fichas). ~20 s sin tocarla: se dobla en
//     su cabecita (queda el número y un puntito en la barra de menú). Un clic en el monito o en una cabecita la abre. Al
//     contestar una, se abre sola la que sigue («2 de 5»), con su armado de 0.6 s otra vez.
//   · «Parar» es un botón rojo aparte, que solo se ve mientras algo se está haciendo. Esc Esc sigue parando todo.
import AppKit

extension NSColor {
    /// «#rrggbb» → color (si no se entiende, lavanda).
    static func hex(_ s: String, alpha: CGFloat = 1) -> NSColor {
        var h = s.trimmingCharacters(in: .whitespaces)
        if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let n = UInt32(h, radix: 16) else { return NSColor(red: 0.65, green: 0.58, blue: 1, alpha: alpha) }
        return NSColor(red: CGFloat((n >> 16) & 255) / 255, green: CGFloat((n >> 8) & 255) / 255, blue: CGFloat(n & 255) / 255, alpha: alpha)
    }

    /// Como `color-mix(in srgb, a p, b)` (ColorFicha.mezcla).
    static func mezcla(_ a: String, _ p: Double, _ b: String = ColorFicha.fondo, alpha: CGFloat = 1) -> NSColor {
        let c = ColorFicha.mezcla(a, p, b)
        return NSColor(red: CGFloat(c.r), green: CGFloat(c.g), blue: CGFloat(c.b), alpha: alpha)
    }
}

/// Los colores por tono de antes: los usa todavía la capa del recorrido (el rojo de «Parar» y el ámbar de «Sigo»).
struct PielFicha {
    var raya: NSColor
    var orilla: NSColor
    var boton: NSColor

    static let fondo = NSColor.hex("#1f1f23", alpha: 0.985)
    static let texto = NSColor.hex("#ececf1")
    static let texto2 = NSColor.hex("#b3b3bd")
    static let texto3 = NSColor.hex("#84848f")
    static let rojo = NSColor.hex("#e5534b")

    static func de(_ t: TonoBandeja) -> PielFicha {
        switch t {
        case .lavanda: return PielFicha(raya: .hex("#a594ff"), orilla: NSColor(red: 165 / 255, green: 148 / 255, blue: 1, alpha: 0.36), boton: .hex("#a594ff"))
        case .ambar: return PielFicha(raya: .hex("#e7a43a"), orilla: NSColor(red: 231 / 255, green: 164 / 255, blue: 58 / 255, alpha: 0.38), boton: .hex("#f0bd62"))
        case .coral: return PielFicha(raya: .hex("#f07864"), orilla: NSColor(red: 240 / 255, green: 120 / 255, blue: 100 / 255, alpha: 0.42), boton: .hex("#f08a76"))
        case .menta: return PielFicha(raya: .hex("#3fbf7f"), orilla: NSColor(red: 63 / 255, green: 191 / 255, blue: 127 / 255, alpha: 0.40), boton: .hex("#7fd6ad"))
        }
    }
}

/// La piel de una ficha: todo del color de su agente (R1-a). Como el boceto: el globo es su color al 22 % sobre #1c1d25,
/// su cabecita al 18 % sobre #15161c con su orilla al 55 %, y el enlace del dato («Ver comando») su color al 70 % con blanco.
struct TintaFicha {
    let hex: String
    let agente: NSColor
    let globo: NSColor
    let cabeza: NSColor
    let orilla: NSColor
    let enlace: NSColor
    /// Las letras del «Sí» (relleno de su color): oscuras si su color es claro; si no, claras.
    let tintaClara: Bool

    static let texto = NSColor.hex("#ecebf3")
    /// El mensaje de la ficha: el más claro de todos.
    static let pregunta = NSColor.hex("#f6f5fb")
    static let texto2 = NSColor.hex("#cfcde0")
    static let texto3 = NSColor.hex("#9a9bb0")
    static let dato = NSColor.hex("#e8e6f4")
    static let cajaDato = NSColor(white: 0, alpha: 0.27)
    static let botonNo = NSColor(white: 1, alpha: 0.08)

    init(_ color: String) {
        hex = ColorFicha.rgb(color) == nil ? ColorFicha.deFabrica : color
        agente = .hex(hex)
        globo = .mezcla(hex, 0.22)
        cabeza = .mezcla(hex, 0.18, "#15161c")
        orilla = .hex(hex, alpha: 0.55)
        enlace = .mezcla(hex, 0.70, "#ffffff")
        tintaClara = !ColorFicha.claro(hex)
    }
}

/// Un texto que se aprieta («No», «Ver comando», «Olvidar lo leído»): solo clics de una persona. Con `fondo`, un botón
/// (el «No», neutro y grande); con `flecha`, un enlace con su flechita dibujada (abre o esconde el dato).
final class TextoBoton: NSView {
    enum Flecha { case abajo, arriba }
    let titulo: String
    var color: NSColor
    var tam: CGFloat
    var fondo: NSColor?
    var alto: CGFloat = 28 { didSet { invalidateIntrinsicContentSize() } }
    var radio: CGFloat = 9
    var peso: NSFont.Weight = .semibold
    var flecha: Flecha? { didSet { invalidateIntrinsicContentSize() } }
    var alPulsar: (() -> Void)?
    var alRechazar: (() -> Void)?

    init(_ titulo: String, color: NSColor = TintaFicha.texto, tam: CGFloat = 13, fondo: NSColor? = nil) {
        self.titulo = titulo
        self.color = color
        self.tam = tam
        self.fondo = fondo
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    required init?(coder: NSCoder) { nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func accessibilityPerformPress() -> Bool { false }
    private var atributos: [NSAttributedString.Key: Any] { [.font: NSFont.systemFont(ofSize: tam, weight: peso), .foregroundColor: color] }

    override var intrinsicContentSize: NSSize {
        let s = (titulo as NSString).size(withAttributes: atributos)
        return NSSize(width: ceil(s.width) + (fondo == nil ? 4 : 22) + (flecha == nil ? 0 : 13), height: max(alto, ceil(s.height) + 4))
    }

    override func draw(_ r: NSRect) {
        if let f = fondo {
            f.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: radio, yRadius: radio).fill()
        }
        let s = (titulo as NSString).size(withAttributes: atributos)
        guard let fl = flecha else {
            (titulo as NSString).draw(at: NSPoint(x: bounds.midX - s.width / 2, y: bounds.midY - s.height / 2), withAttributes: atributos)
            return
        }
        // el enlace: su texto a la izquierda y su flechita (hacia abajo: abre; hacia arriba: esconde)
        (titulo as NSString).draw(at: NSPoint(x: 2, y: bounds.midY - s.height / 2), withAttributes: atributos)
        let x = 2 + ceil(s.width) + 5, y = bounds.midY, d: CGFloat = fl == .abajo ? -1.6 : 1.6
        let v = NSBezierPath()
        v.move(to: NSPoint(x: x, y: y - d))
        v.line(to: NSPoint(x: x + 3.5, y: y + d))
        v.line(to: NSPoint(x: x + 7, y: y - d))
        v.lineWidth = 1.5
        v.lineCapStyle = .round
        v.lineJoinStyle = .round
        color.setStroke()
        v.stroke()
    }

    override func mouseUp(with e: NSEvent) {
        guard EventoReal.dePersona(e) else { alRechazar?(); return }
        if bounds.contains(convert(e.locationInWindow, from: nil)) { alPulsar?() }
    }
}

/// El globo de una ficha: su caja del color de su agente y su pico hacia el nido (a 22 pt de su orilla de abajo, o de
/// arriba si el nido está arriba). La esquina de junto al pico va casi recta, como un globo de plática.
final class FondoFicha: NSView {
    var color: NSColor = .hex("#2a2838")
    /// Del lado del nido: «der» o «izq» · «abajo» o «arriba».
    var picoH = "der"
    var picoV = "abajo"
    override var isFlipped: Bool { true }

    override func draw(_ r: NSRect) {
        let p = VistaFicha.pico, w = VistaFicha.ancho
        let x0: CGFloat = picoH == "izq" ? p : 0
        let caja = NSRect(x: x0, y: 0, width: w, height: bounds.height)
        let abajo = picoV == "abajo"
        // radios: 16 en todas, 4 en la esquina de junto al pico
        let chica: (Bool, Bool) = (picoH == "der", abajo)          // (derecha, abajo)
        func radio(_ der: Bool, _ ab: Bool) -> CGFloat { der == chica.0 && ab == chica.1 ? 4 : 16 }
        let g = NSBezierPath()
        let (minX, maxX, minY, maxY) = (caja.minX, caja.maxX, caja.minY, caja.maxY)
        g.move(to: NSPoint(x: minX + radio(false, false), y: minY))
        g.line(to: NSPoint(x: maxX - radio(true, false), y: minY))
        g.appendArc(withCenter: NSPoint(x: maxX - radio(true, false), y: minY + radio(true, false)), radius: radio(true, false), startAngle: 270, endAngle: 0)
        g.line(to: NSPoint(x: maxX, y: maxY - radio(true, true)))
        g.appendArc(withCenter: NSPoint(x: maxX - radio(true, true), y: maxY - radio(true, true)), radius: radio(true, true), startAngle: 0, endAngle: 90)
        g.line(to: NSPoint(x: minX + radio(false, true), y: maxY))
        g.appendArc(withCenter: NSPoint(x: minX + radio(false, true), y: maxY - radio(false, true)), radius: radio(false, true), startAngle: 90, endAngle: 180)
        g.line(to: NSPoint(x: minX, y: minY + radio(false, false)))
        g.appendArc(withCenter: NSPoint(x: minX + radio(false, false), y: minY + radio(false, false)), radius: radio(false, false), startAngle: 180, endAngle: 270)
        g.close()
        color.setFill()
        g.fill()
        // el pico: medio rombo que sale de la orilla, hacia el nido
        let cy = abajo ? caja.maxY - VistaFicha.alturaPico : caja.minY + VistaFicha.alturaPico
        let borde = picoH == "der" ? caja.maxX : caja.minX, s: CGFloat = picoH == "der" ? 1 : -1
        let t = NSBezierPath()
        t.move(to: NSPoint(x: borde - s, y: cy - p))
        t.line(to: NSPoint(x: borde + s * (p - 1.2), y: cy - 1.2))
        t.curve(to: NSPoint(x: borde + s * (p - 1.2), y: cy + 1.2), controlPoint1: NSPoint(x: borde + s * p, y: cy), controlPoint2: NSPoint(x: borde + s * p, y: cy))
        t.line(to: NSPoint(x: borde - s, y: cy + p))
        t.close()
        t.fill()
    }
}

/// R2 · el medidor de riesgo: 3 barritas que suben y se llenan (6, 9 y 12 de alto) y su palabra, en su color. «Terminó»
/// lleva su palomita dibujada.
final class MedidorRiesgo: NSView {
    let riesgo: RiesgoFicha
    private var letra: [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: 11.5, weight: .bold), .foregroundColor: NSColor.hex(riesgo.color)]
    }

    init(_ r: RiesgoFicha) {
        riesgo = r
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        setContentCompressionResistancePriority(.required, for: .horizontal)
        setContentHuggingPriority(.required, for: .horizontal)
        setAccessibilityLabel("Riesgo: " + r.palabra)
    }

    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 16 + 6 + ceil((riesgo.palabra as NSString).size(withAttributes: letra).width), height: 16)
    }

    override func draw(_ r: NSRect) {
        let c = NSColor.hex(riesgo.color), base = bounds.midY - 6
        if riesgo == .termino {
            let v = NSBezierPath()
            v.move(to: NSPoint(x: 2.2, y: base + 12 - 6.4))
            v.line(to: NSPoint(x: 5.6, y: base + 12 - 9.6))
            v.line(to: NSPoint(x: 12.6, y: base + 12 - 2.4))
            v.lineWidth = 2
            v.lineCapStyle = .round
            v.lineJoinStyle = .round
            c.setStroke()
            v.stroke()
        } else {
            for i in 0..<3 {
                let h: CGFloat = [6, 9, 12][i]
                let b = NSRect(x: CGFloat(i) * 6, y: base, width: 4, height: h)
                (i < riesgo.barras ? c : NSColor(white: 1, alpha: 0.15)).setFill()
                NSBezierPath(roundedRect: b, xRadius: 2, yRadius: 2).fill()
            }
        }
        let s = (riesgo.palabra as NSString).size(withAttributes: letra)
        (riesgo.palabra as NSString).draw(at: NSPoint(x: 22, y: bounds.midY - s.height / 2), withAttributes: letra)
    }
}

/// «2 de 5»: la pastilla que asoma arriba del globo cuando hay varias (cambia sola: la ficha no se vuelve a armar).
final class PildoraCuenta: NSView {
    var texto: String { didSet { invalidateIntrinsicContentSize(); needsDisplay = true } }
    private let letra: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.hex("#c9c8d6")]
    init(_ t: String) {
        texto = t
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }
    required init?(coder: NSCoder) { nil }
    override var intrinsicContentSize: NSSize { NSSize(width: ceil((texto as NSString).size(withAttributes: letra).width) + 18, height: 18) }
    override func draw(_ r: NSRect) {
        let p = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 9, yRadius: 9)
        NSColor.hex("#15161c").setFill()
        p.fill()
        NSColor.hex("#34364a").setStroke()
        p.lineWidth = 1
        p.stroke()
        let s = (texto as NSString).size(withAttributes: letra)
        (texto as NSString).draw(at: NSPoint(x: bounds.midX - s.width / 2, y: bounds.midY - s.height / 2), withAttributes: letra)
    }
}

/// La barrita del dato abierto («Ver comando»): delgada y siempre a la vista, sin riel.
final class BarritaDato: NSScroller {
    var tinta = NSColor(white: 1, alpha: 0.35)
    override class var isCompatibleWithOverlayScrollers: Bool { true }
    override class func scrollerWidth(for controlSize: NSControl.ControlSize, scrollerStyle: NSScroller.Style) -> CGFloat { 8 }
    override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {}
    override func drawKnob() {
        let r = rect(for: .knob).insetBy(dx: 2.5, dy: 2)
        guard r.height > 0 else { return }
        tinta.setFill()
        NSBezierPath(roundedRect: r, xRadius: r.width / 2, yRadius: r.width / 2).fill()
    }
    override func draw(_ dirtyRect: NSRect) { drawKnob() }
}

/// La cajita del dato, en letra de máquina: ENTERO y como texto (nunca se interpreta ni se vuelve enlace; el sitio de
/// una dirección, resaltado), con su barrita si no cabe (hasta ~120 de alto). La ficha la esconde de fábrica y la abre
/// su enlace («Ver comando», VerDato).
final class CajaDato: NSView {
    static let letra = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
    static let anchoTexto = VistaFicha.dentro - 16

    init(_ dato: String, sitio: String?, tinta: TintaFicha) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.backgroundColor = TintaFicha.cajaDato.cgColor
        // (se mide con el ancho que de verdad tendrá, junto a su barrita: medido más ancho, un dato que casi cabe
        // quedaba con su último renglón fuera, sin barrita para verlo)
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: CajaDato.anchoTexto - 6, height: 10))
        tv.isEditable = false
        tv.isSelectable = false
        tv.isRichText = false
        tv.isAutomaticLinkDetectionEnabled = false
        tv.drawsBackground = false
        tv.textContainerInset = .zero
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainer?.widthTracksTextView = true
        tv.textStorage?.setAttributedString(CajaDato.texto(dato, sitio: sitio))
        tv.layoutManager?.ensureLayout(for: tv.textContainer!)
        let alto = ceil(tv.layoutManager?.usedRect(for: tv.textContainer!).height ?? 16)
        tv.frame.size.height = alto
        let sv = NSScrollView()
        sv.translatesAutoresizingMaskIntoConstraints = false
        sv.drawsBackground = false
        sv.hasVerticalScroller = true
        sv.scrollerStyle = .legacy
        let b = BarritaDato()
        b.tinta = tinta.enlace.withAlphaComponent(0.75)
        sv.verticalScroller = b
        sv.documentView = tv
        addSubview(sv)
        let h = min(alto, VistaFicha.altoCompleto - 10)
        NSLayoutConstraint.activate([sv.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8), sv.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
                                     sv.topAnchor.constraint(equalTo: topAnchor, constant: 5), sv.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -5),
                                     sv.heightAnchor.constraint(equalToConstant: h)])
        tv.frame.size.width = CajaDato.anchoTexto - 6
        widthAnchor.constraint(equalToConstant: VistaFicha.dentro).isActive = true
    }

    required init?(coder: NSCoder) { nil }

    /// El dato como texto (nunca se interpreta), con su sitio resaltado si es una dirección. Se parte letra por letra:
    /// un comando o una ruta larga no deja huecos.
    static func texto(_ s: String, sitio: String?) -> NSAttributedString {
        let ps = NSMutableParagraphStyle()
        ps.lineBreakMode = .byCharWrapping
        let a = NSMutableAttributedString(string: s, attributes: [.font: letra, .foregroundColor: TintaFicha.dato, .paragraphStyle: ps])
        if let st = sitio, !st.isEmpty, let r = s.range(of: st, options: .caseInsensitive) {
            a.addAttributes([.foregroundColor: TintaFicha.texto, .backgroundColor: NSColor(red: 1, green: 0.56, blue: 0.53, alpha: 0.22),
                             .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)], range: NSRange(r, in: s))
        }
        return a
    }
}

/// La ficha abierta, pintada (28-nov con lo del 1-dic): su agente y su riesgo, el mensaje, el enlace del dato y los
/// botones grandes.
@MainActor
final class VistaFicha: NSView {
    /// El globo: fijo, 276 de ancho.
    static let ancho: CGFloat = 276
    /// Lo que sale su pico hacia el nido, y a qué altura de su orilla.
    static let pico: CGFloat = 8
    static let alturaPico: CGFloat = 22
    /// Lo que asoma «2 de 5» arriba del globo.
    static let arriba: CGFloat = 9
    /// Los botones para contestar («Sí», «No»): grandes y claros, del ancho de la ficha.
    static let altoBoton: CGFloat = 36
    /// Las opciones de más («Hazlo y lo veo», «Sí, y lo demás de esa carpeta»): en su renglón, más discretas.
    static let altoOpcion: CGFloat = 28
    static let relleno: CGFloat = 12
    static let dentro: CGFloat = ancho - 2 * relleno
    /// El mensaje: grande y claro, hasta 3 renglones (lo que no cabe, con «…»; entero en su globito de ayuda).
    static let letraPregunta: CGFloat = 15
    static let renglonesPregunta = 3
    /// El dato abierto: hasta aquí de alto; lo demás, con su barrita.
    static let altoCompleto: CGFloat = 120

    let ficha: FichaBandeja
    let tinta: TintaFicha
    private(set) var principal: BotonTarjeta!
    /// Los demás botones que aprueban algo (los renglones de elegir, «Hazlo y lo veo», «Sí, y lo demás…»): se arman igual.
    private var opciones: [BotonTarjeta] = []
    private var casilla: CasillaTarjeta?
    private var nota: NSTextField?
    /// La cajita del dato (escondida de fábrica).
    private var cajaDato: CajaDato?
    /// (botón, la casilla marcada)
    var alBoton: ((String, Bool) -> Void)?
    var alRechazar: ((String) -> Void)?
    /// «Ver comando» / «Ocultar».
    var alCompleto: (() -> Void)?
    private var cuenta: PildoraCuenta?

    /// `completo`: su dato abierto («Ver comando»). Escondido de fábrica, también lo delicado.
    init(_ f: FichaBandeja, posicion: (n: Int, de: Int)?, lado: Lado, completo: Bool) {
        ficha = f
        tinta = TintaFicha(f.color)
        super.init(frame: NSRect(x: 0, y: 0, width: VistaFicha.ancho + VistaFicha.pico, height: 100))
        translatesAutoresizingMaskIntoConstraints = false
        armar(posicion: posicion, lado: lado, completo: completo)
    }

    required init?(coder: NSCoder) { nil }

    private func etiqueta(_ s: String, _ tam: CGFloat, _ peso: NSFont.Weight = .regular, _ c: NSColor = TintaFicha.texto, renglones: Int = 2) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: s)
        l.font = NSFont.systemFont(ofSize: tam, weight: peso)
        l.textColor = c
        l.maximumNumberOfLines = renglones
        l.lineBreakMode = .byWordWrapping
        l.cell?.truncatesLastVisibleLine = true
        l.preferredMaxLayoutWidth = VistaFicha.dentro
        l.isSelectable = false
        return l
    }

    private func boton(_ b: BotonFicha, primario: Bool) -> BotonTarjeta {
        let x = BotonTarjeta(b.titulo, primario: primario, color: tinta.agente)
        x.alto = VistaFicha.altoBoton
        x.radio = 10
        x.letra = 14
        x.tintaClara = tinta.tintaClara
        x.alPulsar = { [weak self] in self?.pulsado(b.id) }
        x.alRechazar = { [weak self] in self?.rechazado(b.id) }
        return x
    }

    /// Una opción de más: más chica y discreta (sin relleno), en su renglón aparte.
    private func opcion(_ b: BotonFicha) -> BotonTarjeta {
        let x = boton(b, primario: false)
        x.alto = VistaFicha.altoOpcion
        x.radio = 8
        x.letra = 12.5
        return x
    }

    /// Arriba, en un renglón chico: el nombre de su agente en su color y, a la derecha, el medidor de riesgo (R2).
    private func renglonQuien() -> NSView {
        let f = ficha
        let nom = NSTextField(labelWithString: f.nombre)
        nom.font = NSFont.systemFont(ofSize: 12, weight: .bold)
        nom.textColor = tinta.agente
        nom.lineBreakMode = .byTruncatingTail
        nom.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)              // un nombre largo, con «…»
        nom.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)         // se estira él: el medidor, a la derecha
        let quien = NSStackView()
        quien.orientation = .horizontal
        quien.alignment = .centerY
        quien.distribution = .fill
        quien.spacing = 8
        quien.addArrangedSubview(nom)
        quien.addArrangedSubview(MedidorRiesgo(f.riesgo))
        quien.toolTip = f.pie.isEmpty ? nil : f.pie
        quien.widthAnchor.constraint(equalToConstant: VistaFicha.dentro).isActive = true
        return quien
    }

    private func armar(posicion: (n: Int, de: Int)?, lado: Lado, completo: Bool) {
        let f = ficha, x0: CGFloat = lado.h == "izq" ? VistaFicha.pico : 0
        let fondo = FondoFicha()
        fondo.color = tinta.globo
        fondo.picoH = lado.h
        fondo.picoV = lado.v
        fondo.translatesAutoresizingMaskIntoConstraints = false
        addSubview(fondo)
        let pila = NSStackView()
        pila.orientation = .vertical
        pila.alignment = .leading
        pila.spacing = 6
        pila.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pila)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: VistaFicha.ancho + VistaFicha.pico),
            fondo.leadingAnchor.constraint(equalTo: leadingAnchor), fondo.trailingAnchor.constraint(equalTo: trailingAnchor),
            fondo.topAnchor.constraint(equalTo: topAnchor, constant: VistaFicha.arriba), fondo.bottomAnchor.constraint(equalTo: bottomAnchor),
            pila.leadingAnchor.constraint(equalTo: leadingAnchor, constant: x0 + VistaFicha.relleno),
            pila.widthAnchor.constraint(equalToConstant: VistaFicha.dentro),
            pila.topAnchor.constraint(equalTo: fondo.topAnchor, constant: 11), pila.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
        ])
        // «2 de 5», asomando arriba (sin varias, escondida)
        let c = PildoraCuenta(posicion.map { "\($0.n) de \($0.de)" } ?? "")
        c.isHidden = posicion == nil
        addSubview(c)
        NSLayoutConstraint.activate([c.topAnchor.constraint(equalTo: topAnchor), c.leadingAnchor.constraint(equalTo: leadingAnchor, constant: x0 + 12)])
        cuenta = c
        // arriba, en un renglón chico: su agente en su color y el medidor de riesgo
        let quien = renglonQuien()
        pila.addArrangedSubview(quien)
        pila.setCustomSpacing(5, after: quien)
        // luego, el mensaje: grande y claro, hasta 3 renglones (entero, en su globito de ayuda)
        let q = etiqueta(f.titulo, VistaFicha.letraPregunta, .semibold, TintaFicha.pregunta, renglones: VistaFicha.renglonesPregunta)
        q.toolTip = f.titulo
        pila.addArrangedSubview(q)
        if let l = f.leyo {
            pila.addArrangedSubview(etiqueta(l, 11.5, .bold, .hex(RiesgoFicha.delicado.color)))
        }
        if f.puedeOlvidar {
            let o = TextoBoton("Olvidar lo leído", color: TintaFicha.texto3, tam: 11.5)
            o.peso = .regular
            o.alto = 18
            o.alPulsar = { [weak self] in self?.pulsado("olvidar") }
            o.alRechazar = { [weak self] in self?.rechazado("olvidar") }
            pila.addArrangedSubview(o)
        }
        // el dato (el comando, la ruta, la dirección, el borrador; lo que se tocaría): escondido de fábrica, también lo
        // delicado. Su enlace va DEBAJO de la cajita: la ficha está pegada abajo (al nido), así que al abrirse crece
        // hacia arriba y ni el enlace ni los botones se mueven bajo tu cursor (con el nido arriba, bajan juntos)
        let dato = f.dato
        if !dato.isEmpty {
            let caja = CajaDato(dato, sitio: f.detalleTipo == "url" ? f.sitio : nil, tinta: tinta)
            caja.isHidden = !completo
            pila.setCustomSpacing(8, after: pila.arrangedSubviews.last!)
            pila.addArrangedSubview(caja)
            pila.setCustomSpacing(3, after: caja)
            cajaDato = caja
            let v = TextoBoton(completo ? VerDato.ocultar : f.verDato, color: tinta.enlace, tam: 12.5)
            v.peso = .medium
            v.alto = 20
            v.flecha = completo ? .arriba : .abajo
            v.setAccessibilityLabel(completo ? VerDato.ocultar : f.verDato)
            v.alPulsar = { [weak self] in self?.alCompleto?() }
            v.alRechazar = { [weak self] in self?.rechazado("ver") }
            pila.addArrangedSubview(v)
        }
        // fichas de trabajo (carril 6) para elegir: cada archivo es un botón (tu toque elige y aprueba)
        if f.elige {
            for r in f.renglones {
                let o = BotonTarjeta(r.titulo, color: tinta.agente)
                o.alto = VistaFicha.altoBoton
                o.radio = 10
                o.letra = 13
                o.activo = f.armaMs <= 0
                o.alPulsar = { [weak self] in self?.pulsado("r:" + r.id) }
                o.alRechazar = { [weak self] in self?.rechazado("r:" + r.id) }
                o.widthAnchor.constraint(equalToConstant: VistaFicha.dentro).isActive = true
                opciones.append(o)
                pila.addArrangedSubview(o)
                if !r.detalle.isEmpty {
                    let d = etiqueta(r.detalle, 11, .regular, TintaFicha.texto3, renglones: 1)
                    d.lineBreakMode = .byTruncatingMiddle
                    pila.setCustomSpacing(2, after: o)
                    pila.addArrangedSubview(d)
                }
            }
        }
        if let c = f.casilla {
            let k = CasillaTarjeta(c)
            k.marcada = f.casillaMarcada
            k.color = tinta.agente
            k.resaltada = f.resaltarCasilla
            k.alRechazar = { [weak self] in self?.rechazado("casilla") }
            k.widthAnchor.constraint(equalToConstant: VistaFicha.dentro).isActive = true
            k.ancho = VistaFicha.dentro                      // (un texto largo baja de renglón; no se corta)
            casilla = k
            pila.addArrangedSubview(k)
        }
        // abajo, los botones para contestar: «Sí» (lleno, de su color) y «No» (neutro), igual de altos y del ancho de la
        // ficha. Si la palabra de uno no cabe en la mitad, uno arriba del otro: nunca se salen
        let b = boton(f.principal, primario: true)
        b.activo = f.armaMs <= 0
        principal = b
        var dos: [NSView] = []
        if !f.principal.id.isEmpty { dos.append(b) }
        if f.conNo {
            let x = TextoBoton(f.noTitulo, color: TintaFicha.texto, tam: 14, fondo: TintaFicha.botonNo)
            x.peso = .medium
            x.alto = VistaFicha.altoBoton
            x.radio = 10
            x.alPulsar = { [weak self] in self?.pulsado("no") }
            x.alRechazar = { [weak self] in self?.rechazado("no") }
            dos.append(x)
        }
        if !dos.isEmpty {
            let mitad = (VistaFicha.dentro - 8) / 2
            let fila = NSStackView(views: dos)
            fila.orientation = dos.allSatisfy { $0.intrinsicContentSize.width <= mitad } ? .horizontal : .vertical
            fila.distribution = .fillEqually
            fila.spacing = 8
            fila.widthAnchor.constraint(equalToConstant: VistaFicha.dentro).isActive = true
            if fila.orientation == .vertical { dos.forEach { $0.widthAnchor.constraint(equalToConstant: VistaFicha.dentro).isActive = true } }
            pila.setCustomSpacing(12, after: pila.arrangedSubviews.last!)
            pila.addArrangedSubview(fila)
        }
        // las opciones de más («Hazlo y lo veo», «Sí, y lo demás de esa carpeta», «Ver una por una»): aparte y discretas
        var mas: [NSView] = []
        if let s = f.tercero { let x = opcion(s); x.activo = f.armaMs <= 0; opciones.append(x); mas.append(x) }
        if let s = f.segundo {
            let x = opcion(s)
            if s.id != "sueltas" { x.activo = f.armaMs <= 0; opciones.append(x) }        // lo que aprueba, se arma
            mas.append(x)
        }
        if !mas.isEmpty {
            let ancho = mas.reduce(CGFloat(0)) { $0 + $1.intrinsicContentSize.width } + CGFloat(mas.count - 1) * 6
            let fila = NSStackView(views: mas)
            fila.orientation = ancho > VistaFicha.dentro ? .vertical : .horizontal
            fila.alignment = .leading
            fila.spacing = 6
            pila.setCustomSpacing(8, after: pila.arrangedSubviews.last!)
            pila.addArrangedSubview(fila)
        }
        // en chico, solo cuando importa: un clic que no contó
        let n = etiqueta("", 11, .regular, TintaFicha.texto3, renglones: 3)
        n.isHidden = true
        nota = n
        pila.addArrangedSubview(n)
    }

    /// El armado: los botones que aprueban se activan a los 0.6 s de verse (`visto`: desde cuándo se ve abierta), igual
    /// para todas (ArmadoFicha).
    func latido(visto: Date, ahora: Date) {
        guard !principal.activo else { return }
        let ms = ahora.timeIntervalSince(visto) * 1000
        if ArmadoFicha.armada(ms: ms, armaMs: ficha.armaMs) {
            principal.activo = true; principal.progreso = 0; opciones.forEach { $0.activo = true }
        } else { principal.progreso = CGFloat(ms / Double(max(1, ficha.armaMs))) }
    }

    /// Abriste su dato: entra con un desvanecido corto (solo opacidad: nada se mueve bajo tu clic).
    func entraDato() {
        guard let c = cajaDato, !c.isHidden else { return }
        c.alphaValue = 0
        NSAnimationContext.runAnimationGroup { x in
            x.duration = Movimiento.duracion(.entraChica, quieto: Movimiento.quietoSistema)
            x.timingFunction = Movimiento.funcion(.entraChica)
            c.animator().alphaValue = 1
        }
    }

    private func pulsado(_ id: String) {
        // el principal, nunca antes de armarse
        if id == ficha.principal.id, !principal.activo { return }
        if id.hasPrefix("r:"), !principal.activo { return }
        if id == ficha.tercero?.id, !principal.activo { return }
        if id == ficha.segundo?.id, id != "sueltas", !principal.activo { return }
        alBoton?(id, casilla?.marcada ?? false)
    }

    private func rechazado(_ boton: String) {
        nota?.stringValue = "Ese clic no vino de tu mouse ni de tu trackpad: no cuenta."
        nota?.isHidden = false
        alRechazar?(boton)
    }

    /// «2 de 5» cambió (llegó otra, contestaste una): solo su pastilla.
    func posicion(_ p: (n: Int, de: Int)?) {
        cuenta?.isHidden = p == nil
        if let p = p { cuenta?.texto = "\(p.n) de \(p.de)" }
    }

    /// Solo la copia de prueba y las fotos: como si ya se hubiera armado.
    func armarYa() { principal.activo = true; principal.progreso = 0; opciones.forEach { $0.activo = true } }
    var casillaMarcada: Bool { casilla?.marcada ?? false }
}

/// Una cabecita: el monito de su agente (su forma y su color) en su cuadrito; la de la ficha abierta, con su anillo.
final class Cabecita: NSView {
    static let lado: CGFloat = 56                         // 50 de cuadrito + el anillo
    let ficha: FichaBandeja?
    let tinta: TintaFicha
    let forma: String
    let elegida: Bool
    /// «+N» (sin ficha).
    let mas: Int
    var alPulsar: (() -> Void)?
    var alRechazar: (() -> Void)?
    override var isFlipped: Bool { true }

    init(_ f: FichaBandeja?, forma: String, elegida: Bool, mas: Int = 0) {
        ficha = f
        tinta = TintaFicha(f?.color ?? ColorFicha.deFabrica)
        self.forma = forma
        self.elegida = elegida
        self.mas = mas
        super.init(frame: NSRect(x: 0, y: 0, width: Cabecita.lado, height: Cabecita.lado))
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([widthAnchor.constraint(equalToConstant: Cabecita.lado), heightAnchor.constraint(equalToConstant: Cabecita.lado)])
        toolTip = f.map { $0.nombre + ": " + $0.titulo } ?? "\(mas) más"
        setAccessibilityLabel(toolTip)
    }

    required init?(coder: NSCoder) { nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func accessibilityPerformPress() -> Bool { false }

    override func draw(_ r: NSRect) {
        let caja = bounds.insetBy(dx: 3, dy: 3)
        let p = NSBezierPath(roundedRect: caja.insetBy(dx: 0.5, dy: 0.5), xRadius: 15, yRadius: 15)
        if ficha == nil {
            NSColor.hex("#15161c").setFill()
            p.fill()
            NSColor.hex("#5b5e70").setStroke()
            p.lineWidth = 1
            p.setLineDash([4, 3], count: 2, phase: 0)
            p.stroke()
            let a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .heavy), .foregroundColor: TintaFicha.texto]
            let t = "+\(mas)", s = (t as NSString).size(withAttributes: a)
            (t as NSString).draw(at: NSPoint(x: bounds.midX - s.width / 2, y: bounds.midY - s.height / 2), withAttributes: a)
            return
        }
        tinta.cabeza.setFill()
        p.fill()
        tinta.orilla.setStroke()
        p.lineWidth = 1
        p.stroke()
        if elegida {
            let anillo = NSBezierPath(roundedRect: caja.insetBy(dx: -1.25, dy: -1.25), xRadius: 16.25, yRadius: 16.25)
            anillo.lineWidth = 2.5
            tinta.agente.setStroke()
            anillo.stroke()
        }
        // su monito, a 30: la silueta de la página (viewBox 2 4 96 94) y sus dos ojos de pastilla
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let k: CGFloat = 30 / 96
        ctx.saveGState()
        ctx.translateBy(x: bounds.midX - 15 - 2 * k, y: bounds.midY - 94 * k / 2 - 4 * k)
        ctx.scaleBy(x: k, y: k)
        ctx.addPath(FormaMonito.camino(forma))
        ctx.setFillColor(tinta.agente.cgColor)
        ctx.fillPath()
        let ojo = ColorFicha.claro(tinta.hex) || !["#3b82f6", "#8b5cf6"].contains(tinta.hex.lowercased()) ? NSColor.hex("#231b2c") : NSColor.white
        ctx.setFillColor(ojo.cgColor)
        for x in FormaMonito.ojosX {
            let o = CGRect(x: x - FormaMonito.ojo.width / 2, y: FormaMonito.ojosY(forma) - FormaMonito.ojo.height / 2,
                           width: FormaMonito.ojo.width, height: FormaMonito.ojo.height)
            ctx.addPath(CGPath(roundedRect: o, cornerWidth: o.width / 2, cornerHeight: o.width / 2, transform: nil))
        }
        ctx.fillPath()
        ctx.restoreGState()
    }

    override func mouseUp(with e: NSEvent) {
        guard EventoReal.dePersona(e) else { alRechazar?(); return }
        if bounds.contains(convert(e.locationInWindow, from: nil)) { alPulsar?() }
    }
}

/// La bandeja en la app: su estado (Bandeja), sus dos ventanitas (la ficha abierta y las cabecitas) y lo que pasa con
/// cada botón.
@MainActor
final class BandejaApp {
    unowned let monito: Monito
    private(set) var estado = Bandeja()
    var ajustes = AjustesBandeja()
    /// ¿Algo se está haciendo ahora? (entonces sale «Parar») · qué hace «Parar»
    var corriendo: () -> Bool = { false }
    var alParar: () -> Void = {}
    /// Un clic que no vino de una persona (lo anota Actuar en la bitácora).
    var clicRechazado: ((String, String) -> Void)?
    /// Los agentes como los ves: id → (nombre, color, forma de su monito).
    private(set) var agentes: [String: (nombre: String, color: String, forma: String)] = [:]
    /// Lo que hace cada ficha con su botón: (botón, casilla marcada).
    private var acciones: [String: (String, Bool) -> Void] = [:]
    private let panel: PanelTarjeta
    private let panelCola: PanelTarjeta
    /// La ficha abierta (una sola), por su id.
    private(set) var vistas: [String: VistaFicha] = [:]
    /// Desde cuándo se ve abierta (su armado de 0.6 s vuelve a empezar cada vez que se abre).
    private(set) var vistoDesde: [String: Date] = [:]
    /// Las que tienen su dato abierto («Ver comando»): al volver a pintarse, siguen abiertas.
    private var completos: Set<String> = []
    /// Lo que se publicó (para la copia de prueba: Actuar.swift).
    var alPublicar: (([String: Any]) -> Void)?
    private var reloj: Timer?
    private var pintado = ""
    private var ultimoMarco = CGRect.zero
    private var ultimoMarcoCola = CGRect.zero
    private var habiaCorriendo = false
    /// Lo que está pintado ahora (no se vuelve a armar si no cambió: nada se redibuja entero).
    private var pintadaFicha: (f: FichaBandeja?, clave: String)?
    private var pintadaCola = ""
    /// Las cabecitas que se ven (por ficha, en orden): para saber si solo llegaron otras.
    private var cabezasPintadas: [String] = []
    /// La ventanita de la ficha tiene algo que enseñar (la ficha abierta o «Parar»).
    private var conFicha = false
    /// A2 · los dos modos (la píldora, el fantasma, el aviso «hice X» y su repetición): Modos.swift.
    private(set) var modos: ModosApp!
    /// C3 · la bolita escondida (visible.json = false): nada de la bandeja en pantalla, salvo mientras algo se está
    /// HACIENDO (que «Parar» siempre esté a la mano). El número y el puntito de la barra de menú siguen diciendo que algo
    /// espera. Al volver a verse, todo se pinta de nuevo (doblado) y lo que aprueba se vuelve a armar desde que se ve.
    var escondida = false {
        didSet {
            guard escondida != oldValue else { return }
            pintadaFicha = nil
            pintadaCola = ""
            vistoDesde = [:]
            repintar()
        }
    }

    /// Lo que la bandeja tiene a la vista o está por enseñar (la ficha o «Parar», y la columna de cabecitas), en AppKit:
    /// las marcas de un recorrido no se pintan encima (Recorrido.swift · zonasEnPantalla).
    var marcosALaVista: [CGRect] {
        var r: [CGRect] = []
        if conFicha { r.append(panel.frame) }
        if !escondida, !estado.cola().cabezas.isEmpty { r.append(panelCola.frame) }
        return r
    }

    private static func panelNuevo(_ titulo: String) -> PanelTarjeta {
        let panel = PanelTarjeta(contentRect: NSRect(x: 0, y: 0, width: VistaFicha.ancho + VistaFicha.pico, height: 100),
                                 styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // sin marco de ventana: el globo se dibuja solo, sobre lo transparente
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .modalPanel
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.sharingType = .none                 // fuera de las fotos de la pantalla
        panel.title = titulo
        return panel
    }

    init(monito: Monito) {
        self.monito = monito
        panel = BandejaApp.panelNuevo("Workspace Compañero · fichas")
        panelCola = BandejaApp.panelNuevo("Workspace Compañero · te esperan")
        if monito.op.fantasma {
            for p in [panel, panelCola] { p.alphaValue = 0.02; p.ignoresMouseEvents = true }
        }
        reloj = Timer.scheduledTimer(withTimeInterval: 1.0 / 15.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.latido() }
        }
        modos = ModosApp(monito: monito)
    }

    /// ¿Algo se está haciendo? (la mano, la banda… o el fantasma de A2 en vuelo): entonces sale «Parar».
    private var corre: Bool { corriendo() || modos.enVuelo }

    func nombre(_ a: String) -> String { agentes[a]?.nombre ?? a }
    func color(_ a: String) -> String { agentes[a]?.color ?? "#8b5cf6" }
    func forma(_ a: String) -> String { agentes[a]?.forma ?? "bolita" }

    func agentesLlegaron(_ lista: [(id: String, nombre: String, color: String, forma: String)]) {
        agentes = Dictionary(lista.map { ($0.id, (nombre: $0.nombre, color: $0.color, forma: $0.forma)) }, uniquingKeysWith: { x, _ in x })
        DispatchQueue.main.async { [weak self] in self?.modos.agentesLlegaron() }       // (cuando Actuar ya los tiene)
    }

    // MARK: poner y quitar

    /// Llega (o cambia) una ficha, con lo que hace su botón. Una nueva: el monito brinca y, si lo prendiste, suena.
    /// `desplegar` false: ya la viste (lo que pedía en el chat que cerraste): llega doblada, sin brinco.
    func poner(_ f: FichaBandeja, desplegar: Bool = true, _ accion: @escaping (String, Bool) -> Void) {
        acciones[f.id] = accion
        let r = estado.poner(f, ahora: Date(), desplegar: desplegar)
        if r == .nueva, desplegar { llego(1) }
        if r != .igual { repintar() }
    }

    /// 30-nov · los toques que no has visto (encargos que terminaron o te necesitan, respuestas que llegaron con el chat
    /// cerrado): los cuenta la burbuja (op «toques») y van al puntito de la barra de menú, también escondido.
    var toques = 0 {
        didSet { if toques != oldValue { monito.puntoEnBarra(punto) } }
    }

    /// El puntito de la barra de menú: lo que te espera y no está a la vista (PuntoBarra).
    var punto: Int { PuntoBarra.cuantas(fichas: estado.cuenta, plegada: estado.plegada, escondida: escondida, toques: toques) }

    func quitar(_ id: String) {
        acciones[id] = nil
        vistoDesde[id] = nil
        completos.remove(id)
        if estado.quitar(id) != nil { repintar() }
    }

    func ficha(_ id: String) -> FichaBandeja? { estado.ficha(id) }

    /// La misma ficha con otro texto (una propuesta que venció): cambia en su lugar, con su mismo botón.
    func cambiar(_ f: FichaBandeja) {
        guard estado.ficha(f.id) != nil else { return }
        if estado.poner(f, ahora: Date()) != .igual { repintar() }
    }

    /// Apretaste su botón sin marcar la casilla que hace falta: la ficha la resalta (y no pasa nada).
    func resaltarCasilla(_ id: String) {
        guard var f = estado.ficha(id), f.casilla != nil, !f.resaltarCasilla else { return }
        f.resaltarCasilla = true
        cambiar(f)
    }

    private func llego(_ n: Int) {
        monito.jsManos("WSMActuar.fichaLlego()")                  // el brinco de «te necesita»
        if ajustes.sonido, !monito.op.fantasma, let s = NSSound(named: "Tink") {
            s.volume = 0.25
            s.play()
        }
    }

    /// «Atlas te pregunta · [Contestar]»: su pregunta está en su chat (la ficha no lleva texto del agente); aquí cuenta
    /// en el número y te lleva a contestarla. La pide la burbuja (op «pide»): solo con el chat de ese agente cerrado, una
    /// vez; `ya`: la viste en el chat que cerraste (llega doblada).
    func pregunta(agente a: String, hay: Bool, ya: Bool = false) {
        let id = "q:" + a
        guard hay else { quitar(id); return }
        if estado.ficha(id) != nil { return }
        poner(TextoFicha.pregunta(agente: a, nombre: nombre(a), color: color(a), ahora: Date()), desplegar: !ya) { [weak self] boton, _ in
            guard let self = self else { return }
            self.quitar(id)
            if boton == "contestar" { self.monito.contestarPregunta(a) }
        }
    }

    // MARK: los permisos de su motor (el evento «fichas» del puente)

    func deMotor(_ o: [String: Any]) {
        guard let e = PermisoMotor.evento(o) else { return }
        let ahora = Date(), a = e.agente, n = nombre(a), c = color(a)
        var fs = e.esperan.map { TextoFicha.deMotor($0, agente: a, nombre: n, color: c, motor: e.motor, despues: false, ahora: ahora) }
        fs += e.despues.map { TextoFicha.deMotor($0, agente: a, nombre: n, color: c, motor: e.motor, despues: true, ahora: ahora) }
        if e.interrumpidos > 0 { fs.append(TextoFicha.interrumpida(e.interrumpidos, agente: a, nombre: n, color: c, ahora: ahora)) }
        for f in fs { acciones[f.id] = { [weak self] boton, _ in self?.botonDeMotor(f.id, boton) } }
        let nuevas = estado.ponerDeMotor(agente: a, fs, ahora: ahora)
        if nuevas > 0 { llego(nuevas) }
        repintar()
    }

    /// Un botón de una ficha de su motor (o de su grupo): se contesta por el puente, como hoy la tarjeta de la burbuja.
    private func botonDeMotor(_ id: String, _ boton: String) {
        let ms = estado.miembros(id)
        guard let p = ms.first else { return }
        if boton == "sueltas" { if let k = Bandeja.claveGrupo(p) { estado.soltar(k) }; repintar(); return }
        if p.id.hasPrefix("mi:") {                                 // lo que cortó un reinicio
            if boton == "otra_vez" { monito.mandarAlPuente(["op": "mandar", "agente": p.agente, "texto": TextoFicha.otraVez(p), "sin_contexto": true]) }
            estado.quitar(p.id)
            repintar()
            return
        }
        let ids = ms.flatMap { $0.deMotor }
        if p.estado == .despues {
            let d = boton == "no" ? "negar" : "permitir"
            guard boton == "no" || boton == "despues" || boton == "todas" else { return }
            monito.mandarAlPuente(["op": "permiso_despues", "agente": p.agente, "ids": ids, "decision": d])
        } else {
            let d: String
            switch boton {
            case "permitir", "todas": d = "permitir"
            case "permitir_turno": d = "permitir_turno"
            case "no": d = "negar"
            default: return
            }
            for pid in ids { monito.mandarAlPuente(["op": "permiso", "agente": p.agente, "id": pid, "decision": d]) }
        }
        for m in ms { estado.quitar(m.id); acciones[m.id] = nil }
        repintar()
    }

    // MARK: lo que haces

    /// Un botón de una ficha (o del grupo). `persona`: el clic vino de una persona (lo revisó su botón).
    func boton(_ id: String, _ boton: String, casilla: Bool) {
        estado.tocar(ahora: Date())
        if id.hasPrefix("g:") { botonDeMotor(id, boton); return }
        acciones[id]?(boton, casilla)
    }

    /// Un clic en una cabecita (o en «+N»): se abre esa ficha, con su armado de 0.6 s.
    func abrir(_ id: String) {
        guard estado.abrir(id, ahora: Date()) else { return }
        repintar()
    }

    /// Un clic en el monito (E2-a): con algo pendiente y doblada, se despliega. → true si eso hizo (no abre la barra).
    func clicEnMonito() -> Bool {
        guard ClicMonito.que(pendientes: estado.cuenta, plegada: estado.plegada) == .desplegar else { return false }
        _ = estado.desplegar(ahora: Date())
        vistoDesde = [:]
        repintar()
        return true
    }

    /// Guardaste al Compañero (Monito.guardarTodo): su ficha se dobla en su cabecita (no se pierde: un clic en ella o en
    /// el monito la vuelve a abrir). Lo mismo que hace sola a los 20 s.
    func plegar() {
        guard !estado.plegada else { return }
        estado.plegar()
        vistoDesde = [:]
        repintar()
    }

    /// Lo que pide la burbuja (el chat grande): un botón de una ficha. Lo que aprueba algo solo vale si hubo un clic de
    /// una persona en el monito hace un instante (`reciente`) y la ficha ya estaba armada; lo coral (delicado), solo en
    /// su ficha de la app.
    /// Lo último publicado (el número, si está doblada y las fichas): la ventana del chat grande lo pide al abrir.
    var publicado: String? { pintado.isEmpty ? nil : BandejaApp.jsFichas(pintado) }
    /// La página de la ventana puede no tener las manos montadas todavía: se le habla con cuidado.
    static func jsFichas(_ k: String) -> String { "typeof WSMActuar!=='undefined'&&WSMActuar.fichas(\(k))" }

    func deLaBurbuja(_ d: [String: Any], reciente: Bool) {
        if (d["op"] as? String) == "ficha_modo" { modos.deLaBurbuja(d); return }      // la píldora «Callado | Míralo»
        guard let id = d["id"] as? String, let b = d["boton"] as? String else { return }
        if (d["op"] as? String) == "ficha_ver" {
            // «Ver junto al monito»: se abre ESA ficha (o, sin id, la que estaba)
            if !id.isEmpty { _ = estado.abrir(id, ahora: Date()) }
            _ = estado.desplegar(ahora: Date())
            repintar()
            return
        }
        guard let f = estado.vista().first(where: { $0.id == id }) ?? estado.ficha(id) else { return }
        // («miralo» solo repite el fantasma: no hace nada de verdad)
        let inocuo = ["no", "cerrar", "sueltas", "miralo"].contains(b)
        if !inocuo {
            let armada = Date().timeIntervalSince(f.llego) * 1000 >= Double(f.armaMs)
            // lo coral (delicado) y lo que trae casilla (la primera vez, «no me preguntes») solo en su ficha de la app
            if f.tono == .coral || f.casilla != nil || !f.renglones.isEmpty || !reciente || !armada {
                if !reciente { clicRechazado?(id, b) }
                _ = estado.abrir(id, ahora: Date())                // se contesta en su ficha, junto al monito
                _ = estado.desplegar(ahora: Date())
                repintar()
                return
            }
        }
        guard b == "no" || b == f.principal.id || b == f.segundo?.id || b == f.tercero?.id else { return }
        boton(id, b, casilla: false)
    }

    // MARK: pintar

    private func latido() {
        let ahora = Date(), raton = NSEvent.mouseLocation
        let encima = [panel, panelCola].contains { $0.isVisible && $0.frame.insetBy(dx: -6, dy: -6).contains(raton) }
        if encima, !monito.op.fantasma { estado.tocar(ahora: ahora) }
        let corre = self.corre
        if estado.tic(ahora: ahora) || corre != habiaCorriendo {
            habiaCorriendo = corre
            repintar()
        } else {
            if panel.isVisible { for (id, v) in vistas { v.latido(visto: vistoDesde[id] ?? ahora, ahora: ahora) } }
            colocar()
        }
    }

    /// El número del monito, el puntito de la barra de menú y lo que la burbuja necesita para pintarlas (WSFichas).
    private func publicar(_ ts: [FichaBandeja]) {
        let o: [String: Any] = ["n": estado.cuenta, "plegada": estado.plegada, "fichas": ts.map { $0.json() }]
        let k = Permisos.json(o)
        if k != pintado {
            pintado = k
            monito.jsManos("WSMActuar.fichas(\(k))")
            monito.entregas?.ventana?.js(BandejaApp.jsFichas(k))     // junto5: la columna «Te esperan» del chat grande
        }
        monito.puntoEnBarra(PuntoBarra.cuantas(fichas: estado.cuenta, plegada: estado.plegada, escondida: escondida, toques: toques))
        alPublicar?(o)
    }

    func repintar() {
        let ahora = Date(), v = estado.vista()
        publicar(v)
        let abierta = estado.laAbierta
        if let f = abierta {
            if vistoDesde[f.id] == nil { vistoDesde = [f.id: ahora] }
            vistoDesde = vistoDesde.filter { $0.key == f.id }
        } else { vistoDesde = [:] }
        let ids = Set(v.map { $0.id })
        completos = completos.filter { ids.contains($0) }
        pintarFicha(abierta, corre: corre, ahora: ahora)
        pintarCola()
        colocar()
        if !monito.op.foto.isEmpty {
            let f = monito.op.foto
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.foto(f + "_bandeja.png") }
        }
    }

    /// La ficha abierta (y «Parar», mientras algo se hace). Si no cambió, no se vuelve a armar.
    private func pintarFicha(_ f: FichaBandeja?, corre: Bool, ahora: Date) {
        let pos = f == nil ? nil : estado.posicion()
        let completo = f.map { completos.contains($0.id) } ?? false
        let clave = [completo ? "c" : "", corre ? "p" : "", monito.lado.h, monito.lado.v].joined(separator: "|")
        if let p = pintadaFicha, p.f == f, p.clave == clave {
            if let f = f { vistas[f.id]?.posicion(pos) }                      // («2 de 5»: solo su pastilla)
            return
        }
        let antes = pintadaFicha?.f?.id
        pintadaFicha = (f, clave)
        guard (f != nil && !escondida) || corre else {
            vistas = [:]
            conFicha = false
            // se va hacia el nido (se dobló en su cabecita, se contestó o se escondió todo): su salida y luego fuera; si
            // llega otra mientras se va, se queda y la nueva entra en su lugar (Movimiento: un turno por ventana)
            Movimiento.salir(panel, hacia: monito.nidoActual) { [weak self] in self?.panel.orderOut(nil) }
            return
        }
        // lo que se veía (otra ficha o «Parar»), para el relevo: la foto se toma antes de cambiar el contenido
        let foto = f != nil && f?.id != antes ? Movimiento.foto(panel) : nil
        conFicha = true
        let pila = NSStackView()
        pila.orientation = .vertical
        pila.alignment = monito.lado.h == "der" ? .trailing : .leading
        pila.spacing = 8
        pila.translatesAutoresizingMaskIntoConstraints = false
        vistas = [:]
        let parar = corre ? filaParar() : nil
        if let p = parar, monito.lado.v == "abajo" { pila.addArrangedSubview(p) }
        if let f = f, !escondida {
            let k = VistaFicha(f, posicion: pos, lado: monito.lado, completo: completo)
            k.alBoton = { [weak self] b, c in self?.boton(f.id, b, casilla: c) }
            k.alRechazar = { [weak self] b in self?.clicRechazado?(f.id, b) }
            k.alCompleto = { [weak self] in
                // (su ficha está pegada abajo, al nido: crece hacia arriba y sus botones se quedan donde estaban)
                guard let self = self else { return }
                let abre = !self.completos.contains(f.id)
                if abre { self.completos.insert(f.id) } else { self.completos.remove(f.id) }
                self.estado.tocar(ahora: Date())
                self.repintar()
                if abre { self.vistas[f.id]?.entraDato() }
            }
            k.latido(visto: vistoDesde[f.id] ?? ahora, ahora: ahora)
            vistas[f.id] = k
            pila.addArrangedSubview(k)
        }
        if let p = parar, monito.lado.v != "abajo" { pila.addArrangedSubview(p) }
        let caja = NSView()
        caja.addSubview(pila)
        NSLayoutConstraint.activate([pila.leadingAnchor.constraint(equalTo: caja.leadingAnchor), pila.trailingAnchor.constraint(equalTo: caja.trailingAnchor),
                                     pila.topAnchor.constraint(equalTo: caja.topAnchor), pila.bottomAnchor.constraint(equalTo: caja.bottomAnchor)])
        panel.contentView = caja
        caja.layoutSubtreeIfNeeded()
        let t = pila.fittingSize
        panel.setContentSize(NSSize(width: max(t.width, VistaFicha.ancho + VistaFicha.pico), height: ceil(t.height)))
        ultimoMarco = .zero
        colocar()
        monito.ventanasCambiaron()                     // antes de verse: ninguna marca de un recorrido queda encima
        if let foto = foto {
            // la siguiente («2 de 5») donde estaba la otra: relevo, solo opacidad (nada se mueve bajo tu clic)
            panel.orderFrontRegardless()
            Movimiento.relevo(foto, en: panel)
        } else {
            // una ficha que llega crece desde el nido y aparece (Movimiento.entra); ya a la vista, nada se vuelve a
            // animar (el «Ver comando» o «Parar» de la misma ficha cambian en su lugar)
            Movimiento.entrar(panel, desde: monito.nidoActual) { panel.orderFrontRegardless() }
        }
    }

    private func filaParar() -> NSView {
        // «Parar»: rojo y aparte; solo mientras algo se está haciendo (E2-a). Esc Esc también para todo.
        let p = BotonTarjeta("■  Parar", primario: true, color: PielFicha.rojo)
        p.alto = 32
        p.radio = 16
        p.letra = 13.5
        p.tintaClara = true
        p.alPulsar = { [weak self] in self?.modos.parar("el botón Parar"); self?.alParar() }
        p.alRechazar = { [weak self] in self?.clicRechazado?("parar", "parar") }
        let esc = NSTextField(labelWithString: "Esc Esc")
        esc.textColor = TintaFicha.texto3
        esc.font = NSFont.systemFont(ofSize: 11.5)
        let fila = NSStackView(views: [esc, p])
        fila.spacing = 8
        return fila
    }

    /// Las cabecitas, en columna junto al nido (la primera, la más cerca). Si no cambiaron, no se vuelven a armar.
    private func pintarCola() {
        let c = estado.cola(), lado = monito.lado
        let elegida = estado.plegada ? nil : estado.abierta
        let clave = c.cabezas.map { $0.id + "·" + $0.color + "·" + forma($0.agente) + ($0.id == elegida ? "·sel" : "") }.joined(separator: "|")
            + "|+\(c.mas)|" + lado.v
        let aLaVista = panelCola.isVisible && !Movimiento.saliendo(panelCola)
        if clave == pintadaCola, aLaVista == !c.cabezas.isEmpty { return }
        pintadaCola = clave
        guard !c.cabezas.isEmpty, !escondida else {
            cabezasPintadas = []
            Movimiento.salir(panelCola, paso: .saleChica, hacia: monito.nidoActual) { [weak self] in self?.panelCola.orderOut(nil) }
            return
        }
        // lo que se veía, para el relevo (antes de cambiar el contenido) y qué cabecitas había
        let foto = Movimiento.foto(panelCola), antes = cabezasPintadas
        cabezasPintadas = c.cabezas.map { $0.id }
        var vs: [NSView] = c.cabezas.map { f in
            let k = Cabecita(f, forma: forma(f.agente), elegida: f.id == elegida)
            k.alPulsar = { [weak self] in self?.abrir(f.id) }
            k.alRechazar = { [weak self] in self?.clicRechazado?(f.id, "cabecita") }
            return k
        }
        if c.mas > 0 {
            let m = Cabecita(nil, forma: "", elegida: false, mas: c.mas)
            m.alPulsar = { [weak self] in if let id = self?.estado.primeraOculta() { self?.abrir(id) } }
            m.alRechazar = { [weak self] in self?.clicRechazado?("mas", "cabecita") }
            vs.append(m)
        }
        if lado.v == "abajo" { vs.reverse() }                           // la primera, abajo: junto al nido
        let pila = NSStackView(views: vs)
        pila.orientation = .vertical
        pila.spacing = 1
        pila.translatesAutoresizingMaskIntoConstraints = false
        let caja = NSView()
        caja.addSubview(pila)
        NSLayoutConstraint.activate([pila.leadingAnchor.constraint(equalTo: caja.leadingAnchor), pila.trailingAnchor.constraint(equalTo: caja.trailingAnchor),
                                     pila.topAnchor.constraint(equalTo: caja.topAnchor), pila.bottomAnchor.constraint(equalTo: caja.bottomAnchor)])
        panelCola.contentView = caja
        caja.layoutSubtreeIfNeeded()
        panelCola.setContentSize(pila.fittingSize)
        ultimoMarcoCola = .zero
        colocar(deslizar: false)
        monito.ventanasCambiaron()                     // antes de verse: ninguna marca de un recorrido queda encima
        if let foto = foto {
            panelCola.orderFrontRegardless()
            if ColaMovida.soloLlegaron(antes: antes, ahora: cabezasPintadas) {
                // llegaron otras (al final: las de antes se quedan donde estaban): solo ellas crecen y aparecen
                let nuevas = Set(cabezasPintadas).subtracting(antes)
                vs.compactMap { $0 as? Cabecita }.filter { $0.ficha.map { nuevas.contains($0.id) } ?? false }.forEach { Movimiento.llega($0) }
            } else {
                Movimiento.relevo(foto, en: panelCola)  // se fue una (o cambió la elegida): lo de antes se desvanece encima
            }
        } else {
            Movimiento.entrar(panelCola, paso: .entraChica, desde: monito.nidoActual) { panelCola.orderFrontRegardless() }
        }
    }

    /// Pegadas al monito, siempre en el mismo lugar (si su burbuja está abierta ahí, a su lado). `deslizar`: si la
    /// columna ya se ve y solo cambia de lugar (se fue la ficha con la burbuja abierta), llega deslizándose.
    private func colocar(deslizar: Bool = true) {
        let nido = monito.nidoActual
        let pantalla = NSScreen.screens.first { $0.frame.intersects(nido) } ?? NSScreen.main ?? NSScreen.screens.first
        let vf = pantalla?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let ocupado = monito.burbujaEnPantalla()
        var fi: CGRect? = nil
        if conFicha {
            let m = LugarBandeja.ficha(tam: panel.frame.size, nido: nido, lado: monito.lado, ocupado: ocupado, visible: vf)
            if m != ultimoMarco { ultimoMarco = m; panel.setFrame(m, display: true) }
            fi = m
        }
        if !estado.cola().cabezas.isEmpty, !escondida {
            let m = LugarBandeja.cola(tam: panelCola.frame.size, nido: nido, lado: monito.lado, ficha: fi, ocupado: ocupado, visible: vf)
            if m != ultimoMarcoCola {
                let antes = panelCola.frame
                ultimoMarcoCola = m
                if deslizar, ColaMovida.desliza(de: antes, a: m), panelCola.isVisible, !Movimiento.saliendo(panelCola),
                   !Movimiento.apagado, !Movimiento.quietoSistema {
                    // mismo tamaño, otro lugar: la ventanita (nativa, sin página) se recorre; nada se vuelve a acomodar
                    NSAnimationContext.runAnimationGroup { x in
                        x.duration = Movimiento.entraChica
                        x.timingFunction = Movimiento.funcion(.entraChica)
                        panelCola.animator().setFrame(m, display: true)
                    }
                } else { panelCola.setFrame(m, display: true) }
            }
        }
    }

    /// Para las pruebas (sin grabar la pantalla): lo que pinta la bandeja, a un PNG, con los botones ya armados (y las
    /// cabecitas, si hay, junto a ella: «…_cola.png»).
    func foto(_ ruta: String) {
        vistas.values.forEach { $0.armarYa() }
        func png(_ p: NSPanel, _ r: String) {
            guard p.isVisible, let v = p.contentView, v.bounds.width > 0, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
            v.cacheDisplay(in: v.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: r))
        }
        png(panel, ruta)
        png(panelCola, ruta.hasSuffix(".png") ? String(ruta.dropLast(4)) + "_cola.png" : ruta + "_cola")
    }
}
