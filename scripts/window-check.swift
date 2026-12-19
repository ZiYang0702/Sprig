#!/usr/bin/env swift
import AppKit

struct CheckFailed: Error, CustomStringConvertible {
    let description: String
    init(_ detail: String) { description = detail }
}

func run(_ pid: pid_t, log: URL) throws {
    guard let app = NSRunningApplication(processIdentifier: pid),
          app.bundleIdentifier == "local.sprig.sprigverify",
          app.executableURL?.lastPathComponent == "SprigVerify" else {
        throw CheckFailed("Expected the isolated verification application")
    }
    guard CGPreflightPostEventAccess() else { throw CheckFailed("Mouse events are unavailable") }

    func rect() throws -> CGRect {
        let rows = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements], kCGNullWindowID) as? [[String:Any]] ?? []
        for row in rows where row[kCGWindowOwnerPID as String] as? Int32 == pid {
            if let bounds = row[kCGWindowBounds as String] as? [String:CGFloat],
               let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary), frame.width >= 410, frame.height >= 330 {
                return frame
            }
        }
        throw CheckFailed("Panel is not on screen")
    }
    func drag(from point: CGPoint, by delta: CGVector,
              steps: [CGFloat] = (1...14).map { CGFloat($0) / 14 }, interval: TimeInterval = 0.025) throws {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
              try rect().contains(point) else { throw CheckFailed("Verification panel lost focus") }
        func post(_ type: CGEventType, _ step: CGFloat) {
            let position = CGPoint(x:point.x + delta.dx * step, y:point.y + delta.dy * step)
            CGEvent(mouseEventSource:nil,mouseType:type,mouseCursorPosition:position,mouseButton:.left)?.post(tap:.cghidEventTap)
            Thread.sleep(forTimeInterval:interval)
        }
        post(.mouseMoved, 0)
        Thread.sleep(forTimeInterval:0.18)
        post(.leftMouseDown, 0)
        Thread.sleep(forTimeInterval:0.05)
        for step in steps { post(.leftMouseDragged, step) }
        post(.leftMouseUp, 1)
        Thread.sleep(forTimeInterval:0.35)
    }
    var frames = [String:CGRect]()
    func capture(_ label: String) throws -> CGRect {
        let found = try rect()
        frames[label] = found
        try JSONEncoder().encode(frames).write(to:log,options:.atomic)
        return found
    }
    app.activate(options: [])
    Thread.sleep(forTimeInterval:0.6)
    let initial = try capture("initial")
    let pointer = CGEvent(source:nil)?.location
    defer { if let pointer { CGWarpMouseCursorPosition(pointer) } }
    try drag(from:CGPoint(x:initial.minX+100,y:initial.minY+26), by:CGVector(dx:-90,dy:55))
    let moved = try capture("dragged")
    guard moved.minX < initial.minX-45, moved.minY > initial.minY+25 else {
        throw CheckFailed("Header did not move the panel")
    }
    try drag(from:CGPoint(x:moved.maxX-2,y:moved.midY), by:CGVector(dx:-300,dy:0))
    let narrow = try capture("narrow")
    guard narrow.width < moved.width-180 else { throw CheckFailed("Right edge did not shrink") }
    try drag(from:CGPoint(x:narrow.midX,y:narrow.maxY-2), by:CGVector(dx:0,dy:-130))
    let short = try capture("short")
    guard short.height < narrow.height-70 else { throw CheckFailed("Bottom edge did not shrink") }
    try drag(from:CGPoint(x:short.maxX-7,y:short.maxY-7), by:CGVector(dx:160,dy:100))
    let enlarged = try capture("enlarged")
    guard enlarged.width > short.width+100, enlarged.height > short.height+55 else {
        throw CheckFailed("Corner did not enlarge the panel")
    }
    try drag(from:CGPoint(x:enlarged.minX+2,y:enlarged.midY), by:CGVector(dx:-90,dy:0),
             steps:[0.28, 0.9, 0.12, 1.25, 0.4, 1, 1, 1], interval:0.012)
    let reversed = try capture("rapidResize")
    guard reversed.width > enlarged.width+55 else {
        throw CheckFailed("Left edge lost the final position after quick direction changes")
    }
    try drag(from:CGPoint(x:reversed.maxX-7,y:reversed.maxY-7), by:CGVector(dx:-480,dy:-260))
    let compact = try capture("compact")
    guard compact.width == 420, compact.height == 340 else {
        throw CheckFailed("Unexpected minimum window size")
    }
}

do {
    guard CommandLine.arguments.count == 3, let pid = pid_t(CommandLine.arguments[1]) else {
        throw CheckFailed("Expected PID and log path")
    }
    try run(pid, log:URL(fileURLWithPath:CommandLine.arguments[2]))
    print("Window drag, edge resize and corner resize passed")
} catch {
    print("Window check failed: \(error)")
    exit(1)
}
