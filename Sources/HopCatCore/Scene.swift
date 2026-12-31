import CoreGraphics

/// 按小猫此刻的状态画出画面（不含气泡文字和小特效）。坐标是 y 向下的全局坐标。
public enum Scene {
    /// 画布该以哪里为中心
    public static func center(_ b: Brain) -> CGPoint {
        if b.mode == .hide || b.inCorner { return b.peekPlace(b.peek) }
        if b.isHeld || b.looseStep == .grab, let l = b.loose { return CGPoint(x: b.feet.x + l.rope.p[3].x * 0.5 * b.scale, y: b.feet.y - (Pose.long - 66) * b.scale) }
        let up = 40 * b.scale; if let m = b.mat, [.life, .hop, .meet].contains(b.mode) { return CGPoint(x: (m.at.x + b.feet.x) / 2, y: (m.at.y + b.feet.y) / 2 - up) }
        return CGPoint(x: b.feet.x + up * sin(b.tilt), y: b.feet.y - up * cos(b.tilt))
    }

    public static func draw(_ g: CGContext, _ b: Brain) {
        g.saveGState(); defer { g.restoreGState() }
        if let m = b.mat { Props.under(g, m, b.scale) }; defer { if let m = b.mat { Props.over(g, m, b.scale) } }
        g.saveGState(); defer { g.restoreGState() }
        switch b.mode {
        case .hide: peeking(g, b)
        case .roam where b.inCorner: peeking(g, b)
        case .loose where b.walled: peeking(g, b)
        case .visit where b.peeping: peeking(g, b)
        case .swing: swinging(g, b)
        default:
            if b.clipped || b.mode == .meet || b.loose?.emerging == true { clipBehindDock(g, b) }
            if let r = b.ledgeClip ?? b.visitClip { g.clip(to: r) }
            if b.mode == .dash, abs(b.speed) > 900 { speedLines(g, b) }; if b.mode == .visit, abs(b.speed) > 900 { whoosh(g, b) }
            if b.grounded { if b.leg?.inside == true { let s = b.dock.screen; g.clip(to: CGRect(x: s.minX, y: b.dock.menuBar, width: s.width, height: s.height)) }; streaks(g, b) }
            body(g, b)
            if b.mode == .dizzy { let h = b.head, k = b.scale; for i in 0..<3 { let a = b.time * 5 + CGFloat(i) * tau / 3; CatArt.star(g, CGPoint(x: h.x + cos(a) * 25 * k, y: h.y - 33 * k + sin(a) * 7 * k), 8.5 * k, b.time * 2) } }
        }
    }

    private static func look(_ b: Brain) -> Look {
        var l = Look(); l.eyes = b.eyes; l.gaze = b.gaze; l.time = b.time; l.turnedAway = b.turnedAway; l.armInFront = b.armInFront; l.headphones = b.headphones; l.wear = b.outfit; l.pupil = b.playing ? 1.5 : b.temperID == .hyper || b.temperID == .cling ? 0.5 : 0
        return l
    }

    /// 只留程序坞外面的部分，看起来就像躲在它后面
    private static func clipBehindDock(_ g: CGContext, _ b: Brain) {
        let s = b.hideout.screen, e = b.hideout.edge
        switch b.hideout.side {
        case .bottom: g.clip(to: CGRect(x: s.minX, y: s.minY, width: s.width, height: s.height - e))
        case .left: g.clip(to: CGRect(x: s.minX + e, y: s.minY, width: s.width - e, height: s.height))
        case .right: g.clip(to: CGRect(x: s.minX, y: s.minY, width: s.width - e, height: s.height))
        }
    }

    private static func peeking(_ g: CGContext, _ b: Brain) {
        guard b.peek > 0.02 else { return }
        let p = b.peekPlace(b.peek), k = b.scale, h = b.hideout, side = h.side
        if b.mode == .hide, b.desk > 0 { g.saveGState(); clipBehindDock(g, b); typing(g, b, at: b.deskPlace, head: b.head, tilt: b.peekTilt * (1 - b.desk), turn: 1); g.restoreGState(); return }
        g.saveGState(); clipBehindDock(g, b); g.translateBy(x: p.x, y: p.y + b.nod * k); g.rotate(by: b.peekTilt); g.scaleBy(x: k * b.peekTurn, y: k); CatArt.draw(g, b.pose, b.breed, look(b), headOnly: true)
        if b.holdsBowl { g.translateBy(x: b.pose[.lookX] * 9, y: 29); g.rotate(by: 0.05); Props.bowl(g, 0) }   // 饿了：叼着空碗
        if let gift = b.holding { g.translateBy(x: b.pose[.lookX] * 9, y: 27); g.scaleBy(x: 0.92, y: 0.92); GiftArt.draw(g, gift) }
        g.restoreGState()
        guard b.peek > 0.62 else { return }
        for d in side == .bottom ? (b.lens > 0 ? [-21] : [-21, 21]) : [27, 42] as [CGFloat] { CatArt.paw(g, b.breed, side.point(in: h.screen, h.along + d * k, h.edge - 1.5 * k), side.wallAngle, k) }   // 两只爪子扒着边
        if b.lens > 0 {   // 另一只爪子举着放大镜，凑到眼睛前面
            let u = smooth(b.lens), hand = CGPoint(x: h.along + lerp(21, 40, u) * k, y: p.y + lerp(36, 27, u) * k), eye = CGPoint(x: lerp(hand.x + 6 * k, p.x + 9 * k, u), y: lerp(hand.y - 22 * k, p.y + 4 * k, u))
            Props.lens(g, eye, hand, k, b.breed, look: CGPoint(x: -b.pose[.lookX], y: b.pose[.lookY]), blink: b.pose[.eyeOpen]); CatArt.paw(g, b.breed, hand, 0, k)
        }
    }

    // MARK: 陪你打字
    /// `at` 是键盘底边正中；`turn` 小于 1 时像是正转过身来
    private static func typing(_ g: CGContext, _ b: Brain, at: CGPoint, head h: CGPoint, tilt: CGFloat, turn: CGFloat) {
        let k = b.scale, low = b.deskLow, home = TypeArt.head(low: low); var p = b.pose; if low { p[.ear] = max(p[.ear], 0.55) }
        g.saveGState(); g.translateBy(x: at.x, y: 0); g.scaleBy(x: max(turn, 0.02), y: 1); g.translateBy(x: -at.x, y: 0)
        g.saveGState(); g.translateBy(x: h.x, y: h.y + (b.nod + b.hit * 2) * k); g.rotate(by: tilt); g.scaleBy(x: k, y: k); CatArt.draw(g, p, b.breed, look(b), headOnly: true, under: TypeArt.body(g, b.breed, b.paws, from: home, time: b.time, tail: b.hit > 0)); g.restoreGState()
        g.translateBy(x: at.x, y: at.y); g.scaleBy(x: k, y: k)
        g.saveGState(); g.translateBy(x: 0, y: -14); Props.keyboard(g, 102, [(TypeArt.paw(-1, 0).x, b.tapSide ? b.hit : 0), (TypeArt.paw(1, 0).x, b.tapSide ? 0 : b.hit)]); g.restoreGState()
        for (s, up) in [(-1, b.paws.0), (1, b.paws.1)] as [(CGFloat, CGFloat)] { CatArt.paw(g, b.breed, TypeArt.paw(s, up), 0, TypeArt.pawScale) }
        g.restoreGState()
    }

    private static func napping(_ g: CGContext, _ b: Brain, turn: CGFloat) {
        let k = b.scale; g.saveGState(); g.translateBy(x: b.feet.x, y: b.feet.y); g.scaleBy(x: k * max(turn, 0.02), y: k)
        g.saveGState(); g.translateBy(x: NapArt.head.x, y: NapArt.head.y); CatArt.draw(g, b.pose, b.breed, look(b), headOnly: true, under: NapArt.body(g, b.breed, time: b.time, breathe: b.blanket < 1)); g.restoreGState()
        for s in [-1, 1] as [CGFloat] { CatArt.paw(g, b.breed, CGPoint(x: s * 13, y: -5), 0, 0.92) }; g.restoreGState()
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

    // MARK: 旁边那张小画布：换猫时的另一只猫、逗猫棒
    public static func sideCenter(_ b: Brain) -> CGPoint? {
        if let g = b.guest, g.shown > 0 { return CGPoint(x: g.feet.x, y: g.feet.y - 48 * b.scale) }
        if let f = b.feather, let p = b.pointer { return CGPoint(x: (f.p.x + p.x) / 2, y: (f.p.y + p.y) / 2) }
        return nil
    }
    public static func drawSide(_ g: CGContext, _ b: Brain) {
        g.saveGState(); defer { g.restoreGState() }
        if let c = b.guest, c.shown > 0 {
            let k = b.scale; clipBehindDock(g, b); g.translateBy(x: c.feet.x, y: c.feet.y); g.scaleBy(x: k * c.turn * (1 + c.squash * 0.55), y: k * (1 - c.squash)); guard abs(c.turn) > 0.06 else { return }
            var l = Look(); l.eyes = c.eyes; l.time = b.time; l.armInFront = c.arm; l.wear = b.outfit; if c.bag { Props.bundle(g, c.pose) }; CatArt.draw(g, c.pose, c.breed, l)
        } else if let f = b.feather, let p = b.pointer { Props.wand(g, p, f.p) }
    }

    private static func speedLines(_ g: CGContext, _ b: Brain) {
        let s: CGFloat = b.speed < 0 ? -1 : 1, long = min(80, abs(b.speed) * 0.035), k = b.scale, n = b.dock.normal(b.feet)
        g.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.8)); g.setLineCap(.round); g.setLineWidth(2)
        for (h, q) in [(12, 0.9), (24, 1.2), (36, 0.8)] as [(CGFloat, CGFloat)] { g.move(to: b.dock.point(b.along - s * 44 * k, n + h * k)); g.addLine(to: b.dock.point(b.along - s * (44 * k + long * q), n + h * k)); g.strokePath() }
    }

    /// 沿着切换栏冲刺时身后的风
    private static func whoosh(_ g: CGContext, _ b: Brain) {
        let s: CGFloat = b.speed < 0 ? -1 : 1, long = min(80, abs(b.speed) * 0.035), k = b.scale; g.setStrokeColor(CGColor(gray: 1, alpha: 0.8)); g.setLineCap(.round); g.setLineWidth(2)
        for (h, q) in [(14, 0.9), (28, 1.2), (42, 0.8)] as [(CGFloat, CGFloat)] { let x = b.feet.x - s * 46 * k; g.move(to: CGPoint(x: x, y: b.feet.y - h * k)); g.addLine(to: CGPoint(x: x - s * long * q, y: b.feet.y - h * k)); g.strokePath() }
    }

    /// 跑酷时身后的风：跟着身子的朝向走，地上、墙上都对
    private static func streaks(_ g: CGContext, _ b: Brain) {
        let k = b.scale; g.saveGState(); g.translateBy(x: b.feet.x, y: b.feet.y); g.rotate(by: b.tilt); g.scaleBy(x: k * b.facing, y: k); g.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.8)); g.setLineCap(.round); g.setLineWidth(4)
        for (h, q) in [(14, 60), (28, 84), (42, 52)] as [(CGFloat, CGFloat)] { g.move(to: CGPoint(x: -52, y: -h)); g.addLine(to: CGPoint(x: -52 - q, y: -h)); g.strokePath() }
        g.restoreGState()
    }

    private static func body(_ g: CGContext, _ b: Brain) {
        if b.parked, b.desk > 0.5 { return typing(g, b, at: b.deskPlace, head: b.head, tilt: 0, turn: b.desk * 2 - 1) }   // 转过身来，趴到键盘后面
        if b.blanket > 0.5 { return napping(g, b, turn: b.blanket * 2 - 1) }   // 转过身来趴下，披上毯子
        guard abs(b.turn) > 0.06 else { return }
        let k = b.scale * b.shrink, st = b.mode == .dash || b.mode == .visit ? min(0.34, abs(b.speed) / 6500) : b.grounded ? (b.leg?.inside == true ? 0.42 : 0.2) : 0
        g.saveGState(); g.setAlpha(b.fade); g.translateBy(x: b.feet.x, y: b.feet.y); g.rotate(by: b.tilt); g.scaleBy(x: k * b.turn * max(1 - max(b.parked ? b.desk : 0, b.blanket) * 2, 0.02) * (1 + b.squash * 0.55) * (1 + st), y: k * (1 - b.squash) * (1 - st * 0.42))
        if b.pitch != 0 || b.spin != 0 { g.translateBy(x: 0, y: -32); g.rotate(by: b.pitch + b.spin); g.translateBy(x: 0, y: 32) }
        var p = b.pose; if b.mode == .perch || b.parked { p[.hdy] += b.nod }
        CatArt.draw(g, p, b.breed, look(b)); g.restoreGState()
    }
}
