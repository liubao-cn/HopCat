import CoreGraphics

/// 你碰它时：点、戳、摸、在秋千上操作。
/// 规矩：路过随手一点不算，让你点到后面的东西；停在它身上片刻，才当你在逗它。
extension Brain {
    /// 摸它该摸哪：平时是头，打滚时是肚皮，荡秋千时是身子
    public var petSpot: CGPoint {
        if mode == .swing { return CGPoint(x: feet.x, y: feet.y - 44 * scale) }
        if mode == .life, life?.act == .roll { return CGPoint(x: feet.x, y: feet.y - 24 * scale) }
        return head
    }
    private var reach: CGFloat { parked ? 44 * scale + 4 : mode == .life ? 48 * scale + 6 : holdsBowl || holding != nil ? 42 * scale + 4 : 34 * scale + 4 }
    private func onIt(_ p: CGPoint) -> Bool {
        if mode == .swing { return swingOut > 0.9 && abs(p.x - feet.x) < 36 * scale + 4 && p.y > feet.y - 100 * scale && p.y < feet.y + 10 * scale }
        let c = petSpot; return hypot(p.x - c.x, p.y - c.y) < reach
    }

    /// 这一下该不该由它接住。空的话，点击照样穿过去
    public func spot(at p: CGPoint) -> Spot? {
        guard onIt(p) else { return nil }
        switch mode {
        case .hide: return peek < 0.6 || trip != nil || shy > 0 ? nil : holding != nil ? .gift : holdsBowl ? .bowl : linger > 0.35 ? .cat : nil
        case .swing: return summoned || linger > 0.35 ? .swing : nil
        case .life: return life?.act == .roll ? .cat : nil
        case .loose: return (parked || walled && peek > 0.6) && linger > 0.35 ? .cat : nil
        default: return nil
        }
    }

    /// 鼠标在它身上停了好一会儿：可以告诉你怎么拎它
    public var noticed: Bool { mode == .hide && linger > 0.9 && saidLeft == 0 && present == nil && !hungry }
    /// 按住能不能拎起来。秋千上的不行，那是遥控器
    public func canGrab(at p: CGPoint) -> Bool { spot(at: p).map { $0 != .swing } ?? false }

    public func tap(_ s: Spot) {
        switch s {
        case .bowl: feed()
        case .gift: put(opened: true)
        case .swing: squashV += 3
        case .cat:
            guard shy <= 0 else { return }
            pokes = pokes.filter { time - $0 < 3 } + [time]; quiet = 0; let cross = temperID == .sulk
            if pokes.count > 3 { pokes = []; cue(.hiss, true); feel(-0.35); happy = 0; pet = 0; shy = 5; return }   // 戳烦了
            cue(life != nil ? .happy : cross ? .sad : .hi, true); squashV += 4; if !cross { happy = max(happy, 0.7) }
        }
    }

    /// 你在秋千上操作了一下：说一声干了什么，多留一会儿等你
    public func remote(_ text: String, paused now: Bool? = nil) { said = text; saidLeft = 1.8; swingHold = 7; summoned = true; squashV += 3; if let now { paused = now } }
    public func say(_ text: String, _ seconds: CGFloat) { said = text; saidLeft = seconds }
    /// 它说的话：荡秋千时写在脚下，躲着时写在脸旁边，换猫时写在头顶
    var remark: (text: String, rect: CGRect, shown: CGFloat)? {
        guard saidLeft > 0 else { return nil }
        let w = max(40, measure(said) + 22), s = dock.screen, k = scale, h = head; var r: CGRect, on = clamp(saidLeft / 0.2, 0, 1)
        switch mode {
        case .swing: guard let p = swingPivot else { return nil }; r = CGRect(x: p.x - w / 2, y: p.y + swingRope + 14 * k + 8, width: w, height: 26); on *= clamp(swingOut, 0, 1); if !s.contains(p) { return (said, r, on) }
        case .hide: r = dock.side == .left ? CGRect(x: h.x + 40 * k + 8, y: h.y - 13, width: w, height: 26) : dock.side == .right ? CGRect(x: h.x - 40 * k - 8 - w, y: h.y - 13, width: w, height: 26) : CGRect(x: h.x - w / 2, y: h.y - 44 * k - 34, width: w, height: 26)
        case .meet, .life: r = CGRect(x: h.x - w / 2, y: h.y - 44 * k - 34, width: w, height: 26)
        case .visit:
            guard let v = visit else { return nil }; if atSiri { r = CGRect(x: hideout.side == .right ? h.x - 40 * k - 8 - w : h.x + 40 * k + 8, y: h.y - 13, width: w, height: 26); on *= clamp((peek - 0.6) / 0.3, 0, 1) } else { r = CGRect(x: h.x - w / 2, y: h.y - 44 * k - 34, width: w, height: 26) }
            r.origin.x = clamp(r.minX, v.screen.minX + 4, max(v.screen.minX + 4, v.screen.maxX - w - 4)); r.origin.y = clamp(r.minY, v.screen.minY + 4, v.screen.maxY - 30); return (said, r, on)
        default: return nil
        }
        r.origin.x = clamp(r.minX, s.minX + 4, max(s.minX + 4, s.maxX - w - 4)); r.origin.y = clamp(r.minY, s.minY + 4, s.maxY - 30); return (said, r, on)
    }
    /// 气泡的小尖角朝哪边
    public var bubbleTail: Side? { mode == .swing ? nil : atSiri ? hideout.side : [.meet, .life, .visit].contains(mode) ? .bottom : dock.side }

    // MARK: 礼物
    /// 叼着一件礼物探头
    public var holding: Gift? { mode == .hide && trip == nil && shy <= 0 && peek > 0.25 ? present?.gift : nil }
    /// 你回来了：缩回去把礼物叼上，再探出来。没人收也不催，一分多钟后自己放进柜子
    public func bring(_ g: Gift, from app: String) { guard present == nil else { return }; present = (g, app); presentLeft = 75; shy = max(shy, 0.9) }
    public func takeFinds() -> [Find] { defer { finds.removeAll() }; return finds }
    func put(opened: Bool) {
        guard let p = present else { return }; present = nil; finds.append(Find(gift: p.gift, app: p.app, opened: opened)); guard opened else { return }
        let h = head; effects.append(.gift(CGPoint(x: h.x, y: h.y + 20 * scale), p.gift)); for _ in 0..<2 { effects.append(.heart(CGPoint(x: h.x + random(-14, 14), y: h.y - 22 * scale))) }; happy = 2; feel(0.15); cue(.happy, true); say("从「\(p.app)」叼来的\(p.gift.name)", 3.4)
    }

    // MARK: 陪你打字
    /// 敲下去的那只砸在键盘上，另一只高高举着等下一下。停手一会儿，两只都放下
    private var pawGoal: (CGFloat, CGFloat) { let rest = tapGap < -0.5; return (rest || tapSide ? 0 : 1, rest || !tapSide ? 0 : 1) }
    /// 键盘没架出来，或者这一下已经敲完、正等着下一下：画面不动，可以先不画
    var deskStill: Bool { if tapLeft == 0 { return desk == 0 }; let (a, b) = pawGoal; return desk == 1 && hit == 0 && dueTaps == 0 && abs(paws.0 - a) < 0.012 && abs(paws.1 - b) < 0.012 }
    /// 两只爪子举过键盘多高，按坐着高 100 算
    var pawHeights: (CGFloat, CGFloat) { (paws.0 * TypeArt.raise, paws.1 * TypeArt.raise) }
    /// 头顶不够高，趴低一点
    var deskLow: Bool { mode == .loose && feet.y - 80 * scale < yard.menuBar }
    /// 小键盘底边正中在哪：住在窗口上就在脚下；在程序坞时从后面滑出来
    var deskPlace: CGPoint {
        if mode == .loose { return CGPoint(x: feet.x, y: feet.y + (deskLow ? 9 * scale : 0)) }   // 趴在标题栏里就往下挪一点，别让键盘挡住嘴
        let h = hideout, k = scale, e = h.side.point(in: h.screen, h.along, h.edge); return h.side == .bottom ? CGPoint(x: e.x, y: e.y + (1 - desk) * 24 * k) : CGPoint(x: e.x + h.side.out * (48 - (1 - desk) * 104) * k, y: e.y + 38 * k)
    }
    /// 打字时头在哪：从探头的地方挪过来
    var deskHead: CGPoint { let d = deskPlace, h = TypeArt.head(low: deskLow), to = CGPoint(x: d.x + h.x * scale, y: d.y + h.y * scale); guard mode == .hide else { return to }; let from = peekPlace(peek); return CGPoint(x: lerp(from.x, to.x, desk), y: lerp(from.y, to.y, desk)) }
    /// 你又敲了几下键盘。只知道次数，不知道是哪个键
    public func typed(_ n: Int) { guard n > 0, parked || mode == .hide && trip == nil && shy <= 0 && !hungry && present == nil else { return }; dueTaps = min(dueTaps + n, 3); tempo += CGFloat(min(n, 4)) / 0.6; tapLeft = 4 }
    private func tap(_ dt: CGFloat) {
        guard mode == .hide || parked else { dueTaps = 0; tapLeft = 0; tempo = 0; desk = 0; paws = (0, 0); hit = 0; return }
        tapLeft = max(0, tapLeft - dt); tapGap -= dt; hit = max(0, hit - dt / 0.12); tempo *= exp(-dt / 0.6)
        desk += ((tapLeft > 0 ? 1.02 : -0.02) - desk) * ease(dt, 0.07); desk = clamp(desk, 0, 1)
        if dueTaps > 0, tapGap <= 0, desk > 0.4 { dueTaps -= 1; tapGap = 0.05; tapSide.toggle(); hit = 1 }
        let (a, b) = pawGoal; paws.0 += (a - paws.0) * ease(dt, a < paws.0 ? 0.013 : 0.02); paws.1 += (b - paws.1) * ease(dt, b < paws.1 ? 0.013 : 0.02)
    }

    /// 每帧顺带照看的零碎：垫子收放、停留了多久、秋千还留不留
    func tend(_ dt: CGFloat) {
        comfortLeft = max(0, comfortLeft - dt); waiting = max(0, waiting - dt); calling = max(0, calling - dt); sliding = max(0, sliding - dt); tap(dt); swat = max(0, swat - dt)
        if var m = mat { m.shown = clamp(m.shown + (m.leaving ? -dt / 0.12 : dt / 0.16), 0, 1); mat = m.leaving && m.shown <= 0 ? nil : m }
        if hungry { if hungryFor < 1, hungryFor + dt >= 1 { cue(.hungry, false) }; hungryFor += dt }; saidLeft = max(0, saidLeft - dt); swingHold = max(0, swingHold - dt); if mode != .hide || !purring { bliss = max(0, bliss - dt) }
        let on = pointer.map(onIt) ?? false; linger = on ? linger + dt : 0
        if pointerOnMusic, headphones || paused, !menuOpen { summoned = true; swingHold = max(swingHold, 1.6) }
        if mode == .swing, on, spot(at: pointer!) != nil, linger < 25 { swingHold = max(swingHold, 1) }   // 你正停在它身上，别走；停太久当你忘了
        if mode != .swing, swingHold <= 0 { summoned = false }
    }
    /// 是你在秋千上按的暂停，还能叫它下来接着放
    public var isPaused: Bool { paused }
    public func forgetPause() { paused = false }
}
