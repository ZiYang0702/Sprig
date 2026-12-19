import AppKit
import WebKit

// A different bundle ID and empty board keep both versions of this test isolated.
@main
@MainActor
final class UpdateCheck: NSObject, NSApplicationDelegate {
    let updates = SprigUpdates()
    var window: SprigPanel?

    static func main() {
        let delegate = UpdateCheck()
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = SprigPanel(webView: WKWebView())
        window = panel
        panel.webView?.loadHTMLString("<main>Test</main>", baseURL: nil)
        let silent = updates.start(panel: panel)
        let version = Bundle.main.infoDictionary!["CFBundleVersion"] as! String
        let file = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("run-" + version)
        try! "\(silent)".write(to: file, atomically: true, encoding: .utf8)
        if version == "2" { NSApp.terminate(nil) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 110) { NSApp.terminate(nil) }
    }
}
