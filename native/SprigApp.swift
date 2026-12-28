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
    private var commands: CommandTransport?
    private var pinned = false
    private var needsBoardReload = true
    #if VERIFY
    private var probeStarted = false
    #else
    private let updates = SprigUpdates()
    #endif

    static func main() {
        if CommandLine.arguments.dropFirst().first == "--cli" {
            CommandTransport.runCLI(directory: dataDirectory)
        }
        let application = NSApplication.shared
        let delegate = SprigApp()
        application.setActivationPolicy(.accessory)
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let directory = try Self.dataDirectory()
            store = try BoardStore(directory: directory)
            do {
                commands = try CommandTransport(directory: directory) { [weak self] data, deadline in
                    guard let self else { throw CommandFailure.unavailable }
                    return try await self.handleCommand(data, deadline: deadline)
                }
            } catch {
                NSLog("无法启动本地命令接口 %@", error.localizedDescription)
            }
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
        let window = makePanel()
        panel = window
        #if !VERIFY
        if updates.start(panel: window) {
            if let webView = window.webView { loadBoard(in: webView) }
            return
        }
        #endif
        DispatchQueue.main.async { self.showPanel() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showPanel() }
        return true
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard let panel, panel.webView === webView else { return }
        panel.isEditing = false
        needsBoardReload = true
        if panel.isVisible { loadBoard(in: webView) }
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
        commands = nil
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

    private func makePanel() -> SprigPanel {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "sprig")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self

        return SprigPanel(webView: webView)
    }

    private func loadBoard(in webView: WKWebView) {
        guard let pageURL else { return }
        needsBoardReload = false
        webView.loadFileURL(pageURL, allowingReadAccessTo: pageURL.deletingLastPathComponent())
    }

    private func hidePanel() {
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        #if !VERIFY
        updates.visibilityChanged()
        #endif
    }

    private func showPanel() {
        guard let panel else { return }
        panel.restorePlacement()
        if needsBoardReload, let webView = panel.webView { loadBoard(in: webView) }
        panel.makeKeyAndOrderFront(nil)
        #if !VERIFY
        updates.visibilityChanged()
        #endif
        NSApp.activate(ignoringOtherApps: true)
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
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item
        guard let button = item.button else { return }
        let icon = NSImage(named: "StatusCatTemplate")
        icon?.isTemplate = true
        button.image = icon
        button.imagePosition = .imageOnly
        button.setAccessibilityLabel("任务")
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
            updates.addItems(to: menu)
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

    private func boardState(_ board: Board) throws -> [String: Any] {
        let data = try JSONEncoder().encode(board)
        return ["board": try JSONSerialization.jsonObject(with: data),
                "revision": try BoardCommands.revision(board)]
    }

    private func handleCommand(_ request: Data, deadline: DispatchTime) async throws -> Data {
        guard let store else { throw CommandFailure.unavailable }
        let object = try? JSONSerialization.jsonObject(with: request) as? [String: Any]
        let action = object?["action"] as? String
        guard action == "apply" || action == "undo" else {
            return try BoardCommands.run(request, store: store)
        }
        // A terminated web process has no live draft. Its next load reads the new board.
        if needsBoardReload { return try BoardCommands.run(request, store: store) }
        guard let webView = panel?.webView,
              let allowed = try? await webView.evaluateJavaScript("window.sprigBeginUpdate()") as? Bool,
              allowed else { throw CommandFailure.busy }

        let result: Data
        do {
            guard DispatchTime.now() < deadline else { throw CommandFailure.timeout }
            result = try BoardCommands.run(request, store: store)
        } catch {
            do {
                _ = try await webView.evaluateJavaScript("window.sprigEndUpdate(null)")
            } catch {
                loadBoard(in: webView)
            }
            throw error
        }
        do {
            let state = try boardState(store.load())
            _ = try await webView.callAsyncJavaScript("window.sprigEndUpdate(state)",
                                                      arguments: ["state": state], contentWorld: .page)
        } catch {
            // The disk commit succeeded. Refresh the locked view without repeating the write.
            loadBoard(in: webView)
        }
        return result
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
                var state = try boardState(store.load())
                state["pinned"] = pinned
                replyHandler(state, nil)
            case "save":
                guard let value = body["board"], JSONSerialization.isValidJSONObject(value),
                      let data = try? JSONSerialization.data(withJSONObject: value),
                      let board = try? JSONDecoder().decode(Board.self, from: data) else {
                    throw BoardStoreError.badBoard
                }
                guard let revision = body["revision"] as? String,
                      revision == (try BoardCommands.revision(store.load())) else {
                    replyHandler(nil, "任务已更新，请重新载入看板后再试。")
                    return
                }
                let nextRevision = try BoardCommands.revision(board)
                try store.save(board)
                replyHandler(nextRevision, nil)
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
                #if VERIFY
                if !probeStarted, let webView = message.webView, let panel {
                    probeStarted = true
                    DispatchQueue.main.async { [weak self] in
                        startProbe(webView, panel, self?.statusItem?.button) { [weak self] in self?.showPanel() }
                    }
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
