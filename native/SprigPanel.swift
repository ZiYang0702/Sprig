import AppKit
import WebKit

final class SprigPanel: NSPanel, NSWindowDelegate {
    override var canBecomeKey: Bool { true }
    private(set) weak var webView: WKWebView?
    var isEditing = false
    private let positionKey = "boardWindowFrame"
    private var adjustingFrame = false

    init(webView: WKWebView) {
        let initial = NSRect(x: 0, y: 0, width: 920, height: 552)
        super.init(contentRect: initial, styleMask: [.borderless, .resizable], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        title = "任务"
        minSize = NSSize(width: 420, height: 340)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        self.webView = webView
        webView.underPageBackgroundColor = .clear
        if webView.responds(to: NSSelectorFromString("setDrawsBackground:")) {
            webView.setValue(false, forKey: "drawsBackground")
        }
        webView.frame = initial
        webView.autoresizingMask = [.width, .height]
        let radius: CGFloat = 22
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: initial)
            glass.cornerRadius = radius
            glass.style = .regular
            glass.contentView = webView
            contentView = glass
        } else {
            let blur = NSVisualEffectView(frame: initial)
            blur.material = .popover
            blur.blendingMode = .behindWindow
            blur.state = .active
            blur.addSubview(webView)
            contentView = blur
        }
        contentView?.wantsLayer = true
        contentView?.layer?.cornerRadius = radius
        contentView?.layer?.cornerCurve = .continuous
        contentView?.layer?.masksToBounds = true
        delegate = self
    }

    override func sendEvent(_ event: NSEvent) {
        #if VERIFY
        if event.type == .leftMouseDown || event.type == .leftMouseUp {
            NSLog("Panel event %@ %@, frame %@", event.type == .leftMouseDown ? "down" : "up",
                  NSStringFromPoint(event.locationInWindow),NSStringFromRect(frame))
        }
        #endif
        if !isEditing && event.type == .leftMouseDown {
            let point = event.locationInWindow
            let fromTop = frame.height - point.y
            if (6...52).contains(fromTop), point.x >= 8, point.x < frame.width - 236 {
                performDrag(with: event)
                return
            }
        }
        super.sendEvent(event)
    }

    func restorePlacement() {
        let screens = NSScreen.screens
        let previous = savedFrame
        let target = previous.flatMap { rect in
            screens.first { $0.frame.contains(NSPoint(x: rect.midX, y: rect.midY)) }
        } ?? screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let target else { return }
        let bounds = target.visibleFrame
        let width = min(bounds.width, max(minSize.width, previous?.width ?? 920))
        let height = min(bounds.height, max(minSize.height, previous?.height ?? 552))
        let left = previous?.minX ?? (bounds.maxX - width - 12)
        let bottom = previous?.minY ?? (bounds.maxY - height - 12)
        let rect = NSRect(x: min(max(left, bounds.minX), bounds.maxX - width),
                          y: min(max(bottom, bounds.minY), bounds.maxY - height),
                          width: width, height: height)
        adjustingFrame = true
        setFrame(rect, display: true)
        adjustingFrame = false
    }

    #if VERIFY
    private var savedFrame: NSRect?
    #else
    private var savedFrame: NSRect? {
        get {
            guard let raw = UserDefaults.standard.string(forKey: positionKey) else { return nil }
            let rect = NSRectFromString(raw)
            return rect.isEmpty ? nil : rect
        }
        set {
            UserDefaults.standard.set(newValue.map(NSStringFromRect), forKey: positionKey)
        }
    }
    #endif

    func windowDidMove(_ notification: Notification) { rememberPlacement() }
    func windowDidEndLiveResize(_ notification: Notification) { rememberPlacement() }
    func windowDidResize(_ notification: Notification) {
        if !inLiveResize { rememberPlacement() }
    }

    private func rememberPlacement() {
        guard isVisible, !adjustingFrame, !inLiveResize, frame != savedFrame else { return }
        savedFrame = frame
    }
}
