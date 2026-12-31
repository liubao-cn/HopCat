import CoreGraphics

/// 一截软绳：拎着的身子就是它。坐标都是相对手的，每一下手动了，身子还留在原地
struct Rope {
    private(set) var p: [CGPoint]
    private var q: [CGPoint]
    private let len: [CGFloat]
    init(_ len: [CGFloat], stretch: CGFloat) { var y: CGFloat = 0; p = [.zero] + len.map { y += $0 * stretch; return CGPoint(x: 0, y: y) }; q = p; self.len = len }
    mutating func step(_ dt: CGFloat, shift: CGVector, stretch: CGFloat) {
        let keep = exp(-dt * 6), far = hypot(shift.dx, shift.dy), cut = far > 45 ? 45 / far : 1, sx = shift.dx * cut, sy = shift.dy * cut
        for i in 1..<p.count {
            let a = CGPoint(x: p[i].x - sx, y: p[i].y - sy), b = CGPoint(x: q[i].x - sx, y: q[i].y - sy)
            p[i] = CGPoint(x: a.x + (a.x - b.x) * keep, y: a.y + (a.y - b.y) * keep + 9000 * dt * dt); q[i] = a
        }
        for _ in 0..<8 { for i in 1..<p.count {
            let dx = p[i].x - p[i - 1].x, dy = p[i].y - p[i - 1].y, d = max(hypot(dx, dy), 0.001), e = (d - len[i - 1] * stretch) / d, mine: CGFloat = i == 1 ? 1 : 0.5
            p[i].x -= dx * e * mine; p[i].y -= dy * e * mine; if i > 1 { p[i - 1].x += dx * e * 0.5; p[i - 1].y += dy * e * 0.5 }
        } }
        /* 有骨头的：再怎么甩也不会对折起来，更不会翻到手上面去 */
        var bend: CGFloat = 0
        for i in 1..<p.count {
            let a = atan2(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y), off = atan2(sin(a - bend), cos(a - bend)), top: CGFloat = i == 1 ? 1 : 0.42; bend = clamp(bend + clamp(off, -top, top), -1.35, 1.35)
            let l = len[i - 1] * stretch; p[i] = CGPoint(x: p[i - 1].x + sin(bend) * l, y: p[i - 1].y + cos(bend) * l)
        }
    }
}

/// 离开程序坞、在整块屏幕上活动的时候：被你拎着、往下掉、待在你放的地方、追逗猫棒
struct Loose {
    enum Step { case held, air, climb, stay, wall, duck, stalk, chase, grab, gone }
    var step: Step, t: CGFloat = 0, v = CGVector.zero
    /// 脚下的窗口，空就是屏幕底边；坐在从左边数过来几成的地方
    var ledge: Ledge?, at: CGFloat = 0.5
    /// 手在哪；身子这会儿拉到多长
    var grip = CGPoint.zero, rope = Rope([36, 33, 34], stretch: 0.45), long: CGFloat = 0.45, longV: CGFloat = 0
    /// 瞄准了要落在哪；空就是随便掉
    var from = CGPoint.zero, to: CGPoint?, goal: Ledge?, T: CGFloat = 1
    /// 往下扑时别又踩回原来那个窗口；一直往下掉，掉出屏幕；刚从程序坞后面钻出来
    var skip: Int?, sink = false, emerging = false
    /// 脚下的窗口多久没挪了；刚挪了多少；这会儿多快
    var rode: CGFloat = 9, push = CGVector.zero, wind = CGVector.zero
    /// 正在玩逗猫棒；这一下要等多久；扑空后多久内不再抓
    var play = false, wait: CGFloat = 0, cool: CGFloat = 0
}

extension Brain {
    var looseStep: Loose.Step? { mode == .loose ? loose?.step : nil }
    public var isHeld: Bool { looseStep == .held }
    /// 躲在屏幕侧边后面探头
    var walled: Bool { looseStep == .wall }
    /// 安安稳稳待在你放的地方
    var parked: Bool { looseStep == .stay && !windy }
    /// 正坐在哪个窗口上
    public var seat: Int? { looseStep == .stay ? loose?.ledge?.id : nil }
    /// 那个窗口上回量到的位置
    public var seatBox: CGRect? { looseStep == .stay ? loose?.ledge?.box : nil }
    /// 小键盘架着，正陪你打字
    public var typing: Bool { desk > 0 }
    /// 坐着的窗口正被你拖着跑
    public var windy: Bool { looseStep == .stay && loose.map { hypot($0.wind.dx, $0.wind.dy) > 90 } ?? false }
    /// 离开程序坞时画面铺到哪块屏幕
    public var field: CGRect { mode == .loose ? yard.screen : visit?.screen ?? dock.screen }
    /// 正在往窗口、程序坞后面躲
    private var onDockScreen: Bool { dock.handy && yard.screen == dock.screen }
    /// 屏幕底边能站的范围，让开竖着的程序坞
    var ground: (from: CGFloat, to: CGFloat) {
        let s = yard.screen, pad = 26 * scale, d = dock.edge + pad; return (s.minX + (onDockScreen && dock.side == .left ? d : pad), s.maxX - (onDockScreen && dock.side == .right ? d : pad))
    }
    func phase(_ s: Loose.Step) { loose?.step = s; loose?.t = 0; act = 0 }

    // MARK: 拎起来、放下
    /// 从哪儿都能拎：程序坞后面、窗口上、正躺着打滚
    public func grab() {
        guard let p = pointer, !isHeld, mode != .meet else { return }
        let from = [.hide, .loose, .life, .perch].contains(mode) ? head : p, was = mode == .hide ? 1 : turn
        letGo(); loose = Loose(step: .held); loose!.grip = from; setMode(.loose); turn = was < 0 ? -1 : 1; facing = turn; happy = 0; quiet = 0; pose = .sit; cue(.hi, true); squashV -= 5
    }
    /// 手里的事全放下，准备离开程序坞
    func letGo() { tidy(); dropBubble(); trip = nil; shy = 0; peek = 0; tilt = 0; pitch = 0; spin = 0; speed = 0; fade = 1; bliss = 0; linger = 0; saidLeft = 0 }

    private func carry(_ dt: CGFloat) {
        guard let p = pointer else { return drop() }
        let k = scale, was = loose!.grip, e = ease(dt, loose!.t < 0.12 ? 0.035 : 0.012), g = CGPoint(x: lerp(was.x, p.x, e), y: lerp(was.y, p.y, e)), d = CGVector(dx: g.x - was.x, dy: g.y - was.y), q = ease(dt, 0.045)
        loose!.t += dt; loose!.grip = g; loose!.v = CGVector(dx: lerp(loose!.v.dx, d.dx / dt, q), dy: lerp(loose!.v.dy, d.dy / dt, q))
        /* 一拎就拉长，有点弹 */
        loose!.longV += ((1 - loose!.long) * 190 - loose!.longV * 13) * dt; loose!.long = clamp(loose!.long + loose!.longV * dt, 0.4, 1.35)
        loose!.rope.step(dt, shift: CGVector(dx: d.dx / k, dy: d.dy / k), stretch: loose!.long); feet = CGPoint(x: g.x, y: g.y + Pose.long * k); quiet = 0
    }

    public func drop() {
        guard isHeld, let l = loose else { return }
        let g = l.grip, s = yard.screen, v = l.v; feet = CGPoint(x: g.x + l.rope.p[3].x * scale * 0.5, y: g.y + (l.rope.p[3].y + 34) * scale)
        if onDockScreen, dock.normal(g) < dock.edge + 26, dock.along(g) > dock.start - 40, dock.along(g) < dock.end + 40 { nest = nil; return dive(at: dock.along(g)) }
        for right in [false, true] where abs(g.x - (right ? s.maxX : s.minX)) < 34 && !(onDockScreen && dock.side == (right ? .right : .left)) { peek = 0; cornerY = clamp(g.y, s.minY + 60, s.maxY - 60); wallRight = right; nest = .wall(screen: yard.id, right: right, at: (cornerY - s.minY) / max(s.height, 1)); return phase(.wall) }
        /* 脚边正好有个窗口边，就放上去；没有就往下掉。手甩得快，就顺着飞出去 */
        let near = yard.ledges.filter { g.x > $0.from - 20 && g.x < $0.to + 20 && $0.y > g.y - 24 && $0.y < feet.y + 46 * scale }.min { abs($0.y - feet.y) < abs($1.y - feet.y) }
        if hypot(v.dx, v.dy) < 700, let e = near { loose!.from = feet; loose!.to = CGPoint(x: clamp(g.x, e.from + 14, e.to - 14), y: e.y); loose!.goal = e; loose!.T = 0.16 }
        else { loose!.v = CGVector(dx: clamp(v.dx * 0.8, -1500, 1500), dy: clamp(v.dy * 0.8, -1300, 900)); loose!.to = nil }
        if abs(v.dx) > 200 { facing = v.dx < 0 ? -1 : 1 }; phase(.air)
    }
    /// 一头扎回程序坞后面
    func dive(at a: CGFloat? = nil) {
        letGo(); along = clamp(a ?? dock.along(feet) + (dock.side.sideways ? -40 * scale : 0), innerStart, innerEnd)
        jump(0.26, height: 0.6, clip: true, keepAlong: true, to: { [unowned self] in hiddenBody() }, end: { [unowned self] in setMode(.hide); peek = 1; quiet = 0; nodLeft = 20 })
    }

    // MARK: 空中
    private func fly(_ dt: CGFloat) {
        loose!.t += dt; loose!.cool -= dt; let was = feet, s = yard.screen, t = loose!.t; if t > 0.17 { loose!.emerging = false }
        if let to = loose!.to {
            let u = clamp(t / loose!.T, 0, 1), a = loose!.from, up = (8 + hypot(to.x - a.x, to.y - a.y) * 0.1) * size / 46; feet = CGPoint(x: lerp(a.x, to.x, u), y: lerp(a.y, to.y, u) - up * 4 * u * (1 - u)); if u >= 1 { land(loose!.goal) }; return
        }
        if loose!.play, let f = feather, loose!.T - t > 0.04 {   // 半空中还能扭身子去够，但扭不了太多：你突然一甩，它就扑空
            let left = loose!.T - t, x = f.p.x + f.v.dx * left * 0.9 - facing * 14 * scale, y = f.p.y + f.v.dy * left * 0.9 + 62 * scale
            loose!.v.dx += clamp((x - feet.x) / left - loose!.v.dx, -2400 * dt, 2400 * dt); loose!.v.dy += clamp((y - feet.y) / left - 1300 * left - loose!.v.dy, -1500 * dt, 1500 * dt)
        }
        loose!.v.dy += 2600 * dt; if !loose!.play { loose!.v.dx *= exp(-dt * 0.5) }; feet.x += loose!.v.dx * dt; feet.y += loose!.v.dy * dt; let v = loose!.v, pad = 16 * scale
        if feet.x < s.minX + pad { feet.x = s.minX + pad; loose!.v.dx = abs(v.dx) * 0.35 } else if feet.x > s.maxX - pad { feet.x = s.maxX - pad; loose!.v.dx = -abs(v.dx) * 0.35 }
        if feet.y < s.minY - 60 { feet.y = s.minY - 60; loose!.v.dy = max(v.dy, 0) }
        pitch += (clamp(atan2(v.dy, max(abs(v.dx), 420)) * 0.7, -0.9, 0.7) - pitch) * ease(dt, 0.05)
        if loose!.play, loose!.cool <= 0, let f = feather, hypot(f.p.x - feet.x - facing * 14 * scale, f.p.y - feet.y + 62 * scale) < 34 * scale + 10 { return catchIt() }
        if loose!.sink { if feet.y > s.maxY + 110 * scale { goHome(); shy = 0.5 }; return }
        guard loose!.v.dy > 0 else { return }
        if let l = yard.ledges.filter({ $0.id != loose!.skip && was.y <= $0.y + 0.5 && feet.y >= $0.y && feet.x > $0.from - 14 && feet.x < $0.to + 14 }).min(by: { $0.y < $1.y }) { return land(l) }
        if onDockScreen, dock.side == .bottom, feet.y >= s.maxY - dock.edge, feet.x > dock.start - 20, feet.x < dock.end + 20, !wand { if !loose!.play { nest = nil }; return dive() }
        if feet.y >= s.maxY { land(nil) }
    }
    private func land(_ l: Ledge?) {
        let fast = loose!.v.dy, lo = l.map { $0.from + 10 } ?? ground.from, hi = l.map { $0.to - 10 } ?? ground.to; feet = CGPoint(x: clamp(feet.x, min(lo, hi), max(lo, hi)), y: l?.y ?? yard.screen.maxY)
        squashV += clamp(fast / 150, 4, 11); pitch = 0; tilt = 0; if fast > 500 { for _ in 0..<5 { puff() } }
        loose!.ledge = l; loose!.v = .zero; loose!.to = nil; loose!.goal = nil; loose!.skip = nil; loose!.rode = 9; loose!.wind = .zero; loose!.at = l.map { (feet.x - $0.box.minX) / max($0.box.width, 1) } ?? 0.5
        if loose!.play { if wand { loose!.wait = random(0.2, 0.5) * clamp(temper.react, 0.6, 1.7); phase(.stalk) } else { retire() }; return }
        nest = l.map { .window(app: $0.app, at: loose!.at) } ?? .floor(screen: yard.id, at: (feet.x - yard.screen.minX) / max(yard.screen.width, 1)); quiet = 0; phase(.stay)
    }
    func puff(_ at: CGPoint? = nil) { let p = at ?? feet; effects.append(.dust(CGPoint(x: p.x + random(-14, 14) * scale, y: p.y - random(0, 8) * scale), CGVector(dx: random(-90, 90), dy: random(-60, -10)))) }

    // MARK: 待在你放的地方
    /// 有事要离开：报信、荡秋千、吃饭、送礼物、你点名、没人时出去逛、你叫它搬回去
    private var needed: Bool { !queue.isEmpty && !holdOn || wantSwing || wanted != nil || hungry || present != nil || leaving != nil && !dock.handy || mayRoam && (urge != nil || wantTrip) || nest == nil }
    private func stay(_ dt: CGFloat) {
        loose!.t += dt; loose!.rode += dt; act += dt; let p = loose!.push, e = ease(dt, 0.05); loose!.push = .zero; loose!.wind = CGVector(dx: lerp(loose!.wind.dx, p.dx / dt, e), dy: lerp(loose!.wind.dy, p.dy / dt, e))
        if windy { quiet = 0; if abs(loose!.wind.dx) > 160 { facing = loose!.wind.dx < 0 ? -1 : 1 } } else { quiet = near || pet > 0 || happy > 0 ? 0 : quiet + dt }
        if wand { loose!.play = true; loose!.wait = 0.25; return phase(.stalk) }; if needed { return phase(.duck) }
        if let l = loose!.ledge {
            guard loose!.rode > 0.4 else { return }
            guard let now = yard.ledges.first(where: { $0.id == l.id && feet.x > $0.from - 26 && feet.x < $0.to + 26 }) else {
                if yard.shown.contains(l.id) { return phase(.duck) }   // 被别的窗口挡住了：躲到后面
                loose!.sink = true; loose!.v = CGVector(dx: 0, dy: -260); return phase(.air)   // 窗口没了：愣一下，掉下去
            }
            if now != l { loose!.ledge = now; feet = CGPoint(x: now.box.minX + loose!.at * now.box.width, y: now.y) }
        }
        else if loose!.ledge == nil {   // 屏幕底边：分辨率变了跟着挪，屏幕拔了就回去
            guard let n = nestPlace, case .floor = nest else { return phase(.duck) }; feet = n.at
        }
        snore()
    }
    /// 你切到别的桌面了：坐在窗口上的马上收起来
    public func spaceChanged() { if mode == .loose, loose?.ledge != nil, [.stay, .climb, .duck].contains(looseStep) { phase(.gone) } }
    /// 脚下那个窗口这会儿在哪。你拖着它的时候每一帧都告诉它
    public func ride(_ b: CGRect) {
        guard looseStep == .stay, let l = loose!.ledge, b != l.box, b.width > 40 else { return }
        let to = l.moved(to: b, menuBar: yard.menuBar), x = b.minX + loose!.at * b.width; loose!.push.dx += x - feet.x; loose!.push.dy += to.y - feet.y; feet = CGPoint(x: x, y: to.y); loose!.ledge = to; loose!.rode = 0
    }
    private func duck(_ dt: CGFloat) {
        loose!.t += dt; let u = clamp(loose!.t / 0.17, 0, 1); feet.y = (loose!.ledge?.y ?? yard.screen.maxY) + deep(loose!.ledge) * u * u; if u >= 1 { goHome(); shy = 0.3 }
    }
    private func climb(_ dt: CGFloat) {
        loose!.t += dt; let u = clamp(loose!.t / 0.42, 0, 1); feet.y = (loose!.ledge?.y ?? yard.screen.maxY) + deep(loose!.ledge) * (1 - u) * (1 - u); if u >= 1 { quiet = 0; phase(.stay) }
    }
    private func deep(_ l: Ledge?) -> CGFloat { l?.inside == true ? -(l!.y - yard.menuBar + 6) : 106 * scale }
    private func lean(_ dt: CGFloat) {
        loose!.t += dt; act += dt; if wand { feet = CGPoint(x: wallRight ? yard.screen.maxX - 20 * scale : yard.screen.minX + 20 * scale, y: cornerY + 60 * scale); loose!.play = true; peek = 0; return pounce() }
        quiet = near || pet > 0 || happy > 0 ? 0 : quiet + dt; let off = needed || nestPlace == nil; if let n = nestPlace { cornerY = n.at.y }; peek += ((off ? -0.2 : near ? 1.15 : 0.95) - peek) * ease(dt, off ? 0.05 : 0.14); if off, peek <= 0 { return goHome() }; snore()
    }

    // MARK: 搬家
    /// 重启后告诉它原来住哪；给空就是叫它搬回程序坞
    public func move(to n: Nest?) { nest = n; settled = 0; if n == nil, looseStep == .air { loose!.play = true } }   // 还在半空：落地就回家
    /// 给它安的家这会儿能不能去：窗口露着、那块屏幕还在
    var nestPlace: (at: CGPoint, ledge: Ledge?, right: Bool?)? {
        let s = yard.screen
        switch nest {
        case .window(let app, let at): for l in yard.ledges where l.app == app { let x = l.box.minX + at * l.box.width; if x > l.from - 12, x < l.to + 12 { return (CGPoint(x: x, y: l.y), l, nil) } }; return nil
        case .floor(let id, let at): return id == yard.id ? (CGPoint(x: clamp(s.minX + at * s.width, ground.from, max(ground.from, ground.to)), y: s.maxY), nil, nil) : nil
        case .wall(let id, let right, let at): return id == yard.id ? (CGPoint(x: right ? s.maxX : s.minX, y: s.minY + at * s.height), nil, right) : nil
        case nil: return nil
        }
    }
    /// 眼下没别的事，住处也空着：准备搬过去
    var homeward: Bool { nest != nil && !hungry && present == nil && leaving == nil && !holdOn && nestPlace != nil }
    /// 住处空出来了，稳一会儿再搬，免得你切软件时它跟着乱跑
    func homing(_ dt: CGFloat) -> Bool {
        guard homeward, let n = nestPlace, pet == 0 else { settled = 0; return false }
        settled += dt; guard settled > 0.9 else { return false }
        peek = max(0, peek - dt / 0.12); guard peek == 0 else { return true }
        let was = facing; letGo(); loose = Loose(step: .climb); loose!.ledge = n.ledge; if let l = n.ledge { loose!.at = (n.at.x - l.box.minX) / max(l.box.width, 1) }; setMode(.loose); feet = CGPoint(x: n.at.x, y: n.at.y + deep(n.ledge)); facing = was; turn = was; pose = n.ledge?.inside == true ? .sneak : .sit; settled = 0; quiet = 0
        if let right = n.right { wallRight = right; cornerY = n.at.y; phase(.wall) }; return true
    }

    func loosen(_ dt: CGFloat) {
        guard loose != nil else { return goHome() }
        switch loose!.step {
        case .held: carry(dt)
        case .air: fly(dt)
        case .stay: stay(dt)
        case .climb: climb(dt)
        case .duck: duck(dt)
        case .wall: lean(dt)
        case .stalk: prowl(dt)
        case .chase: rush(dt)
        case .grab: hangOn(dt)
        case .gone: fade -= dt / 0.16; if fade <= 0 { goHome(); shy = 0.3 }
        }
    }
}
