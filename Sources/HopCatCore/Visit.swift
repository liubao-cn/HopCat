import CoreGraphics

/// 切换栏里的一个图标：是谁（只用来认是不是同一个）、中心在哪
public struct Slot: Equatable, Sendable { public let id: Int, x: CGFloat; public init(id: Int, x: CGFloat) { self.id = id; self.x = x } }

/// 系统弹出来的面板。只知道它在哪，不知道里面写了什么
public enum Panel: Equatable, Sendable {
    /// 切换软件的那一排：整个框、每个图标、选中第几个
    case switcher(box: CGRect, slots: [Slot], chosen: Int)
    /// 搜索框
    case search(bar: CGRect)
    /// Siri 的光球；它的回答一直铺到哪儿（小猫待在这下面）；它是不是正在说话
    case siri(orb: CGRect, below: CGFloat, speaking: Bool)
    fileprivate func alike(_ p: Panel) -> Bool { switch (self, p) { case (.switcher, .switcher), (.search, .search), (.siri, .siri): true; default: false } }
}

struct Visit {
    enum Step { case rise, sit, hop, run, bye, dive, sink, cheer, comfort }
    var panel: Panel, screen: CGRect, menuBar: CGFloat
    var step = Step.rise, t: CGFloat = 0, age: CGFloat = 0
    /// 临走前那句话、那颗爱心给过没有
    var said = false
    var from = CGPoint.zero, to = CGPoint.zero, T: CGFloat = 0.15
    /// 刚退出的软件原来在哪；这次是不是在吃 Siri 的醋
    var gone: CGFloat = 0, envy = false
    /// 躲在屏幕边看 Siri 时的高度
    var slide: CGFloat = 0
    var leaving: Bool { [.dive, .sink, .cheer, .comfort].contains(step) }
}

extension Brain {
    /// 正扒着搜索框，或者躲在屏幕边看 Siri：只露脑袋和爪子
    var peeping: Bool { guard mode == .visit, let v = visit, v.step != .cheer, v.step != .comfort else { return false }; if case .switcher = v.panel { return false }; return true }
    var atSiri: Bool { if mode == .visit, case .siri = visit?.panel { return true }; return false }
    var sulkingAtSiri: Bool { atSiri && visit?.envy == true }
    /// Siri 正说着话，它跟着点头
    var agreeing: Bool { if atSiri, !reducedMotion, visit?.envy == false, visit?.step != .sink, case .siri(_, _, true) = visit?.panel { return true }; return false }
    /// 面板开着、你在想，它也没在动：可以先不画
    var visitStill: Bool {
        guard mode == .visit, let v = visit, !v.leaving else { return false }
        switch v.panel { case .switcher: return v.step == .sit && quiet > 2.5; case .search: return v.age > 5 && lens == 1 && abs(peek - 1.62) < 0.006; case .siri: return v.age > 1.5 && abs(peek - 1.35) < 0.006 && abs(v.slide - besideOrb) < 0.5 }
    }
    public var visiting: Bool { mode == .visit }
    /// 正在切换栏上跑、跳、往里扎
    public var dashing: Bool { guard mode == .visit, let s = visit?.step else { return false }; return [.rise, .hop, .run, .dive, .sink].contains(s) }
    /// 从面板后面探头时，藏在哪条边后面
    var visitHideout: (side: Side, edge: CGFloat, along: CGFloat, screen: CGRect)? {
        guard peeping, let v = visit else { return nil }; let s = v.screen
        switch v.panel {
        case .search(let bar): return (.bottom, s.maxY - bar.minY, bar.maxX - max(64, 80 * scale), s)
        case .siri(let orb, _, _): return (orb.midX > s.midX ? .right : .left, 0, v.slide, s)
        case .switcher: return nil
        }
    }
    /// 从切换栏后面冒出来、退下去时，只画露在外面的部分
    var visitClip: CGRect? {
        guard mode == .visit, let v = visit, v.step == .rise || v.step == .sink, case .switcher(let box, _, _) = v.panel else { return nil }
        let s = v.screen; return CGRect(x: s.minX, y: s.minY - 200, width: s.width, height: box.minY + 1 - s.minY + 200)
    }

    /// 面板弹出来、有变化时告诉它；关掉时给空。`picked` 是你选了东西，不是取消
    public func show(_ p: Panel?, screen: CGRect, menuBar: CGFloat = 0, picked: Bool = false) {
        guard let p else { return panelClosed(picked) }
        if var v = visit, !v.leaving, v.panel.alike(p) {
            guard v.panel != p else { return }
            if case .switcher(_, let a, _) = v.panel, case .switcher(_, let b, _) = p, b.count < a.count, v.step != .rise, let g = a.first(where: { s in !b.contains { $0.id == s.id } }) { v.gone = g.x; v.step = .bye; v.t = 0; speed = 0 }
            v.panel = p; visit = v; quiet = 0; return
        }
        guard visitsOn, visit == nil || visit!.leaving, !isHeld, !wand, mode != .meet, life?.asked != true, errand?.asked != true else { return }   // 你喂的饭、点名要看的、正迎接你和陪着你的，先做完
        letGo(); setMode(.visit); visit = Visit(panel: p, screen: screen, menuBar: menuBar); facing = 1; turn = 1; pose = .sit; quiet = 0; happy = 0; lens = 0
        switch p {
        case .switcher(let box, let slots, let i): feet = CGPoint(x: slots.indices.contains(i) ? slots[i].x : box.midX, y: box.minY + 106 * scale)
        case .search: break
        case .siri: visit!.slide = besideOrb; visit!.envy = envious; if envious { envious = false; say("怎么找它，不找我", 3) }
        }
    }
}

// MARK: - 面板开着时做什么
extension Brain {
    private func panelClosed(_ picked: Bool) {
        guard var v = visit, !v.leaving else { return }; v.t = 0; v.from = feet; saidLeft = 0
        switch v.panel {
        case .switcher: v.step = picked && !reducedMotion && v.step != .rise ? .dive : .sink
        case .search(let bar):
            v.step = picked && v.age > 0.7 ? .cheer : !picked && v.age > 2.6 && comfortLeft <= 0 ? .comfort : .sink; guard v.step != .sink else { break }
            let h = head; feet = CGPoint(x: h.x - 8 * scale, y: h.y + 67 * scale); v.from = feet; turn = 1; facing = 1; pose = .sit; squashV += 4
            if v.step == .comfort { comfortLeft = 600; v.to = CGPoint(x: feet.x, y: bar.maxY); mat = Mat(kind: .cushion, at: v.to, width: 1.3 * size, way: 1) }
        case .siri: v.step = .sink
        }
        visit = v
    }
    private func depart() { goHome(); shy = 0.3 }
    private func next(_ s: Visit.Step) { visit?.step = s; visit?.t = 0 }

    func visiting(_ dt: CGFloat) {
        guard visit != nil else { return goHome() }
        visit!.t += dt; visit!.age += dt; quiet += dt
        switch visit!.panel {
        case .switcher(let box, let slots, let i): alongRow(dt, box, slots, i)
        case .search: atSearch(dt)
        case .siri: besideSiri(dt)
        }
    }

    // MARK: 切换软件：站在选中的图标正上方
    private func alongRow(_ dt: CGFloat, _ box: CGRect, _ slots: [Slot], _ i: Int) {
        let v = visit!, t = v.t, k = scale, y = box.minY + 1, x = slots.indices.contains(i) ? slots[i].x : box.midX, cell = slots.count > 1 ? slots[1].x - slots[0].x : 100, gap = x - feet.x
        switch v.step {
        case .rise: let u = clamp(t / 0.13, 0, 1); feet = CGPoint(x: x, y: y + 106 * k * (1 - u) * (1 - u)); if u >= 1 { squashV += 5; next(.sit) }
        case .sit:
            feet.y = y; pitch *= exp(-dt / 0.03); speed = 0; if reducedMotion || abs(gap) < 2 { feet.x = x; return }
            facing = gap < 0 ? -1 : 1; if abs(gap) > cell * 1.6 { return next(.run) }; visit!.from = feet; visit!.to = CGPoint(x: x, y: y); next(.hop)
        case .hop:
            if abs(gap) > cell * 1.7 { return next(.run) }   // 还没落地你又选远了：直接跑
            let u = clamp(t / v.T, 0, 1), up = 0.42 * size * 4 * u * (1 - u), was = feet; feet = CGPoint(x: lerp(v.from.x, v.to.x, u), y: y - up); pitch += (clamp((feet.y - was.y) / max(dt, 0.001) / 900, -0.4, 0.4) - pitch) * ease(dt, 0.03)
            if u >= 1 { feet.y = y; squashV += 6; next(.sit) }
        case .run:   // 像弹簧一样追过去，跑得越快越刹不住
            let a = gap * 330 - speed * 21; speed = clamp(speed + a * dt, -4200, 4200); feet = CGPoint(x: feet.x + speed * dt, y: y); pitch *= exp(-dt / 0.03); skidding = speed * a < 0 && abs(speed) > 420; if abs(speed) > 60 { facing = speed < 0 ? -1 : 1 }
            gait += dt * clamp(abs(speed) / (size * 1.7), 2.4, 10.5); if abs(speed) > 600, random() < dt * 60 { puff() }; if abs(gap) < 4, abs(speed) < 110 { feet.x = x; squashV += 3; skidding = false; next(.sit) }
        case .bye: feet.y = y; pitch = 0; if abs(v.gone - feet.x) > 3 { facing = v.gone < feet.x ? -1 : 1 }; if t > 0.85 { next(.sit) }
        case .dive:   // 往上一蹿，一头扎进图标里
            let u = clamp(t / 0.21, 0, 1); feet = CGPoint(x: lerp(v.from.x, x, smooth(u)), y: lerp(v.from.y, box.midY + 34 * k, u * u) - 0.5 * size * 4 * u * (1 - u)); pitch = lerp(-0.35, 1.3, smooth(u)); shrink = 1 - 0.55 * u * u; fade = u > 0.78 ? (1 - u) / 0.22 : 1
            if u >= 1 { for _ in 0..<6 { effects.append(.dust(CGPoint(x: x + random(-20, 20), y: box.midY + random(-14, 14)), CGVector(dx: random(-130, 130), dy: random(-130, 40)))) }; depart() }
        case .sink: let u = clamp(t / 0.14, 0, 1); feet.y = v.from.y + 70 * k * u * u; fade = 1 - u; if u >= 1 { depart() }
        case .cheer, .comfort: depart()
        }
    }

    // MARK: 搜索框：扒在上沿，举着放大镜陪你找
    private func atSearch(_ dt: CGFloat) {
        let v = visit!, t = v.t, k = scale
        switch v.step {
        case .sink: peek -= dt / 0.12; lens = 0; if peek <= 0 { depart() }
        case .cheer: let u = clamp(t / 0.62, 0, 1); feet = CGPoint(x: v.from.x, y: v.from.y - 0.55 * size * 4 * u * (1 - u)); happy = 0.5; if !v.said { visit!.said = true; effects.append(.heart(CGPoint(x: feet.x + 14 * k, y: feet.y - 96 * k))) }; fade = u > 0.7 ? (1 - u) / 0.3 : 1; if u >= 1 { depart() }
        case .comfort:   // 没找到也没关系：跳到小垫子上，歪着头拍拍你
            let u = clamp(t / 0.2, 0, 1); feet = CGPoint(x: v.to.x, y: lerp(v.from.y, v.to.y, u) - 8 * k * 4 * u * (1 - u)); if !v.said, t > 0.35 { visit!.said = true; say("没事，慢慢找", 1.3) }; if t > 1.95 { fade -= dt / 0.18; mat?.leaving = true; if fade <= 0 { depart() } }
        default: peek += (1.62 - peek) * ease(dt, 0.075); lens = clamp(lens + dt / 0.2, 0, 1)
        }
    }

    // MARK: Siri：躲在屏幕边探头看光球，一声不出
    private var besideOrb: CGFloat { guard let v = visit, case .siri(let orb, let below, _) = v.panel else { return 0 }; return clamp(max(orb.maxY, below) + 50 * scale + 6, v.screen.minY + 40, v.screen.maxY - 60) }
    private func besideSiri(_ dt: CGFloat) {
        let v = visit!; if v.step == .sink { peek -= dt / 0.14; if peek <= 0 { depart() }; return }
        peek += (1.35 - peek) * ease(dt, 0.12); visit!.slide += (besideOrb - v.slide) * ease(dt, 0.1); if v.envy, pet > 0.35 { visit!.envy = false; saidLeft = 0; happy = 1.6; effects.append(.heart(CGPoint(x: head.x - 18, y: head.y - 22 * scale))) }   // 摸一下就好了
    }

    func visitPose(_ to: inout Pose, _ look: inout Eyes, _ slow: inout CGFloat, _ lx: inout CGFloat?, _ ly: inout CGFloat?) {
        guard let v = visit else { return }; let t = v.t; to = .sit; slow = 0.05
        switch v.panel {
        case .switcher:
            lx = 0.15; ly = 0.75
            switch v.step {
            case .hop: to = t < 0.03 ? .crouch : t / v.T < 0.62 ? .tuck : .reach; slow = 0.018
            case .run: if skidding { to = .skid; look = .wide; slow = 0.03 } else { to = .run(gait, clamp(abs(speed) / 1800, 0.15, 1)); slow = 0.014 }
            case .bye: to = Int(t / 0.14) % 2 == 0 ? .swatUp : .swatDown; slow = 0.04; lx = 0.6; ly = 0
            case .dive: to = .pounce; slow = 0.03; look = .wide
            case .rise, .sink: slow = 0.03
            default: break
            }
        case .search:
            switch v.step {
            case .cheer: to = t < 0.3 ? .tuck : .reach; look = .happy; slow = 0.03
            case .comfort: to = t < 0.3 ? .sit : Pose.sit.with([.hdr: 0.24, .hdx: 11]); if t > 0.55, t < 1.7 { let up = Int((t - 0.55) / 0.2) % 2 == 0; to[.fnx] = 34; to[.fny] = up ? -44 : -27 }; look = t > 0.4 ? .happy : .normal; slow = 0.06; lx = 0; ly = 0.1
            default: lx = 0.5 + (v.age < 5 ? sin(v.age * 2.6) * 0.25 : 0); ly = 0.7   // 朝左下看：你输的字在那边
            }
        case .siri: to[.ear] = 0; lx = 0.25; ly = -0.95; if v.age < 0.8 { look = .wide }; if v.envy { ly = 0.2; to[.ear] = 0.8 }
        }
    }
}
