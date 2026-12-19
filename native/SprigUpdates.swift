#if !VERIFY
import AppKit
import Sparkle
import WebKit

@MainActor
final class SprigUpdates: NSObject, SPUUpdaterDelegate {
    private weak var panel: SprigPanel?
    private var controller: SPUStandardUpdaterController!
    private var install: (() -> Void)?
    private var idle: Task<Void, Never>?
    private let backgroundLaunch = "silentUpdateRelaunch"

    // Sparkle restarts the menu bar app after a silent install. Keep it out of the way.
    func start(panel: SprigPanel) -> Bool {
        self.panel = panel
        let defaults = UserDefaults.standard
        let until = defaults.object(forKey: backgroundLaunch) as? Date
        defaults.removeObject(forKey: backgroundLaunch)
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        return (until?.timeIntervalSinceNow ?? 0) > 0
    }

    func addItems(to menu: NSMenu) {
        let check = menu.addItem(withTitle: "检查更新…", action: #selector(checkNow), keyEquivalent: "")
        check.target = self
        let automatic = menu.addItem(withTitle: "自动更新", action: #selector(toggleAutomatic), keyEquivalent: "")
        automatic.target = self
        automatic.state = enabled ? .on : .off
        menu.addItem(.separator())
    }

    private var enabled: Bool {
        controller.updater.automaticallyChecksForUpdates && controller.updater.automaticallyDownloadsUpdates
    }

    @objc private func checkNow() {
        controller.checkForUpdates(nil)
    }

    @objc private func toggleAutomatic() {
        let on = !enabled
        controller.updater.automaticallyChecksForUpdates = on
        controller.updater.automaticallyDownloadsUpdates = on
        visibilityChanged()
    }

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        install = immediateInstallHandler
        visibilityChanged()
        return true
    }

    func visibilityChanged() {
        idle?.cancel()
        guard install != nil, enabled, panel?.isVisible == false else { return }
        idle = Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            guard !Task.isCancelled, let self, let panel, !panel.isVisible, !panel.isEditing else { return }
            // Inline renames and save errors must also survive an automatic update.
            let script = "!!document.querySelector('main') && !document.querySelector('dialog[open],input,textarea,[role=alert]')"
            let safe = try? await panel.webView?.evaluateJavaScript(script) as? Bool
            guard !Task.isCancelled, safe == true, !panel.isVisible, !panel.isEditing,
                  enabled, let handler = install else { return }
            install = nil
            UserDefaults.standard.set(Date().addingTimeInterval(120), forKey: backgroundLaunch)
            handler()
        }
    }
}
#endif
