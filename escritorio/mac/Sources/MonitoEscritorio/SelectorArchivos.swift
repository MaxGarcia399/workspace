// WORKSPACE · el clip de la caja de escribir (minichat y ventana grande): la página pide elegir archivos con su
// <input type=file>, y en una app WebKit solo abre el selector si alguien atiende runOpenPanel. Sin esto, el clic no
// hacía nada (1-dic). Lo elegido vuelve a la página, que lo adjunta como siempre (un chip por archivo).
import AppKit
import WebKit

final class SelectorArchivos: NSObject, WKUIDelegate {
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let p = NSOpenPanel()
        p.allowsMultipleSelection = parameters.allowsMultipleSelection
        p.canChooseFiles = true
        p.canChooseDirectories = false
        p.resolvesAliases = true
        p.prompt = "Adjuntar"
        // encima del Compañero (su panel flota) y con el teclado: la app no se queda con el foco sin pedirlo
        p.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        NSApp.activate(ignoringOtherApps: true)
        p.begin { r in completionHandler(r == .OK ? p.urls : nil) }
    }
}
