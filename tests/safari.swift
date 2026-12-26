// Laesst das Spiel im Browserkern von Safari laufen (WKWebView) und nimmt Befehle ueber die Standardeingabe entgegen:
//   js <ausdruck>   Ergebnis als eine Zeile      lade <adresse>
// Bauen: swiftc -O tests/safari.swift -o bau/safari
import AppKit
import WebKit

final class Lauf: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    let web: WKWebView
    let fenster: NSWindow
    override init() {
        let k = WKWebViewConfiguration()
        k.mediaTypesRequiringUserActionForPlayback = []
        k.websiteDataStore = .nonPersistent()
        k.preferences.inactiveSchedulingPolicy = .none
        fenster = NSWindow(contentRect: NSRect(x: 40, y: 40, width: 1080, height: 810), styleMask: [.titled], backing: .buffered, defer: false)
        web = WKWebView(frame: NSRect(x: 0, y: 0, width: 1080, height: 810), configuration: k)
        super.init()
        web.navigationDelegate = self
        k.userContentController.add(self, name: "konsole")
        k.userContentController.addUserScript(WKUserScript(source: "for (const a of ['error','warn']) { const o = console[a]; console[a] = (...x) => { webkit.messageHandlers.konsole.postMessage(a + ' ' + x.join(' ')); o(...x) } }; addEventListener('error', (e) => webkit.messageHandlers.konsole.postMessage('error ' + e.message)); addEventListener('unhandledrejection', (e) => webkit.messageHandlers.konsole.postMessage('error ' + e.reason))", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        // Bei dunklem Bildschirm steht der Bildtakt still. Deshalb ein eigener, der auch Bilder der Zeichenflaeche abgreift
        k.userContentController.addUserScript(WKUserScript(source: "let dran = []; const uhr = new Worker(URL.createObjectURL(new Blob(['setInterval(() => postMessage(0), 16)']))); uhr.onmessage = () => { const l = dran; dran = []; for (const f of l) f(performance.now()); if (l.length && !window.__foto) return; if (window.__foto) { const r = window.__foto; window.__foto = null; r(document.querySelector('canvas').toDataURL('image/png')) } }; window.requestAnimationFrame = (f) => dran.push(f); Object.defineProperty(document, 'visibilityState', { get: () => 'visible' }); Object.defineProperty(document, 'hidden', { get: () => false })", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        fenster.contentView = web
        fenster.orderFrontRegardless()
        Thread.detachNewThread { while let z = readLine() { DispatchQueue.main.async { self.tu(z) } }; exit(0) }
    }
    func raus(_ t: String) { FileHandle.standardOutput.write((t.replacingOccurrences(of: "\n", with: " ") + "\n").data(using: .utf8)!) }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { raus("konsole " + "\(m.body)") }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { raus("konsole error Seite abgestuerzt") }
    func tu(_ z: String) {
        let t = z.split(separator: " ", maxSplits: 1).map(String.init), rest = t.count > 1 ? t[1] : ""
        switch t.first {
        case "lade": web.load(URLRequest(url: URL(string: rest)!)); raus("ok ")
        case "js":
            web.callAsyncJavaScript("return JSON.stringify(await (\(rest)) ?? null)", arguments: [:], in: nil, in: .page) { r in
                switch r { case .success(let w): self.raus("ok \(w)"); case .failure(let f): self.raus("ok null"); self.raus("konsole js " + f.localizedDescription) }
            }
        default: raus("ok null")
        }
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let lauf = Lauf()
app.run()
