import AppKit
import HopCatCore

/// 把程序坞、音乐、小猫和画面串起来。没动静时整个停掉，有事再醒。
final class Director: NSObject {
    let brain = Brain(), music = MusicWatcher()
    private let reader = DockReader(), guess = DockGuess(), stage = Stage(), swing = Stage(), roam = Stage()
    private var link: CADisplayLink?, last: CFTimeInterval = 0, sleptAt: CFTimeInterval?, nap: Timer?, heart: Timer?, sentry: Timer?, monitors: [Any] = []
    private var hoverEnded: CFTimeInterval = 0, spot: CGRect?, rate: Float = 0, launches: [String: DispatchWorkItem] = [:], blankSwing: DispatchWorkItem?
    private var trusted = false, iconsAsked = false, onStage = true, wasSwinging = false
    private let voice = Voice(), hand = Hand()
    private var routine = Routine(saved: UserDefaults.standard.data(forKey: "routine")), pausedAt = Date.distantPast
    /// 菜单栏上小猫头图标的位置，秋千挂在它下面；右键点小猫时弹出它的菜单
    var iconFrame: (() -> CGRect?)?, onMenu: ((NSEvent, NSView) -> Void)?
    var onState: (() -> Void)?

    func start() {
        brain.pace = 0.12; brain.measure = { ceil(NSAttributedString(string: $0, attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .medium)]).size().width) }
        brain.reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        Prefs.shared.apply(to: brain); poll(); brain.update(dock(Displays.mouse, calm: true)); stage.cover(strip); stage.show(true)
        link = stage.view.displayLink(target: self, selector: #selector(frame(_:))); link?.add(to: .main, forMode: .common); last = CACurrentMediaTime()
        heart = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.poll() }; heart?.tolerance = 0.5
        let moved: (NSEvent) -> Void = { [weak self] e in e.type == .leftMouseDown ? self?.clicked() : self?.mouseMoved() }, kinds: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown]
        monitors = [NSEvent.addGlobalMonitorForEvents(matching: kinds, handler: moved), NSEvent.addLocalMonitorForEvents(matching: kinds) { moved($0); return $0 }].compactMap { $0 }
        let hub = NSWorkspace.shared.notificationCenter
        hub.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] n in self?.opened(n) }
        hub.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.brain.reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didWakeNotification] { hub.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.poll(); self?.wake() } }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in self?.reader.reload(); self?.poll(); self?.wake() }
        music.onChange = { [weak self] on in guard let self else { return }; findSpot(); brain.playing(on); poll(); wake() }
        music.onSong = { [weak self] in self?.findSpot(); self?.brain.songChanged(); self?.wake() }
        music.start()
        hand.onTap = { [weak self] n in self?.tapped(n) }; hand.onScroll = { [weak self] d in self?.scrolled(d) }; hand.onMenu = { [weak self] e in if let v = e.window?.contentView { self?.onMenu?(e, v) } }
    }

    func settingsChanged() { Prefs.shared.apply(to: brain); let away = Prefs.shared.away; stage.show(!away); if away { brain.free = false; hand.follow(nil); voice.purr(false, breed: brain.breed.id); swing.show(false); roam.show(false); sleep() } else { poll(); wake() } }

    // MARK: 醒着和睡着
    private var strip: CGRect {
        let d = brain.dock, s = d.screen, deep = d.edge + 330
        switch d.side { case .bottom: return CGRect(x: s.minX, y: s.maxY - deep, width: s.width, height: deep); case .left: return CGRect(x: s.minX, y: s.minY, width: deep, height: s.height); case .right: return CGRect(x: s.maxX - deep, y: s.minY, width: deep, height: s.height) }
    }
    private func sleep() { guard sleptAt == nil else { return }; link?.isPaused = true; sleptAt = CACurrentMediaTime(); nap?.invalidate(); guard !Prefs.shared.away else { return }; nap = Timer.scheduledTimer(withTimeInterval: Double(brain.napTime), repeats: false) { [weak self] _ in self?.wake() } }
    func wake() {
        guard !Prefs.shared.away, let since = sleptAt else { return }
        nap?.invalidate(); sleptAt = nil; let now = CACurrentMediaTime(); brain.rest(CGFloat(now - since)); last = now; link?.isPaused = false
    }
    private func mouseMoved() {
        if brain.free { caught() }
        guard sleptAt != nil, !Prefs.shared.away else { return }; if hand.isOut { return wake() }
        let p = Displays.mouse, d = brain.dock, n = d.normal(p)
        if n > -4, n <= d.edge + 2 || (n < d.edge + 150 && abs(d.along(p) - brain.along) < 260) || spot?.contains(p) == true { wake() }
    }

    private func dock(_ p: CGPoint, calm: Bool) -> DockState { (trusted ? reader.state(near: p, calm: calm) : nil) ?? guess.state(near: p) }

    @objc private func frame(_ l: CADisplayLink) {
        let now = CACurrentMediaTime(), dt = min(max(now - last, 0.0005), 0.05), p = Displays.mouse; last = now
        let hovering = brain.hovered != nil; if hovering { hoverEnded = now }
        brain.update(dock(p, calm: now - hoverEnded > 0.4))
        brain.pointer = p; brain.pointerOnMusic = spot?.contains(p) == true; brain.step(CGFloat(dt)); draw()
        if (brain.mode == .swing) != wasSwinging { wasSwinging.toggle(); let k = "swingHints", n = UserDefaults.standard.integer(forKey: k); if wasSwinging, trusted, n < 3 { UserDefaults.standard.set(n + 1, forKey: k); brain.say("点我暂停 · 双击下一首 · 滚动调音量", 6) } }   // 头几次告诉你怎么用
        let on = brain.spot(at: p); hand.scrolls = on == .swing; hand.follow(on == nil ? nil : p); voice.purr(brain.purring, breed: brain.breed.id); for s in brain.takeCues() { voice.play(s, breed: brain.breed.id) }
        /* 跑跳时用屏幕的最高帧率，坐着、荡着用一般的，溜达和躲着眨眼用低的 */
        let want: Float = [.hop, .dash, .skid, .pat].contains(brain.mode) || brain.racing ? Float(NSScreen.main?.maximumFramesPerSecond ?? 60) : brain.mode == .hide || brain.napping ? 30 : brain.mode == .roam ? 36 : 48
        if want != rate { rate = want; l.preferredFrameRateRange = CAFrameRateRange(minimum: min(want, 30), maximum: max(want, 60), preferred: want) }
        if brain.canRest { sleep() }
    }
    private func draw() {
        let swinging = brain.mode == .swing, roaming = brain.outside, on = swinging ? swing : roaming ? roam : stage
        if swinging || roaming { if onStage { onStage = false; stage.wipe() } } else { onStage = true }
        if roaming { roam.cover(brain.dock.screen); roam.show(true); roam.paint(brain) } else if roam.isShown { roam.show(false) }
        if swinging, let p = brain.swingPivot { blankSwing?.cancel(); blankSwing = nil; swing.cover(CGRect(x: p.x - 200, y: p.y - 40, width: 400, height: 320)); swing.show(true); swing.paint(brain) }
        else if !roaming { stage.cover(strip); stage.paint(brain); if swing.isShown, blankSwing == nil { swing.paint(brain); let w = DispatchWorkItem { [weak self] in self?.swing.show(false); self?.blankSwing = nil }; blankSwing = w; DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: w) } }
        for e in brain.takeEffects() { on.play(e, night: brain.night) }
        let seen = brain.takeVisits(); if !seen.isEmpty { Diary.add(seen) }
        for d in brain.takeDeeds() { Diary.did(d); switch d { case .ate: routine.ate(Date()); case .peed: routine.relieved(.pee); case .pooped: routine.relieved(.poop); default: continue }; UserDefaults.standard.set(routine.saved, forKey: "routine") }
    }

    // MARK: 每两秒看一眼
    private func poll() {
        if DockReader.trusted != trusted { trusted.toggle(); reader.reload(); onState?(); wake() }
        if !trusted || !reader.ready { guess.reload() }
        if trusted, reader.changed() { reader.reload(); wake() }
        let h = Calendar.current.component(.hour, from: Date()); brain.night = h >= 23 || h < 6
        if trusted { brain.badges(reader.badges(), front: NSWorkspace.shared.frontmostApplication?.bundleURL?.path) }
        if music.nearby { music.refresh() }   // 「停了」的通知不一定会来，自己再看一眼
        if brain.isPaused, Date().timeIntervalSince(pausedAt) > 1800 { brain.forgetPause() }
        if brain.headphones || brain.isPaused { findSpot() }
        look()
        let idle = Lookout.idle, minutes = Prefs.shared.roamAfter; brain.away = idle > 60
        let free = minutes > 0 && idle >= minutes * 60 && !Prefs.shared.away && !Lookout.busy
        if free { let l = Lookout.ledges(brain.dock); if l != brain.ledges { brain.ledges = l; wake() } }
        if free != brain.free { brain.free = free; watch(free); wake() }
        if !free { iconsAsked = false } else if !iconsAsked, !brain.dock.icons.isEmpty { iconsAsked = true; findMenuIcons() }   // 刚启动时还没认全屏幕，等认全了再找
        if !brain.queue.isEmpty || brain.headphones || free { let was = brain.holdOn; brain.holdOn = Displays.coveredByFullscreen(brain.dock.screen); if !brain.holdOn, was || !brain.queue.isEmpty { wake() } } else { brain.holdOn = false }
        onState?()
    }
    /// 看看是不是到饭点了、该上厕所了
    private func look() {
        guard Prefs.shared.daily else { if brain.hungry { brain.hungry = false; wake() }; brain.need = nil; return }
        let was = routine.saved, s = routine.look(Date()); if s.hungry != brain.hungry { brain.hungry = s.hungry; wake() }; if s.need != brain.need { brain.need = s.need; wake() }; if s.ateAlone { Diary.did(.ate(fed: false)) }; if routine.saved != was { UserDefaults.standard.set(routine.saved, forKey: "routine") }
    }

    // MARK: 你碰它
    private func tapped(_ clicks: Int) {
        guard let s = brain.spot(at: Displays.mouse) else { return }; brain.tap(s)
        if s == .swing {   // 点一下暂停或接着放，双击下一首
            if !Remote.press(clicks > 1 ? .next : .play) { brain.remote("要先在设置里开权限") } else if clicks > 1 { brain.remote("下一首", paused: false) } else { let stop = !brain.isPaused; pausedAt = Date(); brain.remote(stop ? "暂停" : "接着放", paused: stop) }
        }
        wake()
    }
    private func scrolled(_ d: CGFloat) { brain.remote(Remote.volume(by: Float(d)).map { "音量 \(Int(($0 * 100).rounded()))%" } ?? "这个设备调不了音量"); wake() }
    func perform(_ a: Act) { if Prefs.shared.away { Prefs.shared.away = false }; brain.perform(a); wake() }
    func menu(open: Bool) { brain.menuOpen = open; wake() }

    /// 小猫在外面的时候盯紧一点：你一动，它马上知道
    private func watch(_ on: Bool) { sentry?.invalidate(); sentry = on ? Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in if Lookout.idle < 1 { self?.caught() } } : nil }
    private func caught() { guard brain.free else { return }; brain.free = false; brain.away = false; watch(false); wake() }
    private func findMenuIcons() {
        let d = brain.dock; DispatchQueue.global(qos: .utility).async { let m = Lookout.menuIcons(on: d.screen, menuBar: d.menuBar); DispatchQueue.main.async { [weak self] in self?.brain.menuIcons = m } }
    }
    /// 秋千挂在小猫头图标下面。图标被别的软件收起来了就不荡
    private func findSpot() {
        guard let f = iconFrame?().map(Displays.flip) else { spot = nil; brain.swingPivot = nil; return }
        let c = CGPoint(x: f.midX, y: f.midY), s = Displays.screen(at: c); guard s.frame.contains(c) else { spot = nil; brain.swingPivot = nil; return }
        spot = CGRect(x: f.minX, y: s.frame.minY, width: f.width, height: max(f.maxY, s.menuBar) - s.frame.minY); brain.swingPivot = CGPoint(x: min(max(f.midX, s.frame.minX + 60), s.frame.maxX - 60), y: s.menuBar)
    }

    // MARK: 点了程序坞
    private func clicked() {
        guard let j = brain.hovered else { return }; let id = brain.dock.icons[j].id; brain.click(); wake()
        guard trusted, !reader.isRunning(id) else { return }
        brain.launching.insert(id); let w = DispatchWorkItem { [weak self] in self?.brain.launching.remove(id); self?.launches[id] = nil }; launches[id]?.cancel(); launches[id] = w; DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: w)
    }
    private func opened(_ n: Notification) {
        guard let id = (n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleURL?.path, launches[id] != nil else { return }
        launches.removeValue(forKey: id)?.cancel(); brain.opened(id); wake()
    }
}

/// 出问题时用来看情况：HopCat --diagnose
enum Diagnose {
    static func run() {
        let r = DockReader(), m = MusicWatcher(), p = Displays.mouse
        print("版本: \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "开发版")  系统: \(ProcessInfo.processInfo.operatingSystemVersionString)")
        print("读图标位置的权限: \(DockReader.trusted ? "有" : "没有")  开机自动启动: \(LoginItem.on ? "开" : LoginItem.needsApproval ? "等你在系统设置里允许" : "关")")
        r.reload(); if let d = r.state(near: p, calm: true) { print("程序坞: \(d.side.rawValue)  厚度 \(d.edge)  一格 \(d.cell)  图标 \(d.icons.count) 个  范围 \(Int(d.icons.first!.along))…\(Int(d.icons.last!.along))  菜单栏底边 \(d.menuBar)  带红点的 \(r.badges().count) 个") }
        let g = DockGuess(); g.reload(); let e = g.state(near: p); print("没权限时的估计: \(e.side.rawValue)  厚度 \(e.edge)  一格 \(e.cell)  图标 \(e.icons.count) 个  范围 \(Int(e.icons.first?.along ?? 0))…\(Int(e.icons.last?.along ?? 0))")
        if let d = r.state(near: p, calm: true) { let l = Lookout.ledges(d); print("窗口 \(Lookout.windows().count) 个，边上能站的地方 \(l.count) 处（\(l.filter(\.inside).count) 处要压低身子）  停手 \(Int(Lookout.idle)) 秒  \(Lookout.busy ? "在开会或看视频" : "没在开会看视频")") }
        if let d = r.state(near: p, calm: true) { print("状态栏里够得着的图标 \(Lookout.menuIcons(on: d.screen, menuBar: d.menuBar).count) 个") }
        print("声音 \(Voice.count) 条  \(Diary.acts.isEmpty ? "今天还没干什么" : Diary.acts)")
        m.refresh(); print("正在放歌的软件: \(m.player?.bundleIdentifier ?? "没有")")
    }
}
