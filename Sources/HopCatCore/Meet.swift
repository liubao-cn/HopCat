import CoreGraphics

/// 换猫时，旧猫和新猫碰面怎么互动：碰鼻子、打一架、从背后吓一跳
public enum Plot: CaseIterable, Sendable { case noses, slap, startle }

/// 画面里的另一只猫。只在换猫时出现，没有自己的主意
struct Guest {
    let breed: Breed
    var pose = Pose.sit, feet: CGPoint, facing: CGFloat, turn: CGFloat, squash: CGFloat = 0, squashV: CGFloat = 0, eyes = Eyes.normal, arm = false, shown: CGFloat = 1
    /// 背上了小包袱，要走了
    var bag = false
    mutating func move(_ to: Pose, _ slow: CGFloat, _ dt: CGFloat, _ time: CGFloat) {
        for k in Pose.Key.allCases { var v = to[k]; if let i = k.tailIndex { v += sin(time * 3 - CGFloat(i) * 0.75) * 0.09 * CGFloat(i + 1) / 3 }; pose[k] += (v - pose[k]) * ease(dt, slow) }
        turn += (facing - turn) * ease(dt, 0.035); squashV += (-760 * squash - 30 * squashV) * dt; squash = clamp(squash + squashV * dt, -0.22, 0.3)
    }
}
struct Duet { let plot: Plot; var t: CGFloat = 0, n = 0 }

extension Brain {
    /// 换一只猫。躲在程序坞时，两只猫会碰个面再交班；在别处就原地换
    public func swap(to b: Breed) {
        guard b.id != breed.id else { return }
        let old = breed; breed = b
        guard mode == .hide || mode == .meet, dock.visible, !dock.icons.isEmpty, !reducedMotion, !holdOn, !wand else { for _ in 0..<8 { puff() }; return }
        if mode == .meet { for _ in 0..<6 { puff(); puff(guest?.feet) }; goHome(); shy = 0 }
        leaving = old
    }
    private var acting: CGFloat { duet?.plot == .noses ? 2 : 2.2 }
    /// 从第几秒开始算「交完班」
    private var parting: CGFloat { (duet?.t ?? 0) - 0.95 - acting }

    /// 开场：旧猫先跳上小地毯
    func meet(_ old: Breed) {
        leaving = nil; let from = hiddenBody(peek), all = Plot.allCases.filter { $0 != lastPlot }, p = plot ?? all[min(all.count - 1, Int(random() * CGFloat(all.count)))]; letGo(); setMode(.meet)
        let m = place(.rug); mat = m; lastPlot = p; duet = Duet(plot: p); guest = Guest(breed: old, feet: from, facing: m.way, turn: m.way); feet = from; facing = m.way; turn = m.way; fade = 0; pose = .sit
    }
    private func arc(_ a: CGPoint, _ b: CGPoint, _ u: CGFloat, _ h: CGFloat) -> CGPoint { CGPoint(x: lerp(a.x, b.x, u), y: lerp(a.y, b.y, u) - h * 4 * u * (1 - u)) }
    private func part(_ t: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { clamp((t - a) / (b - a), 0, 1) }
    private func beat(_ when: CGFloat, _ k: Int, _ run: () -> Void) { guard let d = duet, d.n == k, d.t >= when else { return }; duet!.n += 1; run() }

    func meeting(_ dt: CGFloat) {
        guard var g = guest, let p = duet?.plot, let m = mat else { return goHome() }
        if let j = hovered { tidy(); fade = 1; tilt = 0; pitch = 0; along = clamp(dock.along(feet), innerStart, innerEnd); return hop(to: j) }   // 你在用程序坞：新猫先跟上
        duet!.t += dt; quiet = 0; let t = duet!.t, s = t - 0.95, x = parting, w = m.way, half = 0.56 * size, near = CGPoint(x: m.at.x - w * half, y: m.at.y), far = CGPoint(x: m.at.x + w * half, y: m.at.y), den = hiddenBody()
        let ga = p == .startle ? far : near, gb = p == .startle ? near : far; func hole(_ q: CGPoint) -> CGPoint { dock.side.sideways ? den : CGPoint(x: q.x, y: den.y) }
        var to = Pose.sit, slow: CGFloat = 0.07; g.eyes = .normal; g.arm = false; let toB: CGFloat = gb.x < ga.x ? -1 : 1, close = p == .slap ? 0.09 * size * part(s, 0.1, 0.35) * (1 - part(s, 1.8, 2)) : 0

        /* 旧猫 */
        if t < 0.28 { g.feet = arc(hole(ga), ga, part(t, 0, 0.28), 0.35 * size); to = .tuck; slow = 0.03 } else { g.feet = CGPoint(x: ga.x + toB * close, y: ga.y); g.facing = p == .startle && s < 0.74 ? w : toB }
        switch p {
        case .noses: if s > 0.35, s < 1.5 { to = .nuzzle; slow = 0.11; if s > 0.8 { g.eyes = .happy } } else if s >= 1.5 { g.eyes = .happy } else if s > -0.2 { g.eyes = .wide }
        case .slap: if s < 0.3 { to = Pose.sit.with([.ear: 0.8]); if s > -0.2 { g.eyes = .angry } } else if s < 1.75 { to = Int((s - 0.3) / 0.15) % 2 == 0 ? .swatDown : .swatUp; slow = 0.026; g.eyes = .angry } else { to = Pose.crouch.with([.ear: 0.95]); g.eyes = .closed }
        case .startle:
            if t > 0.3, s < 0.74 { to = .groom; g.arm = true; g.eyes = .closed; slow = 0.08 } else if s >= 0.74 { to = .arch; slow = 0.03; g.eyes = .wide; g.feet = arc(ga, ga, part(s, 0.74, 1.3), 1.05 * size) }
        }
        if x > 0 {   // 背上包袱，挥挥爪子，跳回程序坞后面
            to = x < 0.12 ? .sit : Int(x / 0.15) % 2 == 0 ? .swatUp : .swatDown; slow = 0.04; g.eyes = p == .slap ? .angry : .happy; g.bag = true; if x > 0.62 { to = .tuck; g.facing = dock.side.sideways ? -w : g.facing; g.feet = arc(ga, hole(ga), part(x, 0.62, 0.95), (p == .startle ? 0.95 : 0.4) * size); if x > 0.95 { g.shown = 0 } }
        }
        g.move(to, slow, dt, time)

        /* 新猫：从旧猫头顶上跳过来，或者悄悄落在它背后 */
        fade = t < 0.5 ? 0 : 1; feet = t < 0.86 ? arc(hole(gb), gb, part(t, 0.5, 0.86), (p == .startle ? 0.4 : 1.05) * size) : CGPoint(x: gb.x - toB * close, y: gb.y); facing = t < 0.86 && p != .startle ? w : -toB
        if p == .startle, s > 0.6 { feet.x = lerp(gb.x, gb.x + w * 0.5 * size, smooth(part(s, 0.6, 0.76)) * (1 - smooth(part(s, 1.5, 1.8)))); feet.y -= 0.28 * size * 4 * part(s, 0.6, 0.76) * (1 - part(s, 0.6, 0.76)) }
        if x > 1 { feet = arc(gb, m.at, part(x, 1, 1.24), 0.22 * size); if x > 1.24 { facing = w } }

        beat(0.28, 0) { g.squashV += 6 }; beat(0.86, 1) { squashV += 7 }
        switch p {
        case .noses: beat(0.95 + 0.85, 2) { effects.append(.heart(CGPoint(x: m.at.x, y: m.at.y - 92 * scale))); cue(.happy, true) }; beat(0.95 + 1.5, 3) {}
        case .slap: beat(0.95 + 0.3, 2) { cue(.hiss, true); effects.append(.alert(CGPoint(x: m.at.x, y: m.at.y - 104 * scale))) }; beat(0.95 + 1.75, 3) { for _ in 0..<4 { puff(m.at) } }; if s > 0.3, s < 1.75, random() < dt * 16 { effects.append(.dust(CGPoint(x: m.at.x + random(-8, 8), y: m.at.y - random(34, 66) * scale), CGVector(dx: random(-120, 120), dy: random(-90, 20)))) }
        case .startle: beat(0.95 + 0.74, 2) { effects.append(.alert(CGPoint(x: ga.x, y: ga.y - 112 * scale))); g.squashV -= 8; cue(.sad, true) }; beat(0.95 + 1.3, 3) { g.squashV += 8 }
        }
        guest = g
        beat(0.95 + acting + 1.24, 4) { squashV += 6; happy = 1.5; cue(.hi, true); say("我是\(breed.name)", 1.5); effects.append(.heart(CGPoint(x: head.x + facing * 16, y: head.y - 24 * scale))) }
        if x > 2.35 { mat?.leaving = true; guest = nil; duet = nil; goHide() }
    }

    func meetPose(_ to: inout Pose, _ look: inout Eyes, _ slow: inout CGFloat, _ lx: inout CGFloat?, _ ly: inout CGFloat?) {
        guard let d = duet else { return }; let s = d.t - 0.95, x = parting; lx = 0.35; ly = 0
        if s < -0.09 { to = .tuck; slow = 0.03; return }
        switch d.plot {
        case .noses: if s > 0.35, s < 1.5 { to = .nuzzle; slow = 0.11; if s > 0.8 { look = .happy } }
        case .slap: if s < 0.3 { to = Pose.sit.with([.ear: 0.6]); look = .angry } else if s < 1.75 { to = Int((s - 0.3) / 0.15) % 2 == 0 ? .swatUp : .swatDown; slow = 0.026; look = .angry }
        case .startle: if s < 0.6 { to = .crouch; to[.hipy] -= 5; to[.hipx] += sin(s * 28) * 2.4; slow = 0.035 } else if s < 0.8 { to = .pounce; slow = 0.03 } else { look = .happy }
        }
        if x > 0 { to = .sit; look = x > 1.24 ? .happy : .normal; slow = 0.06; if x > 1, x < 1.24 { to = .tuck; slow = 0.03 } }
    }
}

extension Pose {
    /// 坐着把脸凑过去
    static let nuzzle = Pose([-13, -17, 17], [-3, -28, 15.5], [9, -35, 14.5], [24, -57, 0.08], [15, -3.5], [22, -3.5], [1, -3.5], [-4, -3.5], [1.05, 1.2, 1.38, 1.5, 1.55], [.haunch: 14, .lookX: 0.6, .lookY: 0.1])
    /// 炸毛：弓着背，尾巴竖直
    static let arch = Pose([-17, -37, 14.5], [0, -50, 15], [16, -39, 14], [30, -50, 0.12], [19, -3.5], [25, -3.5], [-19, -3.5], [-13, -3.5], [1.4, 1.5, 1.52, 1.5, 1.48], [.haunch: 0, .lookX: 0.5, .ear: 0.75])
}
