import CoreGraphics

/// 吃喝拉撒和撒欢
public enum Act: String, CaseIterable, Sendable {
    case eat, roll, tantrum, pee, poop, race, hello, blanket
    public var name: String { switch self { case .eat: "吃饭"; case .roll: "打滚"; case .tantrum: "撒泼"; case .pee: "嘘嘘"; case .poop: "拉臭臭"; case .race: "跑酷"; case .hello: "迎接你"; case .blanket: "盖毯子陪你" } }
}
/// 做完了什么，记进今天的足迹
public enum Deed: Equatable, Sendable { case ate(fed: Bool), rolled, tantrum, peed, pooped, raced }
public enum Cue: String, CaseIterable, Sendable { case hi, hungry, happy, sad, hiss, eat, dig }
/// 该出什么声。`touched` 表示是你碰了它、喂了它或点名要看的
public struct Sound: Sendable { public let cue: Cue, touched: Bool; public init(cue: Cue, touched: Bool) { self.cue = cue; self.touched = touched } }
/// 鼠标正停在哪儿：空碗、它身上、秋千上
public enum Spot: Sendable { case bowl, gift, cat, swing }

/// 它脚下垫的东西，和上面的摆设
struct Mat {
    enum Kind { case plate, tray, cushion, rug }
    let kind: Kind; var at: CGPoint; let width: CGFloat, way: CGFloat   // way：它朝哪边
    var shown: CGFloat = 0, leaving = false
    /// 碗里还剩多少粮；没摆碗就是空
    var bowl: CGFloat?
    /// 拉出来多少、尿湿多少、埋了多少，都是 0 到 1
    var heap: CGFloat = 0, wet: CGFloat = 0, sand: CGFloat = 0
}

/// 跑酷路线里的一段
struct Leg {
    enum Kind { case run, leap, slip, gone }
    let kind: Kind, from: CGPoint, to: CGPoint, wall: Side, T: CGFloat
    /// 踩的是哪个窗口；程序坞和屏幕边没有
    var ledge: Int?, inside = false
}

struct Life {
    let act: Act, asked: Bool
    var t: CGFloat = 0, n = 0
    /// 打滚：多久没摸它了，正在起身多久了，是不是在菜单里点的
    var love: CGFloat = 0, rising: CGFloat = 0, staged = false
    var legs: [Leg] = [], leg = 0, u: CGFloat = 0
    var vanish = false
    /// 盖着毯子陪多久
    var stay: CGFloat = 180
}

// MARK: - 什么时候做什么
extension Brain {
    /// 点名要看它做某件事。不怕你动，做完才停
    public func perform(_ a: Act) { if a == .blanket { tuckLeft = 0; if life?.act == .blanket { return } }; wanted = a }
    public func feed() { guard mode == .hide else { return }; wanted = .eat }
    public func takeDeeds() -> [Deed] { defer { deeds.removeAll() }; return deeds }
    public func takeCues() -> [Sound] { defer { cues.removeAll() }; return cues }
    /// Siri 开着时一声不出，免得叫声被它听进去
    func cue(_ c: Cue, _ touched: Bool) { guard !atSiri else { return }; cues.append(Sound(cue: c, touched: touched)) }

    public var holdsBowl: Bool { mode == .hide && hungry && trip == nil && present == nil }
    public var racing: Bool { mode == .life && life?.act == .race }
    public var purring: Bool { temperID != .sulk && ((mode == .hide || parked || walled) && pet > 0.3 || mode == .life && life?.act == .roll && life?.rising == 0 && (pet > 0.3 || shown)) }
    /// 打滚是在菜单里点的，不是摸出来的：手没放上去也滚一会儿
    private var shown: Bool { life?.staged == true }
    /// 正踩着东西跑，不是在空中
    var grounded: Bool { guard racing, let l = life, l.leg < l.legs.count, l.legs[l.leg].kind == .run else { return false }; return fade > 0.5 && !l.vanish }
    var leg: Leg? { guard racing, let l = life, l.leg < l.legs.count else { return nil }; return l.legs[l.leg] }

    /// 没人的时候要办的事：饿久了先闹一场再自己吃，然后才是上厕所
    var urge: Act? {
        guard dock.handy else { return nil }
        if hungry { return hungryFor < 300 ? nil : fussed || reducedMotion ? .eat : .tantrum }
        return reducedMotion ? nil : need
    }
    private var trash: Int? { dock.icons.lastIndex { $0.id.hasPrefix("AXTrashDockItem") } ?? (dock.icons.isEmpty ? nil : dock.icons.count - 1) }

    func begin(_ a: Act, asked: Bool = false) {
        bliss = 0; linger = 0; shy = 0; trip = nil
        switch a {
        case .pee, .poop:
            guard let j = trash else { return }
            if reducedMotion { along = icon(j).along; settle(a, asked: asked) } else { errand = (a, asked); comeOut(toward: icon(j).id) }
        case .race:
            guard !reducedMotion else { return }
            startRace(asked)
        default: settle(a, asked: asked)
        }
    }

    /// 摆好垫子，跳上去开始
    func settle(_ a: Act, asked: Bool) {
        dropBubble(); if mode == .hide { feet = hiddenBody(peek); tilt = 0 }
        let flat = [.roll, .hello, .blanket].contains(a); var m = place(flat ? .cushion : a == .pee || a == .poop ? .tray : .plate); if a == .eat || a == .tantrum { m.bowl = 0 }
        mat = m; life = Life(act: a, asked: asked); if a == .blanket, tuckLeft > 0 { life!.stay = tuckLeft; life!.n = 1; tuckLeft = 0 }; if a == .tantrum { fussed = true }; if a == .roll, asked, pet < 0.3 { life!.staged = true }
        let dx = m.way * (flat ? 0 : a == .pee || a == .poop ? 0.12 : -0.22) * size
        jump(0.26, height: 0.8, clip: mode == .hide, to: { [unowned self] in let q = mat?.at ?? m.at; return CGPoint(x: q.x + dx, y: q.y) }, end: { [unowned self] in setMode(.life); facing = m.way; tilt = 0; pitch = 0; squashV += 5 })
    }
    func place(_ kind: Mat.Kind) -> Mat {
        let s = dock.screen, w = (kind == .cushion ? 1.5 : kind == .rug ? 2.4 : 1.62) * size, thick = 17 * scale, way: CGFloat = dock.side.sideways ? dock.side.out : facing; var a = along, out = dock.edge + 8 + w / 2
        if kind == .cushion, let p = pointer, pet > 0.3 { a = dock.along(p); if dock.side.sideways { a -= 0.16 * size; out = max(out, dock.normal(p)) } }   // 肚皮正好翻在你手底下
        let at = dock.side == .bottom ? CGPoint(x: clamp(a, s.minX + w / 2 + 6, s.maxX - w / 2 - 6), y: s.maxY - dock.edge - thick - 6) : CGPoint(x: dock.point(0, out).x, y: clamp(a + 0.36 * size, dock.menuBar + 1.08 * size, s.maxY - thick - 4))
        return Mat(kind: kind, at: at, width: w, way: way)
    }

    /// 手里的事全放下，东西收走
    func tidy() { life = nil; errand = nil; loose = nil; duet = nil; guest = nil; mat?.leaving = true; spin = 0; visit = nil; lens = 0; shrink = 1; skidding = false; blanket = 0 }
    private func leave() { tidy(); goHide() }
    /// 到点做一次
    private func at(_ when: CGFloat, _ k: Int, _ run: () -> Void) { guard let l = life, l.n == k, l.t >= when else { return }; life!.n += 1; run() }

    func live(_ dt: CGFloat) {
        guard let l = life else { return goHome() }
        if let j = hovered {   // 你在用程序坞：放下手里的事，先跟你
            if l.act == .eat, l.t > 0.9 { hungry = false; deeds.append(.ate(fed: l.asked)) }; if l.act == .blanket, l.stay - l.t > 20 { tuckLeft = l.stay - l.t }
            let far = l.act == .race && abs(dock.normal(feet) - dock.edge) > 160; tidy(); fade = 1; pitch = 0; along = clamp(dock.along(feet), innerStart, innerEnd)
            if far { goHome(); shy = 0 } else { tilt = 0; hop(to: j) }; return
        }
        if !l.asked, !mayRoam, !l.vanish { if l.act == .race, abs(dock.normal(feet) - dock.edge) > 60 { life!.vanish = true } else { return bolt() } }
        life!.t += dt; along = clamp(dock.along(feet), innerStart, innerEnd); if let m = mat, l.act == .tantrum || l.act == .roll { settleBack(m, dt) }
        switch l.act {
        case .eat: eat(dt)
        case .tantrum: kickUp(dt)
        case .roll: roll(dt)
        case .pee, .poop: relieve(dt)
        case .race: race(dt)
        case .hello: greet()
        case .blanket: keepCompany(dt)
        }
    }

    /// 躺下时整个身子要落在垫子上；晃起来往上抬一点，别陷进垫子里
    private func settleBack(_ m: Mat, _ dt: CGFloat) {
        let flat = clamp(-spin / .pi, 0, 1), x = m.at.x + m.way * lerp(life!.act == .roll ? 0 : -0.22, 0.09, flat) * size
        feet.x += (x - feet.x) * ease(dt, 0.06); feet.y = m.at.y - (flat > 0.8 ? abs(spin + .pi) * 34 * scale : 0)
    }

    // MARK: 迎接你、盖着毯子陪你
    private func greet() {
        at(1.5, 0) { say(greeting, 1.9); cue(.hi, false); happy = 1.6; let h = head; effects.append(.heart(CGPoint(x: h.x + 20 * scale, y: h.y - 30 * scale))) }; at(3.5, 1) { leave() }
    }
    /// 已经裹好毯子，不怎么动了
    var tucked: Bool { mode == .life && life?.act == .blanket && blanket == 1 }
    private func keepCompany(_ dt: CGFloat) {
        let t = life!.t, end = life!.stay + 0.5; quiet += dt; act += dt; at(0.7, 0) { say("我陪你", 2) }; blanket = min(clamp((t - 1.7) / 0.5, 0, 1), clamp((end - t) / 0.4, 0, 1)); if tucked { snore() }
        if t >= end { leave() } else if !queue.isEmpty, !holdOn { pause() }   // 来消息了：先去报信
    }
    /// 有事先走开，办完再回来接着陪
    private func pause() { let left = life!.stay - life!.t; leave(); tuckLeft = left > 20 ? left : 0 }
    /// 你要点它身子底下的东西：迎接和陪着的时候马上让开
    public func makeWay(for p: CGPoint) { if mode == .life, let a = life?.act, a == .hello || a == .blanket, abs(p.x - feet.x) < 0.8 * size + 6, p.y > feet.y - 1.1 * size, p.y < feet.y + 0.25 * size { leave() } }

    // MARK: 吃饭
    private var bowlAt: CGPoint { guard let m = mat else { return feet }; return CGPoint(x: m.at.x + m.way * 0.4 * size, y: m.at.y) }
    private func eat(_ dt: CGFloat) {
        let l = life!, t = l.t, b = bowlAt
        if t < 0.9 { mat?.bowl = clamp((t - 0.3) / 0.5, 0, 1); if t > 0.2, t < 0.75, random() < dt * 46 { effects.append(.grain(CGPoint(x: b.x + random(-9, 9) * scale, y: b.y - random(62, 84) * scale), CGVector(dx: 0, dy: 150 * scale), .kibble)) } }
        else if t < 5.4 { mat?.bowl = 1 - (t - 0.9) / 4.5; if random() < dt * 3.4 { effects.append(.grain(CGPoint(x: b.x + random(-14, 14) * scale, y: b.y - 16 * scale), CGVector(dx: random(-40, 40), dy: random(-26, 6)), .kibble)) } }
        at(0.9, 0) { cue(.eat, l.asked) }; at(3.1, 1) { cue(.eat, l.asked) }
        at(5.5, 2) { happy = 2; cue(.happy, l.asked); feel(0.3, 0.2); let h = head; effects.append(.heart(CGPoint(x: h.x, y: h.y - 22 * scale))) }
        at(7, 3) { hungry = false; deeds.append(.ate(fed: l.asked)); leave() }
    }

    // MARK: 撒泼
    private func kickUp(_ dt: CGFloat) {
        let l = life!, t = l.t; spin = -.pi * smooth(clamp((t - 0.5) / 0.35, 0, 1)) * (1 - smooth(clamp((t - 4.8) / 0.35, 0, 1))) + (t > 0.85 && t < 4.8 ? sin(t * 13) * 0.13 : 0)
        if t > 0.9, t < 4.7, random() < dt * 7 { let s: CGFloat = random() < 0.5 ? -1 : 1; effects.append(.tear(CGPoint(x: feet.x - facing * 34 * scale, y: feet.y - 26 * scale), CGVector(dx: s * random(26, 60) * scale, dy: -random(30, 70) * scale))) }
        at(0.7, 0) { cue(.hungry, l.asked) }; at(3, 1) { cue(.hungry, l.asked) }
        at(6.1, 2) { deeds.append(.tantrum); feel(-0.12, -0.1); if hungry { life = Life(act: .eat, asked: l.asked) } else { leave() } }   // 没人理，自己翻粮吃
    }

    // MARK: 打滚
    private func roll(_ dt: CGFloat) {
        let l = life!, t = l.t, wiggle = reducedMotion ? 0 : sin(t * 2.3) * 0.2 * clamp((t - 0.35) / 0.5, 0, 1), down = -.pi + wiggle
        life!.love = pet > 0.3 ? 0 : l.love + dt; happy = max(happy, 0.3); quiet = 0
        if l.rising > 0 { life!.rising += dt; let u = smooth(clamp(l.rising / 0.32, 0, 1)); spin = down * (1 - u); if u >= 1 { deeds.append(.rolled); leave() }; return }
        spin = down * smooth(clamp(t / 0.35, 0, 1)); if t > 30 || l.love > 1.6, t > (l.staged ? 5 : 0.4) { life!.rising = 0.001 }
    }

    // MARK: 上厕所
    private func relieve(_ dt: CGFloat) {
        guard let m = mat else { return leave() }
        let l = life!, t = l.t, big = l.act == .poop, D: CGFloat = big ? 3.2 : 2, a = 0.9 + D, b = a + 0.55, c = b + 2.3, rear = CGPoint(x: m.at.x - m.way * 0.3 * size, y: m.at.y)
        if t < 0.9 { facing = t > 0.3 && t < 0.62 ? -m.way : m.way }   // 先转一圈找好位置
        else if t < a { facing = m.way; let u = (t - 0.9) / D; if big { mat!.heap = u < 0.3 ? 0 : u < 0.52 ? 0.34 : u < 0.76 ? 0.67 : 1 } else { mat!.wet = clamp(u * 1.2, 0, 1) } }
        else if t < c {   // 回头看一眼，刨沙埋好
            facing = -m.way; feet.x += (m.at.x + m.way * 0.3 * size - feet.x) * ease(dt, 0.08)
            if t > b { mat!.sand = clamp((t - b) / 2, 0, 1); if random() < dt * 34 { effects.append(.grain(CGPoint(x: rear.x + m.way * random(4, 24) * scale, y: rear.y - 3 * scale), CGVector(dx: -m.way * random(20, 80) * scale, dy: -random(30, 90) * scale), .sand)) } }
        } else { facing = m.way; mat!.sand = 1 }
        if big, t > 2, t < b + 0.6, random() < dt * 1.6 { effects.append(.whiff(CGPoint(x: rear.x + random(-8, 8) * scale, y: rear.y - 22 * scale))) }
        at(b, 0) { cue(.dig, l.asked) }
        at(c + 0.35, 1) { need = nil; deeds.append(big ? .pooped : .peed); happy = 1; if big, !reducedMotion { startRace(l.asked) } else { leave() } }   // 拉完一身轻，真猫也会突然疯跑
    }

    // MARK: 跑酷
    private func startRace(_ asked: Bool) {
        let hidden = mode == .hide; mat?.leaving = true; if hidden { feet = hiddenBody(peek); tilt = 0; peek = 1 }
        life = Life(act: .race, asked: asked); along = clamp(along, innerStart, innerEnd); let p = dock.point(along, dock.edge + 2)
        jump(0.18, height: 0.7, clip: hidden, to: { p }, end: { [unowned self] in setMode(.life); life?.legs = route(); cue(.happy, asked); energy = clamp(energy - 0.15, 0, 1) })
    }
    /// 路线：沿程序坞冲到头，跳上附近的窗口边跑过去，再贴着对面的屏幕边冲下来，最后回程序坞
    func route() -> [Leg] {
        var out: [Leg] = [], at = feet; let s = dock.screen, side = dock.side, V = 1250 * pow(size / 46, 0.4), lo = dock.start + 8, hi = dock.end - 8
        func run(_ p: CGPoint, _ w: Side, _ ledge: Ledge? = nil) { out.append(Leg(kind: .run, from: at, to: p, wall: w, T: max(0.1, hypot(p.x - at.x, p.y - at.y) / V), ledge: ledge?.id, inside: ledge?.inside == true)); at = p }
        func leap(_ p: CGPoint, _ w: Side) { out.append(Leg(kind: .leap, from: at, to: p, wall: w, T: 0.2 + hypot(p.x - at.x, p.y - at.y) / 1700)); at = p }
        func edge(_ a: CGFloat) -> CGPoint { dock.point(a, dock.edge + 2) }
        if side.sideways { if abs(lo - along) < 200 { run(edge(hi), side) }; run(edge(lo), side) }
        else {   // 程序坞在下面：冲到近的那头，跳上屏幕边往上爬
            let l = along - lo < hi - along, x = l ? s.minX + 1 : s.maxX - 1, foot = CGPoint(x: x, y: s.maxY - dock.edge - 90); run(edge(l ? lo : hi), side)
            if abs(foot.x - at.x) < 900 { leap(foot, l ? .left : .right); run(CGPoint(x: x, y: max(dock.menuBar + 90, (ledges.map(\.y).max() ?? 0) + 40)), l ? .left : .right) }
        }
        var left = ledges.filter { $0.to - $0.from > 140 }; func near(_ l: Ledge) -> CGPoint { CGPoint(x: clamp(at.x, l.from + 10, l.to - 10), y: l.y) }; func far(_ l: Ledge) -> CGFloat { let p = near(l); return hypot(p.x - at.x, p.y - at.y) }
        for _ in 0..<3 { guard let l = left.min(by: { far($0) < far($1) }), far(l) < 620 else { break }; leap(near(l), .bottom); run(CGPoint(x: l.to - at.x > at.x - l.from ? l.to - 10 : l.from + 10, y: l.y), .bottom, l); left.removeAll { $0.id == l.id } }
        let w: Side = side == .left ? .right : side == .right ? .left : out.last?.wall == .left ? .right : out.last?.wall == .right ? .left : at.x < s.midX ? .left : .right, x = w == .left ? s.minX + 1 : s.maxX - 1, bottom = side == .bottom ? s.maxY - dock.edge - 90 : s.maxY - 130, top = CGPoint(x: x, y: clamp(at.y + 50, dock.menuBar + 90, bottom - 160))
        if out.count > 1, hypot(top.x - at.x, top.y - at.y) < 760 {
            leap(top, w); run(CGPoint(x: x, y: bottom), w); let e = edge(w == .left ? lo : hi)
            if side == .bottom, hypot(e.x - at.x, e.y - at.y) < 760 { leap(e, .bottom) } else { let q = CGPoint(x: x + (w == .left ? -1 : 1) * 60 * scale, y: bottom + 30); out.append(Leg(kind: .slip, from: at, to: q, wall: w, T: 0.16)); at = edge(lo); out.append(Leg(kind: .gone, from: at, to: at, wall: side, T: 0.3)) }
        } else { at = edge(clamp(dock.along(at), lo, hi)); if dock.normal(out.last?.to ?? at) - dock.edge > 60 { out.append(Leg(kind: .gone, from: at, to: at, wall: side, T: 0.3)) }; run(edge(hi), side); run(edge(lo), side) }
        run(edge(lerp(lo, hi, dock.along(at) < (lo + hi) / 2 ? 0.55 : 0.45)), side); return out
    }
    private func race(_ dt: CGFloat) {
        if life!.vanish { fade -= dt / 0.14; if fade <= 0 { goHome() }; return }
        guard let g = leg else { tidy(); fade = 1; pitch = 0; deeds.append(.raced); return goHide() }
        if let id = g.ledge, !ledges.contains(where: { $0.id == id }) { life!.vanish = true; return }   // 脚下的窗口关了
        life!.u += dt / g.T; let u = min(life!.u, 1), was = feet, first = life!.leg == 0, e = first ? u * u * (2 - u) : u; quiet = 0; happy = max(happy, 0.1)
        feet = CGPoint(x: lerp(g.from.x, g.to.x, e), y: lerp(g.from.y, g.to.y, e)); tilt += (g.wall.wallAngle - tilt) * ease(dt, 0.035)
        let dx = g.to.x - g.from.x, dy = g.to.y - g.from.y
        switch g.kind {
        case .run:
            fade = 1; pitch *= exp(-dt / 0.04); facing = g.wall == .bottom ? (dx < 0 ? -1 : 1) : (g.wall == .right ? -1 : 1) * (dy < 0 ? -1 : 1); speed = hypot(dx, dy) / g.T; gait += dt * clamp(speed / (size * 1.7), 2.4, 10.5)
            if random() < dt * 34 { let k = random(30, 90) / max(hypot(dx, dy), 1); effects.append(.dust(CGPoint(x: feet.x, y: feet.y + random(-3, 3)), CGVector(dx: dx * k + random(-20, 20), dy: dy * k + random(-30, 8)))) }
        case .leap:
            feet.y -= (34 + hypot(dx, dy) * 0.14) * 4 * u * (1 - u); if abs(dx) > 5 { facing = dx < 0 ? -1 : 1 }; pitch += (clamp(atan2(feet.y - was.y, max(abs(feet.x - was.x), 170 * dt)) * 0.7, -0.9, 0.75) - pitch) * ease(dt, 0.04)
        case .slip: fade = 1
        case .gone: fade = 0; tilt = g.wall.wallAngle; pitch = 0
        }
        if u >= 1 { if g.kind == .leap { squashV += 6; pitch = 0 }; life!.leg += 1; life!.u = 0 }
    }
}

@inlinable func smooth(_ u: CGFloat) -> CGFloat { u * u * (3 - 2 * u) }
