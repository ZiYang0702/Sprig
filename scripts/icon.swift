import AppKit

guard let avatar = NSImage(contentsOfFile: "assets/avatar.png") else {
    fatalError("Missing application artwork")
}
let root = URL(fileURLWithPath: ".build/Sprig.iconset")
try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let n = size * scale
        let b = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: b)!
        let c = NSGraphicsContext.current!.cgContext
        c.scaleBy(x: CGFloat(n)/100, y: CGFloat(n)/100)
        let tile = NSRect(x: 8, y: 8, width: 84, height: 84)
        NSBezierPath(roundedRect: tile, xRadius: 19, yRadius: 19).addClip()
        NSGraphicsContext.current?.imageInterpolation = .high
        avatar.draw(in: tile, from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(size)x\(size)"+(scale == 2 ? "@2x":"")+".png"
        try b.representation(using: .png, properties: [:])!.write(to: root.appendingPathComponent(filename))
    }
}
