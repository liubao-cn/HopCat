import CoreGraphics
import Foundation
import ImageIO
@testable import HopCatCore

/// 只装了命令行工具时，Testing 和 Foundation 不能在同一个文件里引入，所以画图的部分单独放。
let sheetDir = ProcessInfo.processInfo.environment["HOPCAT_SHEETS"]

enum SheetKit {
    static func canvas(_ w: Int, _ h: Int, _ s: CGFloat, clear: Bool = false, _ draw: (CGContext) -> Void) -> CGImage {
        let g = CGContext(data: nil, width: Int(CGFloat(w) * s), height: Int(CGFloat(h) * s), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        g.translateBy(x: 0, y: CGFloat(h) * s); g.scaleBy(x: s, y: -s); if !clear { g.setFillColor(CGColor(srgbRed: 0.75, green: 0.84, blue: 0.9, alpha: 1)); g.fill(CGRect(x: 0, y: 0, width: w, height: h)) }; draw(g); return g.makeImage()!
    }
    static func save(_ i: CGImage, _ name: String) { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(sheetDir ?? "/tmp")/\(name).png") as CFURL, "public.png" as CFString, 1, nil)!; CGImageDestinationAddImage(d, i, nil); CGImageDestinationFinalize(d) }
    /// 连续画面：把每一格以小猫为中心画出来，程序坞用方块代替
    static func film(_ r: Rig, _ name: String, frames: Int, every: Int, cols: Int, cell: CGFloat = 130, windows: [WindowBox] = [], drive: (CGFloat) -> Void) {
        let n = (frames + every - 1) / every, rows = (n + cols - 1) / cols
        save(canvas(cols * Int(cell), rows * Int(cell), 1.5) { g in
            for f in 0..<frames {
                drive(CGFloat(f) * r.dt); r.tick(); guard f % every == 0 else { continue }
                let i = f / every, x = CGFloat(i % cols) * cell, y = CGFloat(i / cols) * cell, c = Scene.center(r.brain), s = r.sim.state()
                g.saveGState(); g.clip(to: CGRect(x: x + 1, y: y + 1, width: cell - 2, height: cell - 2)); g.translateBy(x: x + cell / 2 - c.x, y: y + cell / 2 - c.y)
                for w in windows.reversed() { g.setFillColor(CGColor(gray: 0.98, alpha: 1)); g.fill(w.frame); g.setFillColor(CGColor(gray: 0.86, alpha: 1)); g.fill(CGRect(x: w.frame.minX, y: w.frame.minY, width: w.frame.width, height: 28)); g.setStrokeColor(CGColor(gray: 0.6, alpha: 1)); g.stroke(w.frame) }
                g.setFillColor(CGColor(srgbRed: 0.45, green: 0.55, blue: 0.75, alpha: 1)); g.fill(CGRect(x: 0, y: 0, width: 1920, height: 30))
                g.setFillColor(CGColor(gray: 1, alpha: 0.5)); let away = r.sim.away, a = s.point(s.start - 6, r.sim.margin - away), b = s.point(s.end + 6, r.sim.full - away); g.fill(CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y)))
                for icon in s.icons { let p = s.point(icon.along, r.sim.margin + r.sim.pad + icon.size / 2 - away); g.setFillColor(CGColor(srgbRed: 0.3, green: 0.5, blue: 0.85, alpha: 1)); g.fill(CGRect(x: p.x - icon.size * 0.41, y: p.y - icon.size * 0.41, width: icon.size * 0.82, height: icon.size * 0.82)) }
                g.setFillColor(CGColor(gray: 1, alpha: 0.95)); if let h = r.brain.hovered { g.fill(r.brain.systemLabel(h)) }; if let b = r.brain.bubble { g.setFillColor(CGColor(srgbRed: 1, green: 0.94, blue: 0.84, alpha: b.shown)); g.fill(b.rect) }
                if r.sim.auto { g.setFillColor(CGColor(gray: 0.32, alpha: 1)); for q in [CGRect(x: -300, y: -300, width: 300, height: 1700), CGRect(x: 1920, y: -300, width: 300, height: 1700), CGRect(x: -300, y: 1080, width: 2600, height: 300)] { g.fill(q) } }
                Scene.draw(g, r.brain); if Scene.sideCenter(r.brain) != nil { Scene.drawSide(g, r.brain) }; g.restoreGState()
            }
        }, name)
    }
}
