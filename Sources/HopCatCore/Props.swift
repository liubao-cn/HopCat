import CoreGraphics

/// 碗、猫砂盆、垫子。坐标同样是 y 向下
enum Props {
    private static let edge = Tint(0x5a3a22)
    private static func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath { CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: min(r, w / 2, h / 2), cornerHeight: min(r, w / 2, h / 2), transform: nil) }
    private static func paint(_ g: CGContext, _ p: CGPath, _ c: Tint, _ line: Tint = edge, _ w: CGFloat = 2.4, halo: Bool = true) {
        g.setLineJoin(.round); if halo { g.setStrokeColor(CGColor(gray: 1, alpha: 0.95)); g.setLineWidth(w + 4.4); g.addPath(p); g.strokePath() }
        g.setFillColor(c.cg()); g.addPath(p); g.fillPath(); g.setStrokeColor(line.cg()); g.setLineWidth(w); g.addPath(p); g.strokePath()
    }

    /// 碗，原点在碗底中间。`full` 是还剩多少粮
    static func bowl(_ g: CGContext, _ full: CGFloat) {
        g.saveGState(); defer { g.restoreGState() }
        if full > 0.03 {
            let h = 10 * full, heap = CGMutablePath(); heap.move(to: CGPoint(x: -15.5, y: -13)); heap.addCurve(to: CGPoint(x: 15.5, y: -13), control1: CGPoint(x: -11, y: -14 - h * 1.5), control2: CGPoint(x: 11, y: -14 - h * 1.5)); heap.closeSubpath(); paint(g, heap, Tint(0xb8763c), Tint(0x7a4a20), 1.8)
            g.setFillColor(Tint(0x8f5626).cg()); for (x, y) in [(-6.0, 0.25), (3, 0.5), (7.5, 0.15), (-1.5, 0.75)] as [(CGFloat, CGFloat)] where y < full { g.fillEllipse(in: CGRect(x: x - 1.6, y: -15 - h * y, width: 3.2, height: 2.4)) }
        }
        let b = CGMutablePath(); b.move(to: CGPoint(x: -18.5, y: -14.5)); b.addLine(to: CGPoint(x: 18.5, y: -14.5)); b.addQuadCurve(to: CGPoint(x: 12, y: 0), control: CGPoint(x: 17.5, y: -1.5)); b.addLine(to: CGPoint(x: -12, y: 0)); b.addQuadCurve(to: CGPoint(x: -18.5, y: -14.5), control: CGPoint(x: -17.5, y: -1.5)); b.closeSubpath()
        paint(g, b, Tint(0xf0643c)); g.setFillColor(Tint(0xff8a63).cg()); g.addPath(box(-15.5, -12.6, 31, 2.6, 1.3)); g.fillPath()
        g.setFillColor(CGColor(gray: 1, alpha: 0.95)); g.fillEllipse(in: CGRect(x: -3.2, y: -7, width: 6.4, height: 4.6)); for x in [-3.9, -1.3, 1.3, 3.9] as [CGFloat] { g.fillEllipse(in: CGRect(x: x - 1.15, y: -9.4 + abs(x) * 0.35, width: 2.3, height: 2.5)) }
    }

    /// 垫子和它后面、上面的东西。先画这些，再画小猫
    static func under(_ g: CGContext, _ m: Mat, _ k: CGFloat) {
        g.saveGState(); defer { g.restoreGState() }
        let u = m.shown, w = m.width / k; g.translateBy(x: m.at.x, y: m.at.y); g.scaleBy(x: k * (0.4 + 0.6 * u), y: k * (0.4 + 0.6 * u)); g.setAlpha(u)
        switch m.kind {
        case .plate: paint(g, box(-w / 2, -1.5, w, 8, 4), Tint(0xffe3b8), Tint(0xc98548)); g.setFillColor(Tint(0xf6a445).cg()); for x in stride(from: -w / 2 + 14, to: w / 2 - 10, by: 17) { g.fillEllipse(in: CGRect(x: x, y: 1.2, width: 3, height: 2.6)) }
        case .cushion: paint(g, box(-w / 2, -5, w, 15, 7.5), Tint(0xf7a8b8), Tint(0x9c4a5e)); g.setFillColor(CGColor(gray: 1, alpha: 0.35)); g.addPath(box(-w / 2 + 7, -2.6, w - 14, 3.2, 1.6)); g.fillPath()
        case .tray:
            paint(g, box(-w / 2, -6, w, 20, 6), Tint(0x4f9d9a), Tint(0x23514f)); g.setFillColor(Tint(0xead9b4).cg()); g.addPath(box(-w / 2 + 3, -5, w - 6, 11, 4)); g.fillPath()
            g.setFillColor(Tint(0xcdb482).cg()); for i in 0..<9 { let x = -w / 2 + 9 + CGFloat(i) * (w - 18) / 8; g.fillEllipse(in: CGRect(x: x, y: -2.4 + CGFloat(i * 7 % 4), width: 2.2, height: 1.7)) }
            let x = -m.way * 30; if m.wet > 0 { g.setFillColor(Tint(0xc7a24e).cg(0.85)); let r = 13 * m.wet; g.fillEllipse(in: CGRect(x: x - r, y: -3.6, width: r * 2, height: 6)) }
            if m.heap > 0 { dropping(g, x, m.heap) }
            if m.sand > 0 { let h = (m.heap > 0 ? 27 : 9) * m.sand, r = (m.heap > 0 ? 21 : 18) * (0.55 + 0.45 * m.sand), d = CGMutablePath(); d.move(to: CGPoint(x: x - r, y: -1)); d.addCurve(to: CGPoint(x: x + r, y: -1), control1: CGPoint(x: x - r * 0.62, y: -h * 1.28), control2: CGPoint(x: x + r * 0.62, y: -h * 1.28)); d.closeSubpath(); g.setFillColor(Tint(0xead9b4).cg()); g.addPath(d); g.fillPath(); g.setStrokeColor(Tint(0xb99b62).cg()); g.setLineWidth(1.6); g.addPath(d); g.strokePath() }
        }
    }
    /// 一坨：三节，越往上越小
    private static func dropping(_ g: CGContext, _ x: CGFloat, _ n: CGFloat) {
        let c = Tint(0x7b4a28), dark = Tint(0x4a2a14)
        for (i, q) in [(11.5, -4.0, 5.0), (8.5, -9.6, 4.4), (5.2, -14.6, 3.8)].enumerated() where CGFloat(i) < n * 3 - 0.01 { let p = CGPath(ellipseIn: CGRect(x: x - q.0, y: q.1 - q.2, width: q.0 * 2, height: q.2 * 2), transform: nil); paint(g, p, c, dark, 1.8, halo: false) }
        if n > 0.95 { let p = CGMutablePath(); p.move(to: CGPoint(x: x - 3, y: -17)); p.addQuadCurve(to: CGPoint(x: x + 3.4, y: -22), control: CGPoint(x: x + 0.4, y: -18.5)); p.addQuadCurve(to: CGPoint(x: x + 3.2, y: -17), control: CGPoint(x: x + 4.6, y: -19)); p.closeSubpath(); paint(g, p, c, dark, 1.6, halo: false) }
    }
    /// 挡在小猫前面的：砂盆的前沿、碗
    static func over(_ g: CGContext, _ m: Mat, _ k: CGFloat) {
        g.saveGState(); defer { g.restoreGState() }
        let u = m.shown, w = m.width / k; g.translateBy(x: m.at.x, y: m.at.y); g.scaleBy(x: k * (0.4 + 0.6 * u), y: k * (0.4 + 0.6 * u)); g.setAlpha(u)
        if m.kind == .tray { paint(g, box(-w / 2, 2, w, 12, 5), Tint(0x5fb3ae), Tint(0x23514f), 2.4, halo: false); g.setFillColor(CGColor(gray: 1, alpha: 0.3)); g.addPath(box(-w / 2 + 6, 4.6, w - 12, 2.4, 1.2)); g.fillPath() }
        if let f = m.bowl { g.translateBy(x: m.way * 40, y: 0); bowl(g, f) }
    }
}
