import AppKit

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
        let plate = NSBezierPath(roundedRect: NSRect(x: 8,y: 8,width: 84,height: 84), xRadius: 20,yRadius: 20)
        NSGradient(starting: NSColor(srgbRed:0.28,green:0.57,blue:0.46,alpha:1),
                   ending: NSColor(srgbRed:0.09,green:0.32,blue:0.26,alpha:1))!.draw(in: plate,angle:-70)
        let path = NSBezierPath()
        path.move(to: NSPoint(x:26,y:48))
        path.line(to: NSPoint(x:43,y:31))
        path.line(to: NSPoint(x:72,y:62))
        path.lineWidth = 8
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        NSColor.white.setStroke()
        path.stroke()
        let leaf = NSBezierPath()
        leaf.move(to: NSPoint(x:46,y:49))
        leaf.curve(to: NSPoint(x:27,y:70),controlPoint1:NSPoint(x:31,y:49),controlPoint2:NSPoint(x:27,y:59))
        leaf.curve(to: NSPoint(x:46,y:49),controlPoint1:NSPoint(x:40,y:70),controlPoint2:NSPoint(x:48,y:63))
        NSColor(srgbRed:0.8,green:0.94,blue:0.53,alpha:1).setFill()
        leaf.fill()
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(size)x\(size)"+(scale == 2 ? "@2x":"")+".png"
        try b.representation(using: .png, properties: [:])!.write(to: root.appendingPathComponent(filename))
    }
}
