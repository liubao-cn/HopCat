import CoreGraphics

/// 逗猫棒的羽毛，用一截线吊在鼠标下面，会晃
struct Feather { var p: CGPoint, v = CGVector.zero }

extension Brain {
    /// 羽毛跟着鼠标晃；棒子收起来就没了
    func dangle(_ dt: CGFloat) {
        guard wand, let p = pointer, !reducedMotion else { feather = nil; return }
        var f = feather ?? Feather(p: CGPoint(x: p.x, y: p.y + 14)); let a = CGVector(dx: (p.x - f.p.x) * 120 - f.v.dx * 7, dy: (p.y + 50 - f.p.y) * 120 - f.v.dy * 7)
        f.v.dx += a.dx * dt; f.v.dy += a.dy * dt; f.p.x += f.v.dx * dt; f.p.y += f.v.dy * dt; let s = yard.screen.insetBy(dx: 8, dy: 8); if s.width > 0 { f.p.x = clamp(f.p.x, s.minX, s.maxX); f.p.y = clamp(f.p.y, s.minY, s.maxY) }
        feather = f
    }
    public var playing: Bool { mode == .loose && loose?.play == true }
    /// 跳不动了，趴着只伸爪子够
    var tired: Bool { looseStep == .stalk && worn }
    /// 两只爪子一扑能够多远
    private var reachX: CGFloat { 350 * sqrt(size / 46) }

    /// 看见羽毛了：不管在干什么，先扑上去
    func startPlay() {
        let hidden = mode == .hide, was = mode == .hide ? 1 : turn; if hidden { feet = hiddenBody(max(peek, 0.6)) } else if mode == .swing { feet = CGPoint(x: feet.x, y: feet.y - 2) }
        letGo(); loose = Loose(step: .air); loose!.play = true; loose!.emerging = hidden; setMode(.loose); turn = was < 0 ? -1 : 1; pounce()
    }

    /// 盯着羽毛，扭两下屁股
    func prowl(_ dt: CGFloat) {
        guard let f = feather else { return retire() }
        loose!.t += dt; let dx = f.p.x - feet.x, up = feet.y - 55 * scale - f.p.y, t = loose!.t; if abs(dx) > 12 { facing = dx < 0 ? -1 : 1 }
        if let l = loose!.ledge, !yard.ledges.contains(where: { $0.id == l.id }) { loose!.skip = l.id; loose!.v = .zero; return phase(.air) }   // 脚下的窗口没了
        if energy < 0.1 { worn = true }
        if worn { energy += dt * 0.035; if energy > 0.32 { worn = false }; if abs(dx) < 80 * scale, abs(f.p.y - feet.y + 30 * scale) < 80 * scale, t > act { act = t + random(0.35, 0.7); swat = 0.22; feather!.v.dx += facing * 500; happy = 0.4 }; return }
        guard t > loose!.wait else { return }
        let lo = loose!.ledge.map { $0.from + 14 } ?? ground.from, hi = loose!.ledge.map { $0.to - 14 } ?? ground.to, room = dx < 0 ? feet.x - lo : hi - feet.x
        if abs(dx) > reachX, room > 60 { phase(.chase) } else if up < 660 { pounce() } else if t > loose!.wait + 1.2 { loose!.wait = 0.4; pounce() }   // 太高了，够不着也蹦一下试试
    }
    /// 太远了，先跑过去
    func rush(_ dt: CGFloat) {
        guard let f = feather else { return retire() }
        loose!.t += dt; let dx = f.p.x - feet.x, way: CGFloat = dx < 0 ? -1 : 1, lo = loose!.ledge.map { $0.from + 14 } ?? ground.from, hi = loose!.ledge.map { $0.to - 14 } ?? ground.to; speed += (way * 820 * sqrt(size / 46) - speed) * ease(dt, 0.09)
        feet.x = clamp(feet.x + speed * dt, min(lo, hi), max(lo, hi)); facing = way; gait += dt * clamp(abs(speed) / (size * 1.7), 2.4, 10.5); if random() < dt * 26 { puff() }
        if abs(dx) < reachX * 0.55 || feet.x <= lo || feet.x >= hi || loose!.t > 1.8 { speed = 0; loose!.wait = 0.1; phase(.stalk) }
    }
    func pounce() {
        guard let f = feather else { return }
        let k = scale, near = f.p.x < feet.x ? -1.0 : 1.0; facing = near
        /* 羽毛在动：算好它过一会儿到哪，往那儿扑 */
        let soon = clamp(0.3 + hypot(f.p.x - feet.x, f.p.y - feet.y) / 1500, 0.3, 0.64), dx = clamp(f.p.x + clamp(f.v.dx * soon * 0.8, -240, 240) - feet.x - facing * 14 * k, -580, 580), dy = clamp(f.p.y + clamp(f.v.dy * soon * 0.8, -160, 160) - feet.y + 62 * k, -700, 900), T = clamp(0.3 + hypot(dx, dy) / 1500, 0.3, 0.64)
        loose!.v = CGVector(dx: dx / T, dy: dy / T - 1300 * T); loose!.skip = dy > -24 * k ? loose!.ledge?.id : nil; loose!.to = nil; loose!.T = T; loose!.cool = 0.05; energy = max(0, energy - 0.022); squashV -= 7; for _ in 0..<3 { puff() }; phase(.air)
    }
    func catchIt() {
        guard let f = feather else { return }
        catches += 1; loose!.grip = CGPoint(x: feet.x + facing * 10 * scale, y: feet.y - 96 * scale); loose!.rope = Rope([66, 25, 26], stretch: 0.95); loose!.wait = random(0.6, 1.1); happy = 1; mood = clamp(mood + 0.03, -1, 1); if catches % 2 == 1 { cue(.happy, true) }
        for _ in 0..<4 { effects.append(.fluff(f.p, CGVector(dx: random(-70, 70), dy: random(-40, 60)))) }; if catches % 3 == 0 { effects.append(.heart(CGPoint(x: f.p.x, y: f.p.y - 16))) }; phase(.grab)
    }
    /// 抓住了：吊在羽毛上晃，抓不牢又掉下去
    func hangOn(_ dt: CGFloat) {
        let was = loose!.grip; loose!.t += dt
        guard let f = feather, loose!.t < loose!.wait, pointerSpeed < 2200 else { loose!.v = CGVector(dx: clamp(loose!.v.dx * 0.6, -700, 700), dy: clamp(loose!.v.dy * 0.4, -500, 300)); loose!.cool = 0.5; loose!.T = 0; loose!.skip = nil; loose!.ledge = nil; return phase(.air) }
        let e = ease(dt, loose!.t < 0.12 ? 0.04 : 0.01), g = CGPoint(x: lerp(was.x, f.p.x, e), y: lerp(was.y, f.p.y, e)), q = ease(dt, 0.05), d = CGVector(dx: g.x - was.x, dy: g.y - was.y)
        loose!.grip = g; loose!.v = CGVector(dx: lerp(loose!.v.dx, d.dx / dt, q), dy: lerp(loose!.v.dy, d.dy / dt, q)); loose!.rope.step(dt, shift: CGVector(dx: d.dx / scale, dy: d.dy / scale), stretch: 1); feather!.v.dy += 1600 * dt; pitch = 0; tilt = 0; feet = CGPoint(x: g.x, y: g.y + Pose.long * scale)
    }
    /// 棒子收起来了：离程序坞近就跳回去，远就一溜烟没影。住在窗口上的，随后会自己回窗口
    func retire() {
        guard dock.visible, yard.screen == dock.screen, nest == nil, dock.normal(feet) - dock.edge < 380, dock.along(feet) > dock.start - 60, dock.along(feet) < dock.end + 160 else { return phase(.gone) }
        dive()
    }
}
