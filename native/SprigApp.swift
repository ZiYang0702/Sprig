import AppKit
import Carbon
import WebKit

@main
final class SprigApp: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKScriptMessageHandlerWithReply {
    private let preferences = UserDefaults.standard
    private let hotKey = HotKey()
    private var hotKeyStatus: OSStatus = noErr
    private var statusItem: NSStatusItem?
    private var panel: SprigPanel?
    private var pageURL: URL?
    private var store: BoardStore?
    private var pinned = false
    private var releaseTimer: Timer?
    private var scrollPositions: [[Double]] = []
    #if VERIFY
    private var probeStarted = false
    #endif

    static func main() {
        let application = NSApplication.shared
        let delegate = SprigApp()
        application.setActivationPolicy(.accessory)
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            store = try BoardStore(directory: Self.dataDirectory())
        } catch BoardStoreError.alreadyRunning {
            NSApp.terminate(nil)
            return
        } catch {
            stopWithError(error.localizedDescription)
            return
        }

        guard let pageURL = Bundle.main.url(forResource: "index", withExtension: "html") else {
            stopWithError("无法找到任务的界面文件。")
            return
        }
        self.pageURL = pageURL.standardizedFileURL
        #if !VERIFY
        pinned = preferences.bool(forKey: "pinned")
        if !preferences.bool(forKey: "hotKeyDisabled") { enableHotKey() }
        #endif

        installEditingMenu()
        installStatusItem()
        DispatchQueue.main.async { self.showPanel() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showPanel() }
        return true
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if let pageURL {
            webView.loadFileURL(pageURL, allowingReadAccessTo: pageURL.deletingLastPathComponent())
        }
    }

    func applicationDidResignActive(_ notification: Notification) {
        #if !VERIFY
        if !pinned { hidePanel() }
        #endif
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        panel?.restorePlacement()
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKey.disable()
    }

    private static func dataDirectory() throws -> URL {
        #if VERIFY
        guard let path = ProcessInfo.processInfo.environment["SPRIG_RUN"], path.hasPrefix("/") else {
            throw BoardStoreError.inaccessibleDirectory
        }
        return URL(fileURLWithPath: path, isDirectory: true)
        #else
        return try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("Sprig", isDirectory: true)
        #endif
    }

    private func makePanel(pageURL: URL) -> SprigPanel {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "sprig")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self

        let panel = SprigPanel(webView: webView)
        webView.loadFileURL(pageURL, allowingReadAccessTo: pageURL.deletingLastPathComponent())
        return panel
    }

    private func hidePanel() {
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        #if !VERIFY
        releaseTimer?.invalidate()
        releaseTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.releaseHiddenBoard() }
        }
        #endif
    }

    private func releaseHiddenBoard() {
        guard let panel, !panel.isVisible, let web = panel.webView else { return }
        let script = """
        document.querySelector('dialog[open], [role=alert], input:focus, textarea:focus') ? null :
          Array.from(document.querySelectorAll('main, section > div[aria-label]'), el=>[el.scrollLeft,el.scrollTop])
        """
        web.evaluateJavaScript(script) { [weak self, weak panel] value, _ in
            guard let self, let panel, self.panel === panel, !panel.isVisible,
                  let positions = value as? [[Double]] else { return }
            self.scrollPositions = positions
            panel.contentView = nil
            panel.close()
            self.panel = nil
        }
    }

    private func showPanel() {
        releaseTimer?.invalidate()
        if panel == nil, let pageURL { panel = makePanel(pageURL: pageURL) }
        guard let panel else { return }
        panel.restorePlacement()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeFirstResponder(panel.webView)
    }

    private func togglePanel() {
        if panel?.isVisible == true {
            hidePanel()
        } else {
            showPanel()
        }
    }

    private func installEditingMenu() {
        let menu = NSMenu()
        let app = NSMenu()
        app.addItem(withTitle: "退出任务", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let appItem = NSMenuItem()
        menu.addItem(appItem)
        appItem.submenu = app
        let edit = NSMenu(title: "编辑")
        for (title, action, key) in [
            ("撤销", "undo:", "z"), ("重做", "redo:", "Z"), ("剪切", "cut:", "x"),
            ("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")
        ] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        let editItem = NSMenuItem()
        menu.addItem(editItem)
        editItem.submenu = edit
        NSApp.mainMenu = menu
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        guard let button = item.button else { return }
        button.title = "任务"
        button.target = self
        button.action = #selector(statusClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateStatusTooltip()
    }

    @objc private func statusClicked(_ button: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            let menu = NSMenu()
            if let hotKeyError {
                menu.addItem(withTitle: hotKeyError, action: nil, keyEquivalent: "")
                menu.addItem(.separator())
            }
            #if !VERIFY
            let disabled = preferences.bool(forKey: "hotKeyDisabled")
            menu.addItem(withTitle: disabled ? "启用 Shift+Z" : "关闭 Shift+Z",
                         action: #selector(toggleHotKey), keyEquivalent: "").target = self
            #endif
            menu.addItem(withTitle: "退出任务", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "").target = NSApp
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY), in: button)
        } else {
            togglePanel()
        }
    }

    private var hotKeyError: String? {
        if hotKeyStatus == noErr { return nil }
        if hotKeyStatus == eventHotKeyExistsErr { return "Shift+Z 已被占用" }
        return "无法启用 Shift+Z（\(hotKeyStatus)）"
    }

    private func enableHotKey() {
        hotKeyStatus = hotKey.enable { [weak self] in self?.togglePanel() }
    }

    @objc private func toggleHotKey() {
        let disabled = !preferences.bool(forKey: "hotKeyDisabled")
        preferences.set(disabled, forKey: "hotKeyDisabled")
        if disabled {
            hotKey.disable()
            hotKeyStatus = noErr
        } else {
            enableHotKey()
        }
        updateStatusTooltip()
    }

    private func updateStatusTooltip() {
        let detail = hotKeyError ?? (hotKey.isRegistered ? "Shift+Z" : nil)
        statusItem?.button?.toolTip = detail.map { "任务 · \($0)" } ?? "任务"
    }

    private func stopWithError(_ text: String) {
        let alert = NSAlert()
        alert.messageText = text
        alert.addButton(withTitle: "退出任务")
        alert.runModal()
        NSApp.terminate(nil)
    }

    #if VERIFY
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript("document.body.innerText.slice(0,100)") { value, error in
            NSLog("Page loaded %@ %@", String(describing:value), String(describing:error))
        }
    }
    #endif

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let allowed = navigationAction.targetFrame?.isMainFrame == true
            && navigationAction.request.url?.standardizedFileURL == pageURL
        #if VERIFY
        NSLog("Navigation %@ allowed %@", String(describing:navigationAction.request.url), String(allowed))
        #endif
        decisionHandler(allowed ? .allow : .cancel)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url?.standardizedFileURL == pageURL,
              let body = message.body as? [String: Any], let action = body["action"] as? String, let store else {
            replyHandler(nil, "无法处理此任务请求。")
            return
        }
        do {
            #if VERIFY
            NSLog("Bridge %@", action)
            #endif
            switch action {
            case "load":
                let data = try JSONEncoder().encode(store.load())
                let board = try JSONSerialization.jsonObject(with: data)
                replyHandler(["board": board, "pinned": pinned], nil)
            case "save":
                guard let value = body["board"], JSONSerialization.isValidJSONObject(value),
                      let data = try? JSONSerialization.data(withJSONObject: value),
                      let board = try? JSONDecoder().decode(Board.self, from: data) else {
                    throw BoardStoreError.badBoard
                }
                try store.save(board)
                replyHandler(true, nil)
            case "pin":
                guard let value = body["pinned"] as? Bool else {
                    replyHandler(nil, "固定状态格式不正确。")
                    return
                }
                pinned = value
                #if !VERIFY
                preferences.set(pinned, forKey: "pinned")
                if !pinned, !NSApp.isActive { hidePanel() }
                #endif
                replyHandler(true, nil)
            case "editing":
                guard let active = body["active"] as? Bool else {
                    replyHandler(nil, "无效的编辑状态。")
                    return
                }
                panel?.isEditing = active
                replyHandler(true, nil)
            case "hide":
                hidePanel()
                replyHandler(true, nil)
            case "ready":
                replyHandler(true, nil)
                if !scrollPositions.isEmpty, let web = message.webView,
                   let data = try? JSONEncoder().encode(scrollPositions) {
                    let json = String(decoding:data, as:UTF8.self)
                    web.evaluateJavaScript("""
                    document.querySelectorAll('main, section > div[aria-label]').forEach((el,i)=>{
                        const pair = \(json)[i]; if (pair) el.scrollTo(...pair)
                    })
                    """)
                    scrollPositions = []
                }
                #if VERIFY
                if !probeStarted, let webView = message.webView, let panel {
                    probeStarted = true
                    DispatchQueue.main.async { startProbe(webView, panel) }
                }
                #endif
            default:
                replyHandler(nil, "任务无法识别这项操作。")
            }
        } catch {
            replyHandler(nil, (error as? BoardStoreError)?.errorDescription ?? "无法处理任务数据。")
        }
    }
}
