import AppKit
import ScreenCaptureKit
@main struct Capture {
    static func main() async throws {
        _ = NSApplication.shared
        let args = CommandLine.arguments
        let pid = Int32(args[1])!
        let root = URL(fileURLWithPath:args[2])
        let screens = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly:true)
        guard let window = screens.windows.first(where: { $0.owningApplication?.processID == pid &&
            $0.owningApplication?.bundleIdentifier == "local.sprig.sprigverify" && $0.frame.width > 400 }) else { exit(2) }
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let config = SCStreamConfiguration()
        config.width = 800
        config.height = 510
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        config.scalesToFit = true
        if #available(macOS 14.2, *) { config.preservesAspectRatio = false }
        let start = Date()
        var frames = 0, failures = 0, worst = 0
        while Date().timeIntervalSince(start) < 8 {
            guard let image = try? await SCScreenshotManager.captureImage(contentFilter:filter,configuration:config) else {continue}
            let w = image.width, h = image.height
            guard let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else {exit(1)}
            ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
            let pixel = ctx.data!.assumingMemoryBound(to:UInt8.self)
            var mx = 0
            for (count, stride, outer, step) in [(w,1,h,w),(h,w,w,1)] {
                for line in 0..<outer {
                    var n=0
                    for index in Swift.stride(from:0,to:count,by:4) {
                        let i = (line * step + index * stride)*4
                        if pixel[i+3] > 225 && pixel[i]<65 && pixel[i+1]<65 && pixel[i+2]<65 {n+=1}
                    }
                    mx = max(mx,n*400/count)
                }
            }
            worst = max(worst,mx)
            if mx > 45 {failures+=1}
            if frames % 9 == 0 || (mx > 45 && failures <= 5) {
                try NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!.write(to:root.appendingPathComponent("frame-\(frames).png"))
            }
            frames+=1
        }
        print("frames=\(frames), dark bands=\(failures), maximum dark row/column coverage=\(worst)%")
        if failures>0 || frames<12 {exit(1)}
    }
}
