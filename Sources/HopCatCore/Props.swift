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
        case .rug:   // 换猫时踩的小地毯，两头有穗子
            g.setLineCap(.round); for (w1, c) in [(4.6, CGColor(gray: 1, alpha: 0.95)), (1.8, Tint(0x9c4a5e).cg())] as [(CGFloat, CGColor)] { g.setStrokeColor(c); g.setLineWidth(w1); for s in [-1, 1] as [CGFloat] { for y in [0, 3, 6] as [CGFloat] { g.move(to: CGPoint(x: s * w / 2, y: y)); g.addLine(to: CGPoint(x: s * (w / 2 + 5), y: y + 1)) } }; g.strokePath() }
            paint(g, box(-w / 2, -1.5, w, 9, 3), Tint(0xe8788c), Tint(0x8d3f55)); g.setFillColor(Tint(0xffd9a0).cg()); for x in stride(from: -w / 2 + 12, to: w / 2 - 8, by: 20) { g.fill(CGRect(x: x, y: -1.5, width: 5, height: 9)) }; g.setStrokeColor(Tint(0x8d3f55).cg()); g.setLineWidth(2.4); g.addPath(box(-w / 2, -1.5, w, 9, 3)); g.strokePath()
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

    /// 小包袱：一根小棍挑着，换班走的那只背着
    static func bundle(_ g: CGContext, _ p: Pose) {
        g.saveGState(); defer { g.restoreGState() }; g.translateBy(x: p[.chx] - 4, y: p[.chy] - 25); g.setLineCap(.round)
        for (w, c) in [(9.6, CGColor(gray: 1, alpha: 0.95)), (5.4, edge.cg()), (2.8, Tint(0xc98548).cg())] as [(CGFloat, CGColor)] { g.setStrokeColor(c); g.setLineWidth(w); g.move(to: CGPoint(x: 18, y: 25)); g.addLine(to: CGPoint(x: -36, y: -1)); g.strokePath() }
        let sack = CGMutablePath(); sack.move(to: CGPoint(x: -36, y: 2)); sack.addQuadCurve(to: CGPoint(x: -46, y: 17), control: CGPoint(x: -47, y: 6)); sack.addQuadCurve(to: CGPoint(x: -22, y: 17), control: CGPoint(x: -34, y: 31)); sack.addQuadCurve(to: CGPoint(x: -32, y: 2), control: CGPoint(x: -21, y: 6)); sack.closeSubpath()
        paint(g, sack, Tint(0xe2574c)); g.setFillColor(CGColor(gray: 1, alpha: 0.9)); for (x, y) in [(-39, 11), (-30, 10), (-35, 18), (-27, 17)] as [(CGFloat, CGFloat)] { g.fillEllipse(in: CGRect(x: x - 1.8, y: y - 1.8, width: 3.6, height: 3.6)) }
        for s in [-1, 1] as [CGFloat] { let k = CGMutablePath(); k.move(to: CGPoint(x: -34, y: 2)); k.addQuadCurve(to: CGPoint(x: -34 + s * 9, y: -6), control: CGPoint(x: -34 + s * 3, y: -7)); k.addQuadCurve(to: CGPoint(x: -34, y: 2), control: CGPoint(x: -34 + s * 9, y: 1)); k.closeSubpath(); paint(g, k, Tint(0xe2574c), edge, 2, halo: false) }
    }

    /// 小键盘，原点在上沿正中。`hits` 是两只爪子底下的键：横坐标，和刚砸下去的劲儿
    static func keyboard(_ g: CGContext, _ w: CGFloat, _ hits: [(CGFloat, CGFloat)]) {
        paint(g, box(-w / 2, 0, w, 14, 3.4), Tint(0xf3eee6), Tint(0x4a3a30), 2.4); g.setFillColor(Tint(0xcfc4b6).cg()); g.addPath(box(-w / 2 + 1.6, 10.6, w - 3.2, 2.2, 1)); g.fillPath()
        let n = Int((w - 6) / 7.4), step = (w - 6) / CGFloat(n)
        for row in 0..<2 { for i in 0..<n {
            let x = -w / 2 + 3 + CGFloat(i) * step, on = hits.map { abs(x + step / 2 - $0.0) < step * 1.1 ? $0.1 : 0 }.max() ?? 0
            g.setFillColor((on > 0.05 ? Tint(0xff8a3d) : Tint(0xffffff)).cg()); let k = box(x + 0.7, 1.6 + CGFloat(row) * 4.4 + on * 0.8, step - 1.4, 3.5, 1); g.addPath(k); g.fillPath(); g.setStrokeColor(Tint(0xa89b8c).cg(0.8)); g.setLineWidth(0.7); g.addPath(k); g.strokePath()
        } }
        /* 砸下去的那一下，旁边迸几道短线 */
        g.setLineCap(.round); for (x, f) in hits where f > 0.12 { for (w1, c) in [(4.2, CGColor(gray: 1, alpha: 0.95 * f)), (2, Tint(0xf0643c).cg(f))] as [(CGFloat, CGColor)] { g.setStrokeColor(c); g.setLineWidth(w1); for a in [-2.75, -0.39] as [CGFloat] { let r: CGFloat = 11.5 + (1 - f) * 4; for d in [-0.32, 0.32] as [CGFloat] { g.move(to: CGPoint(x: x + cos(a + d) * r, y: -3 + sin(a + d) * r)); g.addLine(to: CGPoint(x: x + cos(a + d) * (r + 5), y: -3 + sin(a + d) * (r + 5))) } }; g.strokePath() } }
    }

    /// 放大镜：镜片正中在 `at`，柄伸到 `hand`；镜片里是那只眼睛，放大了一圈。`k` 是小猫的大小
    static func lens(_ g: CGContext, _ at: CGPoint, _ hand: CGPoint, _ k: CGFloat, _ b: Breed, look: CGPoint, blink: CGFloat) {
        g.saveGState(); defer { g.restoreGState() }; g.setLineCap(.round); let r = 15 * k, a = atan2(hand.y - at.y, hand.x - at.x), rim = CGPoint(x: at.x + cos(a) * r, y: at.y + sin(a) * r), ring = CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)
        for (w, c) in [(11, CGColor(gray: 1, alpha: 0.95)), (6.8, edge.cg()), (3.6, Tint(0xc98548).cg())] as [(CGFloat, CGColor)] { g.setStrokeColor(c); g.setLineWidth(w * k); g.move(to: rim); g.addLine(to: hand); g.strokePath() }
        g.setStrokeColor(CGColor(gray: 1, alpha: 0.95)); g.setLineWidth(9 * k); g.strokeEllipse(in: ring)
        g.saveGState(); g.addEllipse(in: ring); g.clip(); g.setFillColor((b.mask ?? b.base).cg()); g.fill(ring); g.setFillColor(Tint(0xdff1fb).cg(0.45)); g.fill(ring)
        g.translateBy(x: at.x, y: at.y); g.scaleBy(x: k, y: k * max(blink, 0.08)); g.setFillColor(b.eye.cg()); g.fillEllipse(in: CGRect(x: -11.4, y: -12.4, width: 22.8, height: 24.8)); g.setFillColor(Tint(0x15131a).cg()); g.fillEllipse(in: CGRect(x: look.x * 3 - 7.6, y: look.y * 3 - 9.4, width: 15.2, height: 18.8))
        g.setFillColor(CGColor(gray: 1, alpha: 1)); g.fillEllipse(in: CGRect(x: look.x * 3 - 6, y: look.y * 3 - 7.6, width: 6, height: 6)); g.setFillColor(CGColor(gray: 1, alpha: 0.7)); g.fillEllipse(in: CGRect(x: look.x * 3 + 1.4, y: look.y * 3 + 3, width: 3, height: 3)); g.restoreGState()
        g.setStrokeColor(edge.cg()); g.setLineWidth(5 * k); g.strokeEllipse(in: ring); g.setStrokeColor(Tint(0xffd45c).cg()); g.setLineWidth(2.4 * k); g.strokeEllipse(in: ring)
        g.setStrokeColor(CGColor(gray: 1, alpha: 0.8)); g.setLineWidth(2 * k); g.addArc(center: at, radius: r * 0.74, startAngle: -2.5, endAngle: -1.7, clockwise: false); g.strokePath()
    }

    /// 逗猫棒：鼠标是棒子尖，一截线吊着羽毛
    static func wand(_ g: CGContext, _ hand: CGPoint, _ f: CGPoint) {
        g.saveGState(); defer { g.restoreGState() }; g.setLineCap(.round); g.setLineJoin(.round)
        let end = CGPoint(x: hand.x + 34, y: hand.y - 42), sag = CGPoint(x: (hand.x + f.x) / 2, y: (hand.y + f.y) / 2 + 9)
        for (w, c) in [(7, CGColor(gray: 1, alpha: 0.95)), (4, edge.cg()), (2, Tint(0xd99a5b).cg())] as [(CGFloat, CGColor)] { g.setStrokeColor(c); g.setLineWidth(w); g.move(to: hand); g.addLine(to: end); g.strokePath() }
        for (w, c) in [(3.4, CGColor(gray: 1, alpha: 0.9)), (1.4, Tint(0x6b5a50).cg())] as [(CGFloat, CGColor)] { g.setStrokeColor(c); g.setLineWidth(w); g.move(to: hand); g.addQuadCurve(to: f, control: sag); g.strokePath() }
        g.translateBy(x: f.x, y: f.y); g.rotate(by: atan2(f.y - hand.y, f.x - hand.x) - .pi / 2)
        func plume(_ a: CGFloat, _ long: CGFloat, _ c: UInt32, _ d: UInt32) {
            g.saveGState(); g.rotate(by: a); let p = CGMutablePath(); p.move(to: .zero); p.addQuadCurve(to: CGPoint(x: -1, y: long), control: CGPoint(x: -10, y: long * 0.55)); p.addQuadCurve(to: .zero, control: CGPoint(x: 9, y: long * 0.5)); p.closeSubpath()
            paint(g, p, Tint(c), Tint(d), 1.8); g.setStrokeColor(Tint(d).cg(0.8)); g.setLineWidth(1.1); g.move(to: .zero); g.addLine(to: CGPoint(x: -0.6, y: long * 0.8)); g.strokePath(); g.restoreGState()
        }
        plume(0.5, 24, 0xffd45c, 0x9a6a14); plume(-0.5, 24, 0x7fd0c4, 0x2f7a72); plume(0, 31, 0xff7a59, 0x8f3420)
        paint(g, CGPath(ellipseIn: CGRect(x: -4, y: -4, width: 8, height: 8), transform: nil), Tint(0xffcf4a), edge, 1.8); g.setFillColor(edge.cg()); g.fillEllipse(in: CGRect(x: -0.9, y: 0.6, width: 1.8, height: 1.8))
    }
}
