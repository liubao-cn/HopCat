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
    private var reach: CGFloat { mode == .life ? 48 * scale + 6 : holdsBowl ? 42 * scale + 4 : 34 * scale + 4 }
    private func onIt(_ p: CGPoint) -> Bool {
        if mode == .swing { return swingOut > 0.9 && abs(p.x - feet.x) < 36 * scale + 4 && p.y > feet.y - 100 * scale && p.y < feet.y + 10 * scale }
        let c = petSpot; return hypot(p.x - c.x, p.y - c.y) < reach
    }

    /// 这一下该不该由它接住。空的话，点击照样穿过去
    public func spot(at p: CGPoint) -> Spot? {
        guard onIt(p) else { return nil }
        switch mode {
        case .hide: return peek < 0.6 || trip != nil || shy > 0 ? nil : holdsBowl ? .bowl : linger > 0.35 ? .cat : nil
        case .swing: return summoned || linger > 0.35 ? .swing : nil
        case .life: return life?.act == .roll ? .cat : nil
        default: return nil
        }
    }

    public func tap(_ s: Spot) {
        switch s {
        case .bowl: feed()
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
    /// 秋千旁边的字
    var remark: (text: String, rect: CGRect, shown: CGFloat)? {
        guard mode == .swing, saidLeft > 0, let p = swingPivot else { return nil }
        let w = max(40, measure(said) + 22), s = dock.screen, x = s.contains(p) ? clamp(p.x - w / 2, s.minX + 4, max(s.minX + 4, s.maxX - w - 4)) : p.x - w / 2; return (said, CGRect(x: x, y: p.y + swingRope + 14 * scale + 8, width: w, height: 26), clamp(saidLeft / 0.2, 0, 1) * clamp(swingOut, 0, 1))
    }

    /// 每帧顺带照看的零碎：垫子收放、停留了多久、秋千还留不留
    func tend(_ dt: CGFloat) {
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
