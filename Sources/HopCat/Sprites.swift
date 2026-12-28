import AppKit
import HopCatCore

/// 小特效的图，启动后画一次反复用
enum Sprites {
    static let scale: CGFloat = 2
    private static func make(_ w: CGFloat, _ h: CGFloat, _ draw: () -> Void) -> CGImage? {
        guard let g = CGContext(data: nil, width: Int(w * scale), height: Int(h * scale), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        g.scaleBy(x: scale, y: scale); NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: false); draw(); NSGraphicsContext.restoreGraphicsState(); return g.makeImage()
    }
    private static func sticker(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ c: NSColor) -> CGImage? {
        let f = NSFont.systemFont(ofSize: size, weight: weight), back = NSAttributedString(string: s, attributes: [.font: f, .strokeColor: NSColor.white, .strokeWidth: 26, .foregroundColor: NSColor.white]), front = NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: c]), z = front.size()
        return make(z.width + 8, z.height + 8) { back.draw(at: NSPoint(x: 4, y: 4)); front.draw(at: NSPoint(x: 4, y: 4)) }
    }
    static let note = sticker("♪", 18, .bold, NSColor(srgbRed: 1, green: 0.42, blue: 0.3, alpha: 1))
    static let snore = sticker("z", 14, .bold, NSColor(srgbRed: 0.35, green: 0.43, blue: 0.66, alpha: 1))
    static let alert = sticker("!", 19, .heavy, NSColor(srgbRed: 1, green: 0.23, blue: 0.19, alpha: 1))
    static let dust = make(12, 12) { let p = NSBezierPath(ovalIn: NSRect(x: 2, y: 2, width: 8, height: 8)); NSColor.white.withAlphaComponent(0.85).setFill(); p.fill(); NSColor(srgbRed: 0.35, green: 0.27, blue: 0.23, alpha: 0.35).setStroke(); p.stroke() }
    static let heart = make(22, 20) {
        let p = NSBezierPath(); p.move(to: NSPoint(x: 11, y: 3)); p.curve(to: NSPoint(x: 11, y: 13.5), controlPoint1: NSPoint(x: -3, y: 12), controlPoint2: NSPoint(x: 5, y: 20)); p.curve(to: NSPoint(x: 11, y: 3), controlPoint1: NSPoint(x: 17, y: 20), controlPoint2: NSPoint(x: 25, y: 12)); p.close()
        p.lineWidth = 3; p.lineJoinStyle = .round; NSColor.white.setStroke(); p.stroke(); NSColor(srgbRed: 1, green: 0.3, blue: 0.43, alpha: 1).setFill(); p.fill()
    }
    private static func dot(_ r: CGFloat, _ c: NSColor, _ line: NSColor) -> CGImage? { make(r * 2 + 3, r * 2 + 3) { let p = NSBezierPath(ovalIn: NSRect(x: 1.5, y: 1.5, width: r * 2, height: r * 2)); c.setFill(); p.fill(); line.setStroke(); p.lineWidth = 1; p.stroke() } }
    static let kibble = dot(2.2, NSColor(srgbRed: 0.72, green: 0.46, blue: 0.23, alpha: 1), NSColor(srgbRed: 0.45, green: 0.26, blue: 0.1, alpha: 1))
    static let sand = dot(1.7, NSColor(srgbRed: 0.92, green: 0.85, blue: 0.7, alpha: 1), NSColor(srgbRed: 0.66, green: 0.53, blue: 0.32, alpha: 1))
    static let tear = make(9, 12) { let p = NSBezierPath(); p.move(to: NSPoint(x: 4.5, y: 11)); p.curve(to: NSPoint(x: 4.5, y: 1.2), controlPoint1: NSPoint(x: 1.5, y: 6), controlPoint2: NSPoint(x: 0, y: 1.2)); p.curve(to: NSPoint(x: 4.5, y: 11), controlPoint1: NSPoint(x: 9, y: 1.2), controlPoint2: NSPoint(x: 7.5, y: 6)); p.close(); NSColor.white.setStroke(); p.lineWidth = 1.8; p.stroke(); NSColor(srgbRed: 0.36, green: 0.68, blue: 0.95, alpha: 1).setFill(); p.fill() }
    /// 臭味：几道弯弯的线
    static let whiff = make(18, 16) { for (w, c) in [(4.4, NSColor.white), (2, NSColor(srgbRed: 0.55, green: 0.6, blue: 0.2, alpha: 1))] { for x in [4.5, 9, 13.5] as [CGFloat] { let p = NSBezierPath(); p.move(to: NSPoint(x: x, y: 2)); p.curve(to: NSPoint(x: x, y: 14), controlPoint1: NSPoint(x: x + 4, y: 6), controlPoint2: NSPoint(x: x - 4, y: 10)); p.lineWidth = w; p.lineCapStyle = .round; c.setStroke(); p.stroke() } } }
    static let fluff = make(12, 9) { let p = NSBezierPath(); p.move(to: NSPoint(x: 1.6, y: 2)); p.curve(to: NSPoint(x: 10.4, y: 7), controlPoint1: NSPoint(x: 3, y: 7.4), controlPoint2: NSPoint(x: 7, y: 8.4)); p.curve(to: NSPoint(x: 1.6, y: 2), controlPoint1: NSPoint(x: 8.6, y: 2.4), controlPoint2: NSPoint(x: 5, y: 1)); p.close(); NSColor.white.setStroke(); p.lineWidth = 1.6; p.stroke(); NSColor(srgbRed: 1, green: 0.48, blue: 0.35, alpha: 1).setFill(); p.fill() }
    private static var gifts: [Gift: CGImage] = [:]
    static func gift(_ k: Gift) -> CGImage? { if let i = gifts[k] { return i }; let i = make(42, 42) { guard let g = NSGraphicsContext.current?.cgContext else { return }; g.translateBy(x: 21, y: 21); g.scaleBy(x: 1, y: -1); GiftArt.draw(g, k) }; gifts[k] = i; return i }
    /// 爪印，半径约 15
    static let paw = make(36, 36) {
        let p = NSBezierPath(ovalIn: NSRect(x: 9.6, y: 6.3, width: 16.8, height: 13.8)); for (x, y) in [(-9.3, 3.0), (-3.6, 8.4), (3.6, 8.4), (9.3, 3.0)] { p.appendOval(in: NSRect(x: 18 + x - 2.9, y: 18 + y - 3.75, width: 5.8, height: 7.5)) }
        p.lineWidth = 2; NSColor.white.withAlphaComponent(0.9).setStroke(); p.stroke(); NSColor(srgbRed: 0.24, green: 0.13, blue: 0.07, alpha: 0.85).setFill(); p.fill()
    }
}

/// 软件图标和菜单栏图标，也是用同一套画法画出来的
enum AppIcon {
    static func draw(_ g: CGContext, _ size: CGFloat) {   // g 的 y 向下
        let u = size / 1024; g.saveGState(); g.scaleBy(x: u, y: u)
        let card = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil), space = CGColorSpace(name: CGColorSpace.sRGB)!
        g.setShadow(offset: CGSize(width: 0, height: -14), blur: 34, color: CGColor(gray: 0, alpha: 0.3)); g.addPath(card); g.setFillColor(CGColor(srgbRed: 0.98, green: 0.7, blue: 0.4, alpha: 1)); g.fillPath(); g.setShadow(offset: .zero, blur: 0, color: nil)
        g.addPath(card); g.clip(); let sky = CGGradient(colorsSpace: space, colors: [CGColor(srgbRed: 0.55, green: 0.79, blue: 0.95, alpha: 1), CGColor(srgbRed: 1, green: 0.87, blue: 0.72, alpha: 1)] as CFArray, locations: [0, 1])!; g.drawLinearGradient(sky, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
        /* 程序坞：一条玻璃，三个图标，小猫从后面探头 */
        g.saveGState(); g.clip(to: CGRect(x: 0, y: 0, width: 1024, height: 650)); g.translateBy(x: 512, y: 500); g.scaleBy(x: 8.6, y: 8.6); CatArt.portrait(g, Breed.named("orange")); g.restoreGState()
        g.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.62)); g.addPath(CGPath(roundedRect: CGRect(x: 150, y: 650, width: 724, height: 210), cornerWidth: 62, cornerHeight: 62, transform: nil)); g.fillPath()
        for (i, c) in [CGColor(srgbRed: 0.25, green: 0.55, blue: 0.96, alpha: 1), CGColor(srgbRed: 0.18, green: 0.75, blue: 0.4, alpha: 1), CGColor(srgbRed: 0.95, green: 0.32, blue: 0.4, alpha: 1), CGColor(srgbRed: 0.45, green: 0.36, blue: 0.86, alpha: 1)].enumerated() { g.setFillColor(c); g.addPath(CGPath(roundedRect: CGRect(x: 192 + CGFloat(i) * 164, y: 687, width: 136, height: 136), cornerWidth: 32, cornerHeight: 32, transform: nil)); g.fillPath() }
        CatArt.paws(g, Breed.named("orange"), at: [CGPoint(x: 330, y: 655), CGPoint(x: 694, y: 655)], scale: 8.6)
        g.restoreGState()
    }
    static func write(to dir: String) {
        for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
            let g = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; g.interpolationQuality = .high; g.translateBy(x: 0, y: CGFloat(px)); g.scaleBy(x: 1, y: -1); draw(g, CGFloat(px))
            try? NSBitmapImageRep(cgImage: g.makeImage()!).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/icon_\(name).png"))
        }
    }
    /// 菜单栏用的单色小猫头；有新版时右上角多个小点
    static let menuBar = catHead(dot: false), menuBarDot = catHead(dot: true)
    private static func catHead(dot: Bool) -> NSImage {
        let i = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            let p = NSBezierPath(); p.move(to: NSPoint(x: 2.2, y: 9.8)); p.curve(to: NSPoint(x: 3.2, y: 2.2), controlPoint1: NSPoint(x: 1.8, y: 7), controlPoint2: NSPoint(x: 2.2, y: 3.6)); p.curve(to: NSPoint(x: 6.6, y: 4.9), controlPoint1: NSPoint(x: 4.2, y: 1.8), controlPoint2: NSPoint(x: 5.6, y: 3.6)); p.curve(to: NSPoint(x: 11.4, y: 4.9), controlPoint1: NSPoint(x: 8, y: 4.4), controlPoint2: NSPoint(x: 10, y: 4.4)); p.curve(to: NSPoint(x: 14.8, y: 2.2), controlPoint1: NSPoint(x: 12.4, y: 3.6), controlPoint2: NSPoint(x: 13.8, y: 1.8)); p.curve(to: NSPoint(x: 15.8, y: 9.8), controlPoint1: NSPoint(x: 15.8, y: 3.6), controlPoint2: NSPoint(x: 16.2, y: 7)); p.curve(to: NSPoint(x: 9, y: 15.8), controlPoint1: NSPoint(x: 15.8, y: 13.6), controlPoint2: NSPoint(x: 12.8, y: 15.8)); p.curve(to: NSPoint(x: 2.2, y: 9.8), controlPoint1: NSPoint(x: 5.2, y: 15.8), controlPoint2: NSPoint(x: 2.2, y: 13.6)); p.close()
            NSColor.black.setFill(); p.fill(); let g = NSGraphicsContext.current!; g.compositingOperation = .destinationOut
            for x in [6.2, 11.8] as [CGFloat] { NSBezierPath(ovalIn: NSRect(x: x - 1.15, y: 8, width: 2.3, height: 2.9)).fill() }; NSBezierPath(ovalIn: NSRect(x: 8.2, y: 11.6, width: 1.6, height: 1.1)).fill()
            if dot { NSBezierPath(ovalIn: NSRect(x: 11.2, y: -0.6, width: 7.6, height: 7.6)).fill(); g.compositingOperation = .sourceOver; NSBezierPath(ovalIn: NSRect(x: 12.6, y: 0.8, width: 4.8, height: 4.8)).fill() }
            return true
        }
        i.isTemplate = true; i.accessibilityDescription = dot ? "跳坞猫，有新版本" : "跳坞猫"; return i
    }
    static func head(_ b: Breed, _ size: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: true) { r in guard let g = NSGraphicsContext.current?.cgContext else { return false }; g.translateBy(x: r.midX, y: r.midY + size * 0.09); g.scaleBy(x: size / 82, y: size / 82); CatArt.portrait(g, b); return true }
    }
}
