import AppKit

struct DragCheckFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

func isFrontmost(_ pid: pid_t) -> Bool {
    NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
}

func panelFrame(_ pid: pid_t) throws -> CGRect {
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        as? [[String: Any]] ?? []
    for window in windows where window[kCGWindowOwnerPID as String] as? pid_t == pid {
        if let bounds = window[kCGWindowBounds as String] as? [String: CGFloat],
           let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary),
           rect.width >= 410, rect.height >= 330 {
            return rect
        }
    }
    throw DragCheckFailure("Verification panel is not on screen")
}

func point(_ args: [String], _ index: Int) throws -> CGPoint {
    guard let x = Double(args[index]), let y = Double(args[index + 1]), x.isFinite, y.isFinite else {
        throw DragCheckFailure("Invalid pointer coordinates")
    }
    return CGPoint(x: x, y: y)
}

func shot(run: String, label: String) throws {
    let control = Process()
    control.executableURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        .appendingPathComponent("scripts/control")
    control.arguments = [run, "shot", label]
    control.standardOutput = FileHandle.nullDevice
    try control.run()
    control.waitUntilExit()
    guard control.terminationStatus == 0 else { throw DragCheckFailure("Screenshot while dragging failed") }
}

func drag(_ pid: pid_t, from start: CGPoint, to end: CGPoint, resize: Bool, screenshot: ArraySlice<String>) throws {
    let frame = try panelFrame(pid)
    guard isFrontmost(pid), frame.contains(start), resize || frame.contains(end) else {
        throw DragCheckFailure("Verification panel lost focus or the drag is outside its frame")
    }
    let originalPointer = CGEvent(source: nil)?.location
    var down = false
    var position = start
    defer {
        if down, let release = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp,
                                      mouseCursorPosition: position, mouseButton: .left) {
            if isFrontmost(pid) { release.post(tap: .cghidEventTap) }
            else { release.postToPid(pid) }
        }
        if let originalPointer, isFrontmost(pid) { CGWarpMouseCursorPosition(originalPointer) }
    }
    func post(_ type: CGEventType, _ fraction: CGFloat) throws {
        guard isFrontmost(pid) else { throw DragCheckFailure("Verification panel lost focus during drag") }
        position = CGPoint(x: start.x + (end.x-start.x)*fraction,
                           y: start.y + (end.y-start.y)*fraction)
        guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: position,
                                  mouseButton: .left) else { throw DragCheckFailure("Could not create mouse event") }
        event.post(tap: .cghidEventTap)
        Thread.sleep(forTimeInterval: 0.032)
    }
    try post(.mouseMoved, 0)
    Thread.sleep(forTimeInterval: 0.18)
    try post(.leftMouseDown, 0)
    down = true
    for step in 1...18 { try post(.leftMouseDragged, CGFloat(step)/18) }
    Thread.sleep(forTimeInterval: 0.25)
    if screenshot.count == 2 {
        try shot(run: screenshot[screenshot.startIndex], label: screenshot[screenshot.startIndex + 1])
    }
    try post(.leftMouseUp, 1)
    down = false
    Thread.sleep(forTimeInterval: 0.35)
}

do {
    let args = Array(CommandLine.arguments.dropFirst())
    guard args.count >= 2, let pid = pid_t(args[0]),
          let app = NSRunningApplication(processIdentifier: pid),
          app.bundleIdentifier == "local.sprig.sprigverify",
          app.executableURL?.lastPathComponent == "SprigVerify" else {
        throw DragCheckFailure("Expected the isolated verification process")
    }
    guard CGPreflightPostEventAccess() else { throw DragCheckFailure("Mouse events are unavailable") }
    switch args[1] {
    case "focus" where args.count == 2:
        app.activate(options: [])
        for _ in 0..<25 {
            if isFrontmost(pid) { break }
            Thread.sleep(forTimeInterval: 0.1)
        }
        guard isFrontmost(pid) else { throw DragCheckFailure("Could not focus verification app") }
        _ = try panelFrame(pid)
    case "drag" where args.count == 6 || args.count == 8,
         "resize" where args.count == 6:
        try drag(pid, from: point(args, 2), to: point(args, 4), resize: args[1] == "resize", screenshot: args.dropFirst(6))
    default:
        throw DragCheckFailure("Expected focus or a drag with start and end coordinates")
    }
    print("Mouse \(args[1]) passed")
} catch {
    print("Mouse check failed. \(error)")
    exit(1)
}
