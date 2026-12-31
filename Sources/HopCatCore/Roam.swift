import CoreGraphics

/// 溜出来逛一趟：先在程序坞边听听动静，看看程序坞里的几个软件，再从窗口后面爬出来，
/// 沿着窗口边走走、闻闻、拍拍，够一够状态栏里的图标，累了找个窗口趴着睡。你一动，它马上躲好。
struct Trip {
    enum Act { case sniff, sit, tap, groom, reach }
    enum Step { case listen, wall(String), browse(Act), climb, walk(CGFloat), look(Act), leap, duck, corner, nap }
    var step = Step.listen, t: CGFloat = 0
    var ledge: Ledge?, next: Ledge?
    /// 还想逛几个地方；在这个地方还想做几件事
    var stops = 0, chores = 0
    var seen: Set<String> = [], cornered = false
    /// 在程序坞上还想看几个软件；这会儿是不是在程序坞上；正要去够状态栏里的哪个图标
    var icons = 0, onDock = false, target: MenuIcon?
    var from = CGPoint.zero, to = CGPoint.zero, T: CGFloat = 1, paces: CGFloat = 0
    /// 正在开溜：先愣一下，再躲
    var fleeing = false, vanish = false
}

extension Brain {
    public var walking: Bool { if case .walk = trip?.step, mode == .roam { return true }; return false }
    public var napping: Bool { if case .nap = trip?.step, mode == .roam { return true }; return false }
    var inCorner: Bool { if case .corner = trip?.step, mode == .roam { return true }; return walled || peeping }
    private var leaping: Bool { if case .leap = trip?.step { return true }; return false }
    /// 离开了程序坞，在窗口边上或屏幕另一边
    public var outside: Bool { mode == .roam && trip?.onDock != true || racing || mode == .loose }
    var browsing: Bool { if case .browse = trip?.step, mode == .roam { return true }; return false }
    var reaching: Bool { if case .look(.reach) = trip?.step, mode == .roam { return true }; return false }
    var settledOnLedge: Bool { switch trip?.step { case .walk, .look, .nap: mode == .roam; default: false } }
    /// 画出来的最高点
    var crown: CGFloat { feet.y + (pose[.hdy] - max(23.5, lerp(37.5, 15, clamp(pose[.ear], 0, 1))) - 5.5) * scale }
    public func takeVisits() -> [String] { defer { visits.removeAll() }; return visits }

    /// 这会儿能不能待在外面
    var mayRoam: Bool { roamsOn && free && !holdOn && !hovering && queue.isEmpty && !wantSwing && wanted == nil }
    /// 逛到一半饿了、想上厕所了：先回家办正事
    var called: Bool { hungry || urge != nil }
    var wantTrip: Bool { mayRoam && !called && (trip != nil || (!reducedMotion && dock.handy && tours < 2 && (!ledges.isEmpty || dock.visible && dock.icons.count > 3))) }
    private var strollSpeed: CGFloat { 52 * size / 46 * (temperID == .lazy ? 0.7 : temperID == .hyper ? 1.4 : 1) }
    /// 完全藏到窗口后面时，脚要往下（或往菜单栏里）挪多少
    private func depth(_ l: Ledge) -> CGFloat { l.inside ? -(l.y - dock.menuBar + 6) : 106 * scale }
    /// 爬上来、躲下去时只画露出来的部分
    var ledgeClip: CGRect? {
        if mode == .loose, let l = loose, l.step == .climb || l.step == .duck, let e = l.ledge { let s = yard.screen; return e.inside ? CGRect(x: s.minX, y: yard.menuBar, width: s.width, height: s.maxY - yard.menuBar) : CGRect(x: s.minX, y: s.minY, width: s.width, height: e.y - s.minY) }
        guard mode == .roam, let l = trip?.ledge, feet.y != l.y else { return nil }
        switch trip!.step { case .climb, .duck: break; default: return nil }
        let s = dock.screen; return l.inside ? CGRect(x: s.minX, y: dock.menuBar, width: s.width, height: s.maxY - dock.menuBar) : CGRect(x: s.minX, y: s.minY, width: s.width, height: l.y - s.minY)
    }

    private func go(_ s: Trip.Step) { trip?.step = s; trip?.t = 0 }

    /// 还在程序坞后面：多探出来一点，左右看看，没人就缩回去、换个地方冒出来
    func sneakOut(_ dt: CGFloat) {
        if trip == nil { trip = Trip(); trip!.stops = 3 + Int(random() * 3); trip!.icons = dock.visible && dock.icons.count > 3 ? 2 + Int(random() * 2) : 0; tours += 1 }
        trip!.t += dt; quiet = 0
        if trip!.t < 1.6 { peek += (1.42 - peek) * ease(dt, 0.18); return }
        if trip!.icons > 0, let id = nextIcon() { return stepOut(to: id) }
        peek -= dt / 0.14; if peek <= 0 { peek = 0; if let l = pick() { appear(l) } else { goHome() } }
    }

    // MARK: 逛程序坞
    /// 挑一个离得不远、这趟没看过的图标
    private func nextIcon() -> String? {
        let near = dock.icons.filter { let d = abs($0.along - along) / dock.cell; return d > 1.5 && d < 9 && !trip!.seen.contains($0.name) && !$0.name.isEmpty }
        return near.isEmpty ? nil : near[min(near.count - 1, Int(random() * CGFloat(near.count)))].id
    }
    /// 从程序坞后面钻出来，或从气泡上跳下来，沿着程序坞边走过去
    private func stepOut(to id: String) {
        guard let there = dock.icons.first(where: { $0.id == id })?.along else { return }
        let fromHiding = mode == .hide, next = along + (there < along ? -1 : 1) * dock.cell * 0.7
        trip!.icons -= 1; trip!.onDock = true; dropBubble(); if fromHiding { feet = hiddenBody(peek); tilt = 0; peek = 1 }
        jump(0.28, height: 0.7, clip: fromHiding, to: { [unowned self] in dock.point(next, dock.contour(next)) }, end: { [unowned self] in setMode(.roam); go(.wall(id)) })
    }
    private func browse(_ dt: CGFloat) {
        guard mayRoam, !called else { return bolt() }
        trip!.t += dt
        switch trip!.step {
        case .wall(let id):
            guard let j = dock.icons.firstIndex(where: { $0.id == id }) else { return bolt() }
            let left = dock.icons[j].along - along, step = min(abs(left), strollSpeed * 1.7 * dt); along += left < 0 ? -step : step; gait += step / (40 * scale); feet = dock.point(along, dock.contour(along))
            tilt += (dock.side.wallAngle - tilt) * ease(dt, 0.06); facing = (dock.side == .right ? -1 : 1) * (left < 0 ? -1 : 1); guard abs(left) < 2 else { return }
            label(j); jump(0.3, to: { [unowned self] in perch(current) }, end: { [unowned self] in setMode(.roam); squashV += 5; let n = icon(current).name; if trip!.seen.insert(n).inserted { visits.append(n) }; go(.browse([.sniff, .tap, .sit][min(2, Int(random() * 3))])) })
        case .browse(let a):
            feet = perch(current); along = icon(current).along
            if a == .tap, trip!.t > 0.35 + act * 0.36, act < 3 { act += 1; squashV += 1.5; if act == 1 { let i = icon(current); effects.append(.pawPrint(dock.point(i.along, max(i.outer - i.size * 0.45, i.size * 0.4)), size: i.size * 0.3, angle: random(-0.4, 0.4))) } }
            guard trip!.t > (a == .sit ? 2.6 : 1.9) else { return }
            if trip!.icons > 0, let id = nextIcon() { return stepOut(to: id) }
            /* 看够了：缩回程序坞后面。有窗口可逛就从那边冒出来，没有就到此为止 */
            dropBubble(); trip!.icons = 0; along = clamp(along, innerStart, innerEnd)
            jump(0.26, height: 0.8, clip: true, keepAlong: true, to: { [unowned self] in hiddenBody() }, end: { [unowned self] in guard mayRoam else { return goHome() }; setMode(.hide); peek = 1; quiet = 0; if ledges.isEmpty { trip = nil; tours = 2 } else { trip!.onDock = false; trip!.t = 1.6 } })
        default: bolt()
        }
    }
    /// 在程序坞上被你撞见：一头扎回去
    func bolt() {
        dropBubble(); tidy(); along = clamp(along, innerStart, innerEnd); trip?.onDock = false
        jump(0.18, height: 0.5, clip: true, keepAlong: true, to: { [unowned self] in hiddenBody(0) }, end: { [unowned self] in goHome() })
    }

    // MARK: 逛窗口
    /// 挑下一个去处：没逛过的软件优先
    private func pick() -> Ledge? {
        let others = ledges.filter { $0.id != trip?.ledge?.id }, fresh = others.filter { !(trip?.seen.contains($0.app) ?? false) }, from = fresh.isEmpty ? others : fresh
        return from.isEmpty ? nil : from[min(from.count - 1, Int(random() * CGFloat(from.count)))]
    }

    private func appear(_ l: Ledge) {
        setMode(.roam); trip!.onDock = false; trip!.target = nil; trip!.ledge = l; trip!.next = nil; trip!.chores = 1 + Int(random() * 2.4) + (l.inside && !menuIcons.isEmpty ? 2 : 0); tilt = 0; pitch = 0; speed = 0; facing = random() < 0.5 ? -1 : 1; turn = facing; fade = 1
        feet = CGPoint(x: random(l.from + 30, l.to - 30), y: l.y + depth(l)); if l.inside { pose = .sneak } else { pose = .sit }
        go(.climb)
    }
    private func arrived() { guard let l = trip?.ledge else { return }; feet.y = l.y; if trip!.seen.insert(l.app).inserted, !l.app.isEmpty { visits.append(l.app) }; trip!.stops <= 0 ? lieDown() : stroll() }
    private func stroll() {
        let l = trip!.ledge!
        /* 头顶就是状态栏：挑个没碰过的图标，走到它下面去够 */
        if l.inside, let m = menuIcons.filter({ $0.x > l.from + 20 && $0.x < l.to - 20 && !trip!.seen.contains($0.app) && abs($0.x - feet.x) < 700 }).min(by: { abs($0.x - feet.x) < abs($1.x - feet.x) }) { trip!.target = m; return go(.walk(m.x - facing(to: m.x) * 14 * scale)) }
        let far = random(70, 260), right = feet.x + far <= l.to - 20, left = feet.x - far >= l.from + 20
        let x = right && (!left || random() < 0.5) ? feet.x + far : left ? feet.x - far : (l.to - feet.x > feet.x - l.from ? l.to - 24 : l.from + 24); go(.walk(x))
    }
    private func facing(to x: CGFloat) -> CGFloat { x < feet.x ? -1 : 1 }
    private func lieDown() { quiet = 9.1; act = 5.5; go(.nap) }

    /// 这个窗口逛够了
    private func moveOn() {
        trip!.stops -= 1; guard trip!.stops > 0, let l = trip!.ledge else { return lieDown() }
        if let n = pick() {
            let x = clamp(feet.x, n.from + 30, n.to - 30), dx = x - feet.x, dy = n.y - l.y
            if !n.inside, !l.inside, abs(dx) <= 420, abs(dy) <= 300, abs(dx) + abs(dy) > 40 {
                trip!.from = feet; trip!.to = CGPoint(x: x, y: n.y); trip!.T = 0.42 + hypot(dx, dy) / 1300; trip!.next = n; if abs(dx) > 4 { facing = dx < 0 ? -1 : 1 }; go(.leap)
            } else { trip!.next = n; go(.duck) }
        } else if !trip!.cornered { trip!.cornered = true; go(.duck) } else { stroll() }   // 只有这一个窗口：去屏幕另一边探个头再回来
    }

    func goHome() { tidy(); setMode(.hide); trip = nil; fade = 1; peek = 0; shy = 1.4; quiet = 0; tilt = 0; pitch = 0; nodLeft = 20 }

    func roam(_ dt: CGFloat) {
        if trip?.onDock == true { return browse(dt) }
        guard var l = trip?.ledge else { return goHome() }
        trip!.t += dt
        /* 脚下的窗口挪了一点就跟着，关了就消失 */
        if let now = ledges.first(where: { $0.id == l.id && feet.x >= $0.from - 30 && feet.x <= $0.to + 30 }) { if now != l { let d = now.y - l.y; l = now; trip!.ledge = now; if abs(d) < 60 { feet.y += d } else { trip!.vanish = true } } }
        else if !inCorner, !leaping { trip!.vanish = true }
        if !mayRoam || called, !trip!.fleeing { trip!.fleeing = true; trip!.next = nil; switch trip!.step { case .walk, .look, .nap: squashV -= 5; go(.duck); trip!.t = -0.09; case .duck: break; case .corner: trip!.t = max(trip!.t, 3); default: trip!.vanish = true } }
        if trip!.vanish { fade -= dt / 0.14; if fade <= 0 { goHome() }; return }
        let t = trip!.t
        switch trip!.step {
        case .listen, .wall, .browse: goHome()
        case .climb:
            if l.inside { let u = clamp(t / 0.55, 0, 1); feet.y = l.y + depth(l) * (1 - u) * (1 - u); if u >= 1 { arrived() }; return }
            /* 先只露出耳朵和眼睛，左右看看，再整个爬上来 */
            let d = depth(l), k: CGFloat = t < 0.35 ? lerp(1, 0.5, ease(t, 0.1)) : t < 1.15 ? 0.5 : 0.5 * pow(1 - clamp((t - 1.15) / 0.32, 0, 1), 2)
            feet.y = l.y + d * k; if t >= 1.47 { arrived() }
        case .walk(let x):
            let left = x - feet.x, step = min(abs(left), strollSpeed * dt); feet.y = l.y; facing = left < 0 ? -1 : 1; feet.x += facing * step; gait += step / (40 * scale); trip!.paces += step
            if trip!.paces > 17 * size / 46 { trip!.paces = 0; stepSide.toggle(); effects.append(.step(CGPoint(x: feet.x - facing * 12 * scale, y: feet.y - (stepSide ? 1 : 5)), facing)) }
            guard abs(left) <= step + 0.01 else { return }
            if let m = trip!.target { trip!.target = nil; if trip!.seen.insert(m.app).inserted { visits.append(m.app) }; go(.look(.reach)) } else { go(.look([.sniff, .sit, .tap, .groom][min(3, Int(random() * 4))])) }
        case .look(let a):
            feet.y = l.y; let long: CGFloat = a == .groom ? 2.6 : a == .sit ? 2.8 : 1.7
            if a == .sit { facing = Int(t / 0.95) % 2 == 0 ? turnFrom : -turnFrom } else { turnFrom = facing }
            if a == .tap, t > 0.35 + act * 0.36, act < 3 { act += 1; squashV += 1.5 }
            if t > long { act = 0; turnFrom = facing; trip!.chores -= 1; trip!.chores > 0 ? stroll() : moveOn() }
        case .leap:
            let u = clamp(t / trip!.T, 0, 1), a = trip!.from, b = trip!.to, up = (34 + max(0, a.y - b.y) * 0.3) * size / 46, q = CGPoint(x: lerp(a.x, b.x, u), y: lerp(a.y, b.y, u) - up * 4 * u * (1 - u))
            pitch += (clamp(atan2(q.y - feet.y, max(abs(q.x - feet.x), 170 * dt)) * 0.7, -0.9, 0.75) - pitch) * ease(dt, 0.04); feet = q
            if u >= 1 { guard ledges.contains(where: { $0.id == trip!.next?.id }) else { trip!.vanish = true; return }; pitch = 0; squashV += 7; trip!.ledge = trip!.next; trip!.next = nil; trip!.chores = 1 + Int(random() * 2.4); arrived() }
        case .duck:
            if t < 0 { return }
            let u = clamp(t / (trip!.fleeing ? 0.16 : 0.26), 0, 1); feet.y = l.y + depth(l) * u * u; guard u >= 1 else { return }
            if trip!.fleeing { return goHome() }
            if t < 0.7 { return }
            if let n = trip!.next { appear(n) } else { cornerY = lerp(dock.screen.minY, dock.screen.maxY, random(0.2, 0.6)); peek = 0; go(.corner) }
        case .corner:
            peek += ((t > 0.3 && t < 3 ? 1.12 : 0) - peek) * ease(dt, t < 3 ? 0.16 : 0.05); guard t > 3.25 || (trip!.fleeing && peek < 0.05) else { return }
            peek = 0; if trip!.fleeing { goHome() } else { trip!.stops = min(trip!.stops, 1); appear(l) }
        case .nap:
            feet.y = l.y; quiet += dt; act += dt; snore()
        }
    }
}
