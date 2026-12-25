import CoreGraphics

/// 按小猫此刻的状态画出画面（不含气泡文字和小特效）。坐标是 y 向下的全局坐标。
public enum Scene {
    /// 画布该以哪里为中心
    public static func center(_ b: Brain) -> CGPoint {
        if b.mode == .hide || b.inCorner { return b.peekPlace(b.peek) }
        let up = 40 * b.scale; if let m = b.mat, b.mode == .life || b.mode == .hop { return CGPoint(x: (m.at.x + b.feet.x) / 2, y: (m.at.y + b.feet.y) / 2 - up) }
        return CGPoint(x: b.feet.x + up * sin(b.tilt), y: b.feet.y - up * cos(b.tilt))
    }

    public static func draw(_ g: CGContext, _ b: Brain) {
        g.saveGState(); defer { g.restoreGState() }
        if let m = b.mat { Props.under(g, m, b.scale) }; defer { if let m = b.mat { Props.over(g, m, b.scale) } }
        g.saveGState(); defer { g.restoreGState() }
        switch b.mode {
        case .hide: peeking(g, b)
        case .roam where b.inCorner: peeking(g, b)
        case .swing: swinging(g, b)
        default:
            if b.clipped { clipBehindDock(g, b) }
            if let r = b.ledgeClip { g.clip(to: r) }
            if b.mode == .dash, abs(b.speed) > 900 { speedLines(g, b) }
            if b.grounded { if b.leg?.inside == true { let s = b.dock.screen; g.clip(to: CGRect(x: s.minX, y: b.dock.menuBar, width: s.width, height: s.height)) }; streaks(g, b) }
            body(g, b)
            if b.mode == .dizzy { let h = b.head, k = b.scale; for i in 0..<3 { let a = b.time * 5 + CGFloat(i) * tau / 3; CatArt.star(g, CGPoint(x: h.x + cos(a) * 25 * k, y: h.y - 33 * k + sin(a) * 7 * k), 8.5 * k, b.time * 2) } }
        }
    }

    private static func look(_ b: Brain) -> Look {
        var l = Look(); l.eyes = b.eyes; l.gaze = b.gaze; l.time = b.time; l.turnedAway = b.turnedAway; l.armInFront = b.armInFront; l.headphones = b.headphones; l.pupil = b.temperID == .hyper || b.temperID == .cling ? 0.5 : 0
        return l
    }

    /// 只留程序坞外面的部分，看起来就像躲在它后面
    private static func clipBehindDock(_ g: CGContext, _ b: Brain) {
        let s = b.dock.screen, e = b.hideout.edge
        switch b.hideout.side {
        case .bottom: g.clip(to: CGRect(x: s.minX, y: s.minY, width: s.width, height: s.height - e))
        case .left: g.clip(to: CGRect(x: s.minX + e, y: s.minY, width: s.width - e, height: s.height))
        case .right: g.clip(to: CGRect(x: s.minX, y: s.minY, width: s.width - e, height: s.height))
        }
    }

    private static func peeking(_ g: CGContext, _ b: Brain) {
        guard b.peek > 0.02 else { return }
        let p = b.peekPlace(b.peek), k = b.scale, h = b.hideout, side = h.side
        g.saveGState(); clipBehindDock(g, b); g.translateBy(x: p.x, y: p.y + b.nod * k); g.rotate(by: b.peekTilt); g.scaleBy(x: k * b.peekTurn, y: k); CatArt.draw(g, b.pose, b.breed, look(b), headOnly: true)
        if b.holdsBowl { g.translateBy(x: b.pose[.lookX] * 9, y: 29); g.rotate(by: 0.05); Props.bowl(g, 0) }   // 饿了：叼着空碗
        g.restoreGState()
        guard b.peek > 0.62 else { return }
        if side == .bottom { for s in [-1, 1] as [CGFloat] { CatArt.paw(g, b.breed, CGPoint(x: h.along + s * 21 * k, y: b.dock.point(0, h.edge - 1.5 * k, side: side).y), 0, k) } }
        else { let x = b.dock.point(0, h.edge - 1.5 * k, side: side).x; for d in [27, 42] as [CGFloat] { CatArt.paw(g, b.breed, CGPoint(x: x, y: h.along + d * k), side.wallAngle, k) } }
    }

    private static func swinging(_ g: CGContext, _ b: Brain) {
        guard b.swingOut > 0.02, let pivot = b.swingPivot else { return }
        g.clip(to: CGRect(x: pivot.x - 400, y: pivot.y, width: 800, height: 600))   // 像是从菜单栏后面垂下来的
        let k = b.scale, a = b.swingAngle, half = 29 * k, seat = b.feet
        g.setLineCap(.round); g.setStrokeColor(Tint(0x8a5a33).cg()); g.setLineWidth(1.8)
        for s in [-1, 1] as [CGFloat] { g.move(to: CGPoint(x: pivot.x + s * 7, y: pivot.y - 2)); g.addLine(to: CGPoint(x: seat.x + cos(a) * half * s, y: seat.y - sin(a) * half * s)); g.strokePath() }
        g.saveGState(); g.translateBy(x: seat.x, y: seat.y); g.rotate(by: -a)
        let plank = CGPath(roundedRect: CGRect(x: -half - 4, y: -1, width: half * 2 + 8, height: 6), cornerWidth: 3, cornerHeight: 3, transform: nil)
        g.setFillColor(Tint(0xc98548).cg()); g.addPath(plank); g.fillPath(); g.setStrokeColor(Tint(0x6b431f).cg()); g.setLineWidth(1.4); g.addPath(plank); g.strokePath(); g.restoreGState()
        body(g, b)
    }

    private static func speedLines(_ g: CGContext, _ b: Brain) {
        let s: CGFloat = b.speed < 0 ? -1 : 1, long = min(80, abs(b.speed) * 0.035), k = b.scale, n = b.dock.normal(b.feet)
        g.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.8)); g.setLineCap(.round); g.setLineWidth(2)
        for (h, q) in [(12, 0.9), (24, 1.2), (36, 0.8)] as [(CGFloat, CGFloat)] { g.move(to: b.dock.point(b.along - s * 44 * k, n + h * k)); g.addLine(to: b.dock.point(b.along - s * (44 * k + long * q), n + h * k)); g.strokePath() }
    }

    /// 跑酷时身后的风：跟着身子的朝向走，地上、墙上都对
    private static func streaks(_ g: CGContext, _ b: Brain) {
        let k = b.scale; g.saveGState(); g.translateBy(x: b.feet.x, y: b.feet.y); g.rotate(by: b.tilt); g.scaleBy(x: k * b.facing, y: k); g.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.8)); g.setLineCap(.round); g.setLineWidth(4)
        for (h, q) in [(14, 60), (28, 84), (42, 52)] as [(CGFloat, CGFloat)] { g.move(to: CGPoint(x: -52, y: -h)); g.addLine(to: CGPoint(x: -52 - q, y: -h)); g.strokePath() }
        g.restoreGState()
    }

    private static func body(_ g: CGContext, _ b: Brain) {
        guard abs(b.turn) > 0.06 else { return }
        let k = b.scale, st = b.mode == .dash ? min(0.34, abs(b.speed) / 6500) : b.grounded ? (b.leg?.inside == true ? 0.42 : 0.2) : 0
        g.saveGState(); g.setAlpha(b.fade); g.translateBy(x: b.feet.x, y: b.feet.y); g.rotate(by: b.tilt); g.scaleBy(x: k * b.turn * (1 + b.squash * 0.55) * (1 + st), y: k * (1 - b.squash) * (1 - st * 0.42))
        if b.pitch != 0 || b.spin != 0 { g.translateBy(x: 0, y: -32); g.rotate(by: b.pitch + b.spin); g.translateBy(x: 0, y: 32) }
        var p = b.pose; if b.mode == .perch { p[.hdy] += b.nod }
        CatArt.draw(g, p, b.breed, look(b)); g.restoreGState()
    }
}
