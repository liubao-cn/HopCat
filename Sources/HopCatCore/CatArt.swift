import CoreGraphics

public enum Eyes: Sendable { case normal, happy, closed, dizzy, wide, angry }

public struct Look: Sendable {
    public var eyes = Eyes.normal
    /// 瞳孔朝哪边看，-1 到 1
    public var gaze = CGPoint.zero
    public var time: CGFloat = 0
    /// 背过头去，不画脸
    public var turnedAway = false
    /// 近侧前爪画在头前面（舔爪子时）
    public var armInFront = false
    public var headphones = false
    /// 过节穿什么
    public var wear: Outfit?
    /// 瞳孔放大多少
    public var pupil: CGFloat = 0
    public init() {}
}

/// 画猫。所有函数都要求画布 y 向下。
public enum CatArt {
    static let line: CGFloat = 3.1, halo: CGFloat = 2.4
    static let phoneTint = Tint(0xff7a59), dark = Tint(0x2d2a33)

    struct Part { let path: CGPath; var width: CGFloat = 0; let color: Tint }

    /// 头像：设置窗口和菜单里用，原点在头的中心
    public static func portrait(_ g: CGContext, _ b: Breed, _ look: Look = Look(), drowsy: Bool = false, flatEars: Bool = false) {
        draw(g, Pose.sit.with([.lookX: 0, .eyeOpen: drowsy ? 0.5 : 1, .ear: flatEars ? 0.85 : drowsy ? 0.35 : 0]), b, look, headOnly: true)
    }

    static func haloColor(_ b: Breed) -> CGColor { b.rim ? CGColor(srgbRed: 0.925, green: 0.94, blue: 1, alpha: 0.92) : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.95) }

    private static func hull(_ p: CGMutablePath, _ x1: CGFloat, _ y1: CGFloat, _ r1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ r2: CGFloat) {
        let dx = x2 - x1, dy = y2 - y1, d = max(hypot(dx, dy), 0.001), nx = dy / d, ny = -dx / d
        p.addLines(between: [CGPoint(x: x1 + nx * r1, y: y1 + ny * r1), CGPoint(x: x2 + nx * r2, y: y2 + ny * r2), CGPoint(x: x2 - nx * r2, y: y2 - ny * r2), CGPoint(x: x1 - nx * r1, y: y1 - ny * r1)])
        p.closeSubpath()
    }
    static func circle(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat? = nil) -> CGRect { CGRect(x: x - rx, y: y - (ry ?? rx), width: rx * 2, height: (ry ?? rx) * 2) }

    private static func headPath(_ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        let p = CGMutablePath(), P = { (x: CGFloat, y: CGFloat) in CGPoint(x: x, y: y) }
        p.move(to: P(-rx, 4))
        p.addCurve(to: P(0, -ry), control1: P(-rx, -ry * 0.74), control2: P(-rx * 0.6, -ry))
        p.addCurve(to: P(rx, 4), control1: P(rx * 0.6, -ry), control2: P(rx, -ry * 0.74))
        p.addCurve(to: P(0, ry), control1: P(rx, ry * 0.84), control2: P(rx * 0.5, ry))
        p.addCurve(to: P(-rx, 4), control1: P(-rx * 0.5, ry), control2: P(-rx, ry * 0.84))
        p.closeSubpath()
        return p
    }
    private static func earPath(_ s: CGFloat) -> CGPath {
        let p = CGMutablePath(), P = { (x: CGFloat, y: CGFloat) in CGPoint(x: x * s, y: y * s) }
        p.move(to: P(-11.5, 8))
        p.addQuadCurve(to: P(-4, -20), control: P(-11, -9))
        p.addQuadCurve(to: P(2.6, -20), control: P(-1, -24.5))
        p.addQuadCurve(to: P(11.5, 8), control: P(10.5, -8))
        p.closeSubpath()
        return p
    }

    static func draw(_ g: CGContext, _ p: Pose, _ b: Breed, _ o: Look, headOnly: Bool = false, under: [Layer] = []) {
        let rx = 28.5 + (b.chubby ? 2.5 : 0) - (b.slim ? 2.5 : 0), ry = 23.5 + (b.chubby ? 0.8 : 0) - (b.slim ? 0.8 : 0)
        let earSize: CGFloat = b.chubby ? 0.84 : b.slim ? 1.14 : 1, earX: CGFloat = 16.5 + (b.chubby ? 1.5 : 0)
        let legC = b.leg ?? b.base, tailC = b.tail ?? b.base, lx = clamp(p[.lookX], -1.9, 1.9), ly = clamp(p[.lookY], -1, 1)
        var layers = under

        func leg(_ sx: CGFloat, _ sy: CGFloat, _ fx: CGFloat, _ fy: CGFloat, _ c: Tint, _ paw: Tint, _ w: CGFloat) -> [Part] {
            let l = CGMutablePath(); l.move(to: CGPoint(x: sx, y: sy)); l.addLine(to: CGPoint(x: fx, y: fy))
            return [Part(path: l, width: w, color: c), Part(path: CGPath(ellipseIn: circle(fx + 1.8, fy - 0.6, 6.4, 4.4), transform: nil), color: paw)]
        }

        if !headOnly {
            /* 尾巴和远侧的腿 */
            var pts = [CGPoint(x: p[.hipx] - p[.hipr] * 0.82, y: p[.hipy] + p[.hipr] * 0.1)]
            let seg: CGFloat = b.fluffy ? 9.6 : 9.2, tw: CGFloat = b.fluffy ? 15 : b.slim ? 7.4 : 9.2
            for k in [Pose.Key.t0, .t1, .t2, .t3, .t4] { let q = pts[pts.count - 1], a = p[k] * .pi; pts.append(CGPoint(x: q.x + cos(a) * seg, y: q.y + sin(a) * seg)) }
            let tail = CGMutablePath(); tail.move(to: pts[0])
            for i in 1..<(pts.count - 1) { tail.addQuadCurve(to: CGPoint(x: (pts[i].x + pts[i + 1].x) / 2, y: (pts[i].y + pts[i + 1].y) / 2), control: pts[i]) }
            tail.addLine(to: pts[5])
            let far = [Part(path: tail, width: tw, color: tailC)]
                + leg(p[.chx] + 1, p[.chy] + 4, p[.ffx], p[.ffy], legC.shaded(0.87), b.paw.shaded(0.87), 9)
                + leg(p[.hipx] + 3, p[.hipy] + 3, p[.bfx], p[.bfy], legC.shaded(0.87), b.paw.shaded(0.87), 10)
            layers.append((far, {
                if let s = b.stripe {
                    g.saveGState(); g.setLineCap(.butt); g.setLineDash(phase: -9, lengths: [4.5, 6]); g.setLineWidth(tw); g.setStrokeColor(s.cg()); g.addPath(tail); g.strokePath(); g.restoreGState()
                }
                if let t = b.tip { g.setLineWidth(tw); g.setStrokeColor(t.cg()); g.move(to: pts[4]); g.addLine(to: pts[5]); g.strokePath() }
            }))

            /* 身子和近侧的腿 */
            let body = CGMutablePath()
            hull(body, p[.hipx], p[.hipy], p[.hipr], p[.midx], p[.midy], p[.midr]); hull(body, p[.midx], p[.midy], p[.midr], p[.chx], p[.chy], p[.chr])
            body.addEllipse(in: circle(p[.hipx], p[.hipy], p[.hipr])); body.addEllipse(in: circle(p[.midx], p[.midy], p[.midr])); body.addEllipse(in: circle(p[.chx], p[.chy], p[.chr]))
            let front = leg(p[.chx] - 2, p[.chy] + 5, p[.fnx], p[.fny], legC, b.paw, 9.6), back = leg(p[.hipx] + 1, p[.hipy] + 4, p[.bnx], p[.bny], legC, b.paw, 11)
            func spine(_ t: CGFloat) -> (x: CGFloat, y: CGFloat, r: CGFloat, nx: CGFloat, ny: CGFloat) {
                let first = t < 0.5, u = first ? t * 2 : t * 2 - 1
                let A = first ? (p[.hipx], p[.hipy], p[.hipr]) : (p[.midx], p[.midy], p[.midr]), C = first ? (p[.midx], p[.midy], p[.midr]) : (p[.chx], p[.chy], p[.chr])
                let dx = C.0 - A.0, dy = C.1 - A.1, d = max(hypot(dx, dy), 0.001)
                return (lerp(A.0, C.0, u), lerp(A.1, C.1, u), lerp(A.2, C.2, u), dy / d, -dx / d)
            }
            func blob(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ c: CGFloat, _ rot: CGFloat, _ t: Tint) {
                g.saveGState(); g.translateBy(x: x, y: y); g.rotate(by: rot); g.setFillColor(t.cg()); g.fillEllipse(in: circle(0, 0, a, c)); g.restoreGState()
            }
            layers.append(([Part(path: body, color: b.base)] + back + (o.armInFront ? [] : front), {
                g.saveGState(); g.addPath(body); g.clip(using: .winding)
                if b.belly != b.base { let s = spine(0.96); blob(s.x - s.nx * s.r * 0.75, s.y - s.ny * s.r * 0.75, s.r * 0.85, s.r * 1.05, 0, b.belly) }
                if let c = b.saddle { let s = spine(0.3); blob(s.x + s.nx * s.r * 0.7, s.y + s.ny * s.r * 0.7, s.r * 1.5, s.r * 0.8, atan2(s.nx, -s.ny), c) }
                for (i, q) in [(0.12, 0.45, 1.0), (0.72, 0.72, 0.78)].enumerated() where i < b.spots.count {
                    let s = spine(q.0); blob(s.x + s.nx * s.r * q.1, s.y + s.ny * s.r * q.1, s.r * q.2, s.r * q.2 * 0.8, 0.5, b.spots[i])
                }
                if let c = b.stripe {
                    g.setStrokeColor(c.cg()); g.setLineWidth(4.2)
                    for t in [0.05, 0.32, 0.6, 0.86] as [CGFloat] { let s = spine(t); g.move(to: CGPoint(x: s.x + s.nx * (s.r + 2), y: s.y + s.ny * (s.r + 2))); g.addLine(to: CGPoint(x: s.x + s.nx * s.r * 0.28, y: s.y + s.ny * s.r * 0.28)); g.strokePath() }
                }
                g.restoreGState()
                if p[.haunch] > 3 {
                    g.setStrokeColor(b.outline.cg(0.42)); g.setLineWidth(2)
                    g.addArc(center: CGPoint(x: p[.hipx] + 1, y: p[.hipy] + 2.5), radius: p[.haunch], startAngle: -1.25, endAngle: 0.55, clockwise: false); g.strokePath()
                }
                if o.wear != .scarf { collar(g, p, b) }
            }))
            if o.wear == .scarf { layers.append(scarf(g, p)) }
        }

        /* 头 */
        let hx = headOnly ? 0 : p[.hdx], hy = headOnly ? 0 : p[.hdy], head = headPath(rx, ry), ear = earPath(earSize), flat = clamp(p[.ear], 0, 1)
        func earAt(_ s: CGFloat) -> CGAffineTransform {
            CGAffineTransform(translationX: s * (earX + flat * 3.5) - lx * 1.6, y: -15.5 + flat * 7).rotated(by: s * (15 + flat * 58) * .pi / 180).scaledBy(x: s, y: 1)
        }
        let place = CGAffineTransform(translationX: hx, y: hy).rotated(by: p[.hdr])
        func placed(_ q: CGPath, _ t: CGAffineTransform = .identity) -> CGPath { let m = CGMutablePath(); m.addPath(q, transform: t.concatenating(place)); return m }
        layers.append(([Part(path: placed(ear, earAt(-1)), color: b.ears ?? b.capL ?? b.base), Part(path: placed(ear, earAt(1)), color: b.ears ?? b.capR ?? b.base), Part(path: placed(head), color: b.base)], {
            g.saveGState(); g.concatenate(place)
            for s in [-1, 1] as [CGFloat] { g.saveGState(); g.concatenate(earAt(s)); g.scaleBy(x: 0.56, y: 0.6); g.translateBy(x: 0, y: 1); g.setFillColor(b.earIn.cg()); g.addPath(ear); g.fillPath(); g.restoreGState() }
            g.setFillColor(b.base.cg()); g.addPath(head); g.fillPath()
            g.saveGState(); g.addPath(head); g.clip()
            let fx = lx * 9, gp = b.capGap, P = { (x: CGFloat, y: CGFloat) in CGPoint(x: x, y: y) }
            var caps: [(Tint, CGPath)] = []
            /* 头顶的花色。描一遍边，免得底色从缝里透出来 */
            func cap(_ c: Tint, _ s: CGFloat, _ dx: CGFloat, _ y: CGFloat, _ mx: CGFloat, _ my: CGFloat, _ end: CGFloat) {
                let q = CGMutablePath(); q.move(to: P(fx + s * gp * 0.35, -30)); q.addQuadCurve(to: P(fx + s * (gp + dx), y), control: P(fx + s * gp * 0.7, -9)); q.addQuadCurve(to: P(s * 40, end), control: P(fx + s * mx, my)); q.addLine(to: P(s * 40, -30)); q.closeSubpath()
                g.setFillColor(c.cg()); g.addPath(q); g.fillPath(); caps.append((c, q))
            }
            if let c = b.capL { cap(c, -1, 5, 1, 22, 9, 6) }
            if let c = b.capR { cap(c, 1, 4, -1, 21, 6, 2) }
            if let c = b.mask, !o.turnedAway, let grad = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [c.cg(), c.cg(), c.cg(0)] as CFArray, locations: [0, 0.62, 1]) {
                g.drawRadialGradient(grad, startCenter: P(fx, 6), startRadius: 4, endCenter: P(fx, 5), endRadius: 22, options: .drawsBeforeStartLocation)
            }
            if let c = b.stripe {
                g.setStrokeColor(c.cg())
                func L(_ w: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) { g.setLineWidth(w); g.move(to: P(x1, y1)); g.addLine(to: P(x2, y2)); g.strokePath() }
                L(3.6, fx, -25, fx, -13); L(3.6, fx - 7.5, -25, fx - 6.5, -15); L(3.6, fx + 7.5, -25, fx + 6.5, -15)
                L(3, -rx - 1, 3, -rx + 6, 4); L(3, -rx, 10, -rx + 7, 9); L(3, rx + 1, 3, rx - 6, 4); L(3, rx, 10, rx - 7, 9)
            }
            if !o.turnedAway { face(g, p, b, lx, ly, o) }
            g.restoreGState()
            for (c, q) in caps { g.saveGState(); g.addPath(q); g.clip(); g.setStrokeColor(c.cg()); g.setLineWidth(1.6); g.addPath(head); g.strokePath(); g.restoreGState() }
            if o.headphones { phones(g, rx, ry) }
            g.restoreGState()
        }))
        if let w = o.wear { layers.append(contentsOf: hat(g, w, place, lx)) }
        if o.armInFront, !headOnly {
            let l = CGMutablePath(); l.move(to: CGPoint(x: p[.chx] + 4, y: p[.chy] + 6)); l.addLine(to: CGPoint(x: p[.fnx], y: p[.fny]))
            layers.append(([Part(path: l, width: 9.6, color: legC), Part(path: CGPath(ellipseIn: circle(p[.fnx], p[.fny] - 1, 6.6, 6), transform: nil), color: b.paw)], {}))
        }

        g.saveGState(); g.setLineJoin(.round); g.setLineCap(.round)
        func pass(_ parts: [Part], _ extra: CGFloat, _ c: CGColor) { g.setStrokeColor(c); for q in parts { g.setLineWidth(q.width + extra * 2); g.addPath(q.path); g.strokePath() } }
        /* 最外圈白边：什么壁纸、什么窗口上都看得清 */
        for l in layers { pass(l.parts, line + halo, haloColor(b)) }
        for l in layers {
            pass(l.parts, line, b.outline.cg())
            for q in l.parts {
                g.addPath(q.path)
                if q.width > 0 { g.setStrokeColor(q.color.cg()); g.setLineWidth(q.width); g.strokePath() } else { g.setFillColor(q.color.cg()); g.fillPath(using: .winding) }
            }
            l.detail()
        }
        g.restoreGState()
    }

    private static func collar(_ g: CGContext, _ p: Pose, _ b: Breed) {
        g.saveGState(); g.translateBy(x: lerp(p[.chx], p[.hdx], 0.36), y: lerp(p[.chy], p[.hdy], 0.36)); g.rotate(by: atan2(p[.hdy] - p[.chy], p[.hdx] - p[.chx]) + .pi / 2)
        g.setStrokeColor(Tint(0xe2574c).cg()); g.setLineWidth(5); g.move(to: CGPoint(x: -10.5, y: 0)); g.addQuadCurve(to: CGPoint(x: 10.5, y: 0), control: CGPoint(x: 0, y: 5)); g.strokePath(); g.restoreGState()
        let bell = circle(p[.hdx] + p[.lookX] * 5, p[.hdy] + 27.5, 4.3)
        g.setFillColor(Tint(0xffcf4a).cg()); g.fillEllipse(in: bell); g.setStrokeColor(b.outline.cg()); g.setLineWidth(1.8); g.strokeEllipse(in: bell)
    }

    private static func face(_ g: CGContext, _ p: Pose, _ b: Breed, _ lx: CGFloat, _ ly: CGFloat, _ o: Look) {
        let fx = lx * 9, fy = ly * 3.5, ink = b.rim ? Tint(0x0c0d11) : b.outline, P = { (x: CGFloat, y: CGFloat) in CGPoint(x: x, y: y) }
        if b.mask == nil { g.setFillColor(b.muzzle.cg()); g.fillEllipse(in: circle(fx, 12 + fy, 10.5, 7.6)) }
        if b.mask == nil, !b.rim { g.setFillColor(CGColor(srgbRed: 1, green: 0.47, blue: 0.43, alpha: 0.3)); for s in [-1, 1] as [CGFloat] { g.fillEllipse(in: circle(fx + s * 19, 10 + fy, 4.6, 2.8)) } }
        for s in [-1, 1] as [CGFloat] {
            let side = max(0, s * lx)
            g.saveGState(); g.translateBy(x: fx + s * 11.8 * (1 - 0.1 * side), y: 1.5 + fy); g.scaleBy(x: 1 - 0.3 * side * (abs(lx) > 0.3 ? 1 : 0.4), y: 1); eye(g, s, p, b, ink, o); g.restoreGState()
        }
        let ny = 7.6 + fy
        g.setFillColor(b.nose.cg()); g.move(to: P(fx - 3, ny - 1.4)); g.addQuadCurve(to: P(fx + 3, ny - 1.4), control: P(fx, ny - 2.6)); g.addQuadCurve(to: P(fx, ny + 2), control: P(fx + 1.6, ny + 1.8)); g.addQuadCurve(to: P(fx - 3, ny - 1.4), control: P(fx - 1.6, ny + 1.8)); g.fillPath()
        let m = p[.mouth]
        if m > 0.08 {
            g.setFillColor(Tint(0x7b2a2f).cg()); g.fillEllipse(in: circle(fx, ny + 5 + m * 2.6, 3.2 + m * 2, 1.4 + m * 4.6))
            g.setFillColor(Tint(0xf08a8a).cg()); g.fillEllipse(in: circle(fx, ny + 6.6 + m * 4.4, 2 + m * 1.4, m * 2.2))
        } else {
            g.setStrokeColor((b.mask == nil ? ink : Tint(0x1f1410)).cg()); g.setLineWidth(1.9); g.move(to: P(fx - 5, ny + 3.2)); g.addQuadCurve(to: P(fx, ny + 3), control: P(fx - 2.6, ny + 6.4)); g.addQuadCurve(to: P(fx + 5, ny + 3.2), control: P(fx + 2.6, ny + 6.4)); g.strokePath()
        }
    }

    private static func eye(_ g: CGContext, _ s: CGFloat, _ p: Pose, _ b: Breed, _ ink: Tint, _ o: Look) {
        let P = { (x: CGFloat, y: CGFloat) in CGPoint(x: x, y: y) }
        g.setStrokeColor(ink.cg())
        switch o.eyes {
        case .happy, .closed:
            let up = o.eyes == .happy
            if b.rim { g.setStrokeColor(Tint(0xe9e3c4).cg()) } else if b.mask != nil { g.setStrokeColor(Tint(0xf1e2c8).cg()) }
            g.setLineWidth(2.9); g.move(to: P(-5.4, up ? 2 : -1)); g.addQuadCurve(to: P(5.4, up ? 2 : -1), control: P(0, up ? -6.6 : 4.8)); g.strokePath()
        case .dizzy:
            g.setFillColor(CGColor(gray: 1, alpha: 1)); g.fillEllipse(in: circle(0, 0, 7)); g.setStrokeColor(Tint(0x2b2b33).cg()); g.setLineWidth(1.9)
            for i in 0...26 { let u = CGFloat(i) / 26, a = u * tau * 1.9 + o.time * 7 * s, r = 0.6 + u * 5.3, q = P(cos(a) * r, sin(a) * r); if i == 0 { g.move(to: q) } else { g.addLine(to: q) } }
            g.strokePath()
        case .normal, .wide, .angry:
            let wide = o.eyes == .wide, open = clamp(p[.eyeOpen], 0.06, 1), rx: CGFloat = wide ? 7.4 : 6.2, ry = (wide ? 7.8 : 7) * open, y0 = (1 - open) * 2
            g.setFillColor(wide ? CGColor(gray: 1, alpha: 1) : b.eye.cg()); g.fillEllipse(in: circle(0, y0, rx, ry))
            g.saveGState(); g.addEllipse(in: circle(0, y0, rx, ry)); g.clip()
            let px = clamp(o.gaze.x, -1, 1) * 1.5, py = clamp(o.gaze.y, -1, 1) * 1.4
            g.setFillColor(Tint(0x15131a).cg()); g.fillEllipse(in: circle(px, py + y0, wide ? 3.1 : 4.5 + o.pupil, wide ? 3.4 : 5.9 + o.pupil * 0.6))
            g.setFillColor(CGColor(gray: 1, alpha: 1)); g.fillEllipse(in: circle(px - 1.7, py - 2.4, 1.75)); g.setFillColor(CGColor(gray: 1, alpha: 0.7)); g.fillEllipse(in: circle(px + 1.7, py + 2.2, 0.9))
            g.restoreGState()
            if o.eyes == .angry { g.setLineWidth(3.6); g.move(to: P(-s * 6.8, -2.2)); g.addLine(to: P(s * 6.6, -7.6)); g.strokePath() }
            else if open < 0.82 { g.setLineWidth(2.6); g.move(to: P(-rx, y0 - ry * 0.5)); g.addQuadCurve(to: P(rx, y0 - ry * 0.5), control: P(0, y0 - ry * 1.35)); g.strokePath() }
        }
    }

    private static func phones(_ g: CGContext, _ rx: CGFloat, _ ry: CGFloat) {
        for (w, c) in [(8.2, dark), (4, phoneTint)] as [(CGFloat, Tint)] {
            g.setStrokeColor(c.cg()); g.setLineWidth(w); g.move(to: CGPoint(x: -rx + 0.5, y: 0)); g.addCurve(to: CGPoint(x: rx - 0.5, y: 0), control1: CGPoint(x: -rx - 1, y: -ry - 18), control2: CGPoint(x: rx + 1, y: -ry - 18)); g.strokePath()
        }
        for s in [-1, 1] as [CGFloat] {
            let cup = CGPath(roundedRect: CGRect(x: s * rx - 5.5, y: -7, width: 11, height: 20), cornerWidth: 5, cornerHeight: 5, transform: nil)
            g.setFillColor(phoneTint.cg()); g.addPath(cup); g.fillPath(); g.setStrokeColor(dark.cg()); g.setLineWidth(2.6); g.addPath(cup); g.strokePath()
        }
    }

    /// 扒在程序坞边沿上的小爪子
    static func paw(_ g: CGContext, _ b: Breed, _ at: CGPoint, _ rot: CGFloat, _ k: CGFloat) {
        g.saveGState(); g.translateBy(x: at.x, y: at.y); g.rotate(by: rot); g.scaleBy(x: k, y: k); g.setLineCap(.round)
        let r = circle(0, 0, 8.4, 7)
        g.setStrokeColor(haloColor(b)); g.setLineWidth(11); g.strokeEllipse(in: r); g.setStrokeColor(b.outline.cg()); g.setLineWidth(6.2); g.strokeEllipse(in: r); g.setFillColor(b.paw.cg()); g.fillEllipse(in: r)
        g.setLineWidth(1.7); for s in [-2.7, 2.7] as [CGFloat] { g.move(to: CGPoint(x: s, y: 2)); g.addLine(to: CGPoint(x: s, y: 5.6)); g.strokePath() }
        g.restoreGState()
    }

    public static func paws(_ g: CGContext, _ b: Breed, at spots: [CGPoint], scale: CGFloat) { for s in spots { paw(g, b, s, 0, scale) } }

    static func star(_ g: CGContext, _ at: CGPoint, _ r: CGFloat, _ spin: CGFloat) {
        g.saveGState(); g.translateBy(x: at.x, y: at.y); g.rotate(by: spin); g.setLineJoin(.round)
        let p = CGMutablePath(); for i in 0..<10 { let a = CGFloat(i) * .pi / 5 - .pi / 2, q = i % 2 == 1 ? r * 0.46 : r, c = CGPoint(x: cos(a) * q, y: sin(a) * q); if i == 0 { p.move(to: c) } else { p.addLine(to: c) } }; p.closeSubpath()
        g.setLineWidth(2.4); g.setStrokeColor(Tint(0x7a4b08).cg()); g.addPath(p); g.strokePath(); g.setFillColor(Tint(0xffc93c).cg()); g.addPath(p); g.fillPath(); g.restoreGState()
    }
}
