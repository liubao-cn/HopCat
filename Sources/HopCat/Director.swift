import AppKit
import HopCatCore

/// 把程序坞、音乐、小猫和画面串起来。没动静时整个停掉，有事再醒。
final class Director: NSObject {
    let brain = Brain(), music = MusicWatcher()
    private let reader = DockReader(), guess = DockGuess(), stage = Stage(), swing = Stage(), roam = Stage()
    private var link: CADisplayLink?, last: CFTimeInterval = 0, sleptAt: CFTimeInterval?, nap: Timer?, heart: Timer?, sentry: Timer?, monitors: [Any] = []
    private var hoverEnded: CFTimeInterval = 0, spot: CGRect?, rate: Float = 0, launches: [String: DispatchWorkItem] = [:], blankSwing: DispatchWorkItem?
    private var trusted = false, iconsAsked = false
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
    }

    func settingsChanged() { Prefs.shared.apply(to: brain); let away = Prefs.shared.away; stage.show(!away); if away { brain.free = false; swing.show(false); roam.show(false); sleep() } else { poll(); wake() } }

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
        guard sleptAt != nil, !Prefs.shared.away else { return }
        let p = Displays.mouse, d = brain.dock, n = d.normal(p)
        if n > -4, n <= d.edge + 2 || (n < d.edge + 150 && abs(d.along(p) - brain.along) < 260) || spot?.contains(p) == true { wake() }
    }

    private func dock(_ p: CGPoint, calm: Bool) -> DockState { (trusted ? reader.state(near: p, calm: calm) : nil) ?? guess.state(near: p) }

    @objc private func frame(_ l: CADisplayLink) {
        let now = CACurrentMediaTime(), dt = min(max(now - last, 0.0005), 0.05), p = Displays.mouse; last = now
        let hovering = brain.hovered != nil; if hovering { hoverEnded = now }
        brain.update(dock(p, calm: now - hoverEnded > 0.4))
        brain.pointer = p; brain.pointerOnMusic = spot?.contains(p) == true; brain.step(CGFloat(dt)); draw()
        /* 跑跳时用屏幕的最高帧率，坐着、荡着用一般的，溜达和躲着眨眼用低的 */
        let want: Float = [.hop, .dash, .skid, .pat].contains(brain.mode) ? Float(NSScreen.main?.maximumFramesPerSecond ?? 60) : brain.mode == .hide || brain.napping ? 30 : brain.mode == .roam ? 36 : 48
        if want != rate { rate = want; l.preferredFrameRateRange = CAFrameRateRange(minimum: min(want, 30), maximum: max(want, 60), preferred: want) }
        if brain.canRest { sleep() }
    }
    private func draw() {
        let swinging = brain.mode == .swing, roaming = brain.outside, on = swinging ? swing : roaming ? roam : stage
        if roaming { roam.cover(brain.dock.screen); roam.show(true); roam.paint(brain) } else if roam.isShown { roam.show(false) }
        if swinging, let p = brain.swingPivot { blankSwing?.cancel(); blankSwing = nil; swing.cover(CGRect(x: p.x - 200, y: p.y - 40, width: 400, height: 320)); swing.show(true); swing.paint(brain) }
        else if !roaming { stage.cover(strip); stage.paint(brain); if swing.isShown, blankSwing == nil { swing.paint(brain); let w = DispatchWorkItem { [weak self] in self?.swing.show(false); self?.blankSwing = nil }; blankSwing = w; DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: w) } }
        for e in brain.takeEffects() { on.play(e, night: brain.night) }
        let seen = brain.takeVisits(); if !seen.isEmpty { Diary.add(seen) }
    }

    // MARK: 每两秒看一眼
    private func poll() {
        if DockReader.trusted != trusted { trusted.toggle(); reader.reload(); onState?(); wake() }
        if !trusted || !reader.ready { guess.reload() }
        if trusted, reader.changed() { reader.reload(); wake() }
        let h = Calendar.current.component(.hour, from: Date()); brain.night = h >= 23 || h < 6
        if trusted { brain.badges(reader.badges(), front: NSWorkspace.shared.frontmostApplication?.bundleURL?.path) }
        if music.nearby { music.refresh() }   // 「停了」的通知不一定会来，自己再看一眼
        if brain.headphones { findSpot() }
        let idle = Lookout.idle, minutes = Prefs.shared.roamAfter; brain.away = idle > 60
        let free = minutes > 0 && idle >= minutes * 60 && !Prefs.shared.away && !Lookout.busy
        if free { let l = Lookout.ledges(brain.dock); if l != brain.ledges { brain.ledges = l; wake() } }
        if free != brain.free { brain.free = free; watch(free); wake() }
        if !free { iconsAsked = false } else if !iconsAsked, !brain.dock.icons.isEmpty { iconsAsked = true; findMenuIcons() }   // 刚启动时还没认全屏幕，等认全了再找
        if !brain.queue.isEmpty || brain.headphones || free { let was = brain.holdOn; brain.holdOn = Displays.coveredByFullscreen(brain.dock.screen); if !brain.holdOn, was || !brain.queue.isEmpty { wake() } } else { brain.holdOn = false }
        onState?()
    }
    /// 小猫在外面的时候盯紧一点：你一动，它马上知道
    private func watch(_ on: Bool) { sentry?.invalidate(); sentry = on ? Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in if Lookout.idle < 1 { self?.caught() } } : nil }
    private func caught() { guard brain.free else { return }; brain.free = false; brain.away = false; watch(false); wake() }
    private func findMenuIcons() {
        let d = brain.dock; DispatchQueue.global(qos: .utility).async { let m = Lookout.menuIcons(on: d.screen, menuBar: d.menuBar); DispatchQueue.main.async { [weak self] in self?.brain.menuIcons = m } }
    }
    private func findSpot() { let d = brain.dock, r = music.menuBarSpot(on: d.screen, menuBar: d.menuBar); spot = r; brain.swingPivot = CGPoint(x: min(max(r.midX, d.screen.minX + 60), d.screen.maxX - 60), y: d.menuBar) }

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
        m.refresh(); print("正在放歌的软件: \(m.player?.bundleIdentifier ?? "没有")")
    }
}
