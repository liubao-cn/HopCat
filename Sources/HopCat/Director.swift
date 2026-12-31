import AppKit
import Carbon
import HopCatCore

/// 把程序坞、音乐、小猫和画面串起来。没动静时整个停掉，有事再醒。
final class Director: NSObject {
    let brain = Brain(), music = MusicWatcher()
    private let reader = DockReader(), guess = DockGuess(), stage = Stage(), swing = Stage(), roam = Stage(), aside = Stage(above: true)
    private var link: CADisplayLink?, last: CFTimeInterval = 0, sleptAt: CFTimeInterval?, nap: Timer?, heart: Timer?, sentry: Timer?, monitors: [Any] = []
    private var approach = Approach(), good: (state: DockState, at: CFTimeInterval)?, hoverEnded: CFTimeInterval = 0, spot: CGRect?, rate: Float = 0, launches: [String: DispatchWorkItem] = [:], blankSwing: DispatchWorkItem?
    private var trusted = false, iconsAsked = false, onStage = true, wasSwinging = false, petted = false
    private let voice = Voice(), hand = Hand(), panels = Panels()
    private var company = Company(saved: UserDefaults.standard.data(forKey: "companyState")), companySaved = Date.distantPast, blankAside: DispatchWorkItem?
    private var shelf = Shelf(saved: UserDefaults.standard.data(forKey: "shelf")), haul: [String] = [], savedNest: Nest?, seatWatch: Timer?
    private var typist: Timer?, keyEar: Any?, heard = 0, keys: UInt32 = 0, keyed = 0, wandHeld = false, wandAt = CGPoint.zero, wandWatch: Timer?, dressed = ("", Outfit?.none)
    private var routine = Routine(saved: UserDefaults.standard.data(forKey: "routine")), pausedAt = Date.distantPast
    /// 菜单栏上小猫头图标的位置，秋千挂在它下面；右键点小猫时弹出它的菜单
    var iconFrame: (() -> CGRect?)?, onMenu: ((NSEvent, NSView) -> Void)?
    var onState: (() -> Void)?

    func start() {
        brain.pace = 0.12; brain.measure = { ceil(NSAttributedString(string: $0, attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .medium)]).size().width) }
        brain.reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        Prefs.shared.apply(to: brain, first: true); if let d = UserDefaults.standard.data(forKey: "nest"), let n = try? JSONDecoder().decode(Nest.self, from: d) { savedNest = n; brain.move(to: n) }; poll(); brain.update(dock(Displays.mouse, calm: true)); stage.cover(strip); stage.show(true)
        link = stage.view.displayLink(target: self, selector: #selector(frame(_:))); link?.add(to: .main, forMode: .common); last = CACurrentMediaTime()
        heart = .always(2) { [weak self] in self?.poll() }; heart?.tolerance = 0.5
        let moved: (NSEvent) -> Void = { [weak self] e in if e.type == .leftMouseDown { self?.clicked() } else { self?.mouseMoved() } }, kinds: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown]
        monitors = [NSEvent.addGlobalMonitorForEvents(matching: kinds, handler: moved), NSEvent.addLocalMonitorForEvents(matching: kinds) { moved($0); return $0 }].compactMap { $0 }
        let hub = NSWorkspace.shared.notificationCenter
        hub.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] n in self?.opened(n) }
        hub.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.brain.reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didWakeNotification] { hub.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in if name == NSWorkspace.activeSpaceDidChangeNotification { self?.brain.spaceChanged() }; self?.poll(); self?.wake() } }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in self?.reader.reload(); self?.poll(); if self?.brain.nest != nil { self?.survey() }; self?.wake() }
        /* 住在某个软件的窗口上时，你切到它、切走它，都马上看一眼 */
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification, NSWorkspace.didTerminateApplicationNotification] { hub.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in guard let self, brain.nest != nil else { return }; survey(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.survey() } } }
        music.onChange = { [weak self] on in guard let self else { return }; findSpot(); brain.playing(on); poll(); wake() }
        music.onSong = { [weak self] in self?.findSpot(); self?.brain.songChanged(); self?.wake() }
        listen(); music.start(); panels.onChange = { [weak self] p, screen, bar, picked in self?.panel(p, screen, bar, picked) }; panels.keep(Prefs.shared.visits)
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.dock.prefchanged"), object: nil, queue: .main) { [weak self] _ in self?.poll(); self?.wake() }   // 你改了程序坞的设置
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { self?.meetYou() } }
        hand.onTap = { [weak self] n in self?.tapped(n) }; hand.onGrab = { [weak self] in self?.lift() }; hand.onScroll = { [weak self] d in self?.scrolled(d) }; hand.onMenu = { [weak self] e in if let v = e.window?.contentView { self?.onMenu?(e, v) } }
    }

    func settingsChanged() { Prefs.shared.apply(to: brain); listen(); dress(); panels.keep(Prefs.shared.visits && !Prefs.shared.away); let away = Prefs.shared.away; stage.show(!away); if away { brain.free = false; if brain.wand { putWand() }; hand.follow(nil); voice.purr(false, breed: brain.breed.id); swing.show(false); roam.show(false); aside.show(false); sleep() } else { poll(); wake() } }

    // MARK: 醒着和睡着
    private var strip: CGRect {
        let d = brain.dock, s = d.screen, deep = max(d.edge, d.full) + 330   // 自动隐藏的程序坞滑来滑去时，画布别跟着变
        switch d.side { case .bottom: return CGRect(x: s.minX, y: s.maxY - deep, width: s.width, height: deep); case .left: return CGRect(x: s.minX, y: s.minY, width: deep, height: s.height); case .right: return CGRect(x: s.maxX - deep, y: s.minY, width: deep, height: s.height) }
    }
    private func sleep() { guard sleptAt == nil else { return }; link?.isPaused = true; sleptAt = CACurrentMediaTime(); nap?.invalidate(); guard !Prefs.shared.away else { return }; nap = .always(Double(brain.napTime), repeats: false) { [weak self] in self?.wake() } }
    func wake() {
        guard !Prefs.shared.away, let since = sleptAt else { return }
        nap?.invalidate(); sleptAt = nil; let now = CACurrentMediaTime(); brain.rest(CGFloat(now - since)); last = now; link?.isPaused = false
    }
    private func mouseMoved() {
        if brain.free { caught() }
        guard sleptAt != nil, !Prefs.shared.away else { return }; if hand.isOut { return wake() }
        let p = Displays.mouse, d = brain.dock, n = d.normal(p), coming = d.autohide && approach.feed(n, at: CACurrentMediaTime())
        if brain.mode == .loose {   // 住在别处：你凑近了，或者正拖着它坐的窗口
            if hypot(p.x - brain.head.x, p.y - brain.head.y) < 180 || spot?.contains(p) == true { wake() } else if NSEvent.pressedMouseButtons & 1 == 1, let id = brain.seat, let f = Lookout.frame(of: id), f != brain.seatBox { wake() }
            return
        }
        if coming || n > -4 && (n <= d.edge + 2 || (!d.autohide || d.edge > 0 || brain.peek > 0) && n < d.edge + 150 && abs(d.along(p) - brain.along) < 260) || spot?.contains(p) == true { wake(); if coming { brain.expect(p) } }
    }

    /// 程序坞这会儿的样子。有时一下子读不到（正在增减图标），先用刚才的；好几秒都读不到才靠估
    private func dock(_ p: CGPoint, calm: Bool) -> DockState {
        if trusted { let now = CACurrentMediaTime(); if let s = reader.state(near: p, calm: calm) { good = (s, now); return s }; if let g = good, now - g.at < 4 { return g.state } }
        return guess.state(near: p)
    }

    @objc private func frame(_ l: CADisplayLink) {
        let now = CACurrentMediaTime(), dt = min(max(now - last, 0.0005), 0.05), p = Displays.mouse; last = now
        let hovering = brain.hovered != nil; if hovering { hoverEnded = now }
        brain.update(dock(p, calm: now - hoverEnded > 0.4))
        if brain.dock.autohide, approach.feed(brain.dock.normal(p), at: now) { brain.expect(p) }
        hold(p); brain.pointer = p; brain.pointerOnMusic = spot?.contains(p) == true; brain.step(CGFloat(dt)); draw()
        if (brain.mode == .swing) != wasSwinging { wasSwinging.toggle(); let k = "swingHints", n = UserDefaults.standard.integer(forKey: k); if wasSwinging, trusted, n < 3 { UserDefaults.standard.set(n + 1, forKey: k); brain.say("点我暂停 · 双击下一首 · 滚动调音量", 6) } }   // 头几次告诉你怎么用
        if brain.noticed { let k = "liftHints", n = UserDefaults.standard.integer(forKey: k); if n < 2 { UserDefaults.standard.set(n + 1, forKey: k); brain.say("按住我，能拎到别处去", 3.2) } }   // 头两次告诉你能拎
        let on = brain.spot(at: p); hand.scrolls = on == .swing; hand.follow(on == nil && !brain.isHeld && !(brain.wand && !wandHeld) ? nil : p); if brain.purring, !petted { touched() }; petted = brain.purring; let hush = panels.siriOpen; voice.purr(brain.purring && !hush, breed: brain.breed.id); for s in brain.takeCues() where !hush { voice.play(s, breed: brain.breed.id) }
        /* 跑跳时用屏幕的最高帧率，坐着、荡着用一般的，溜达和躲着眨眼用低的 */
        let want: Float = [.hop, .dash, .skid, .pat].contains(brain.mode) || brain.racing || brain.isHeld || brain.windy || brain.playing || brain.dashing || brain.gliding ? Float(NSScreen.main?.maximumFramesPerSecond ?? 60) : brain.typing ? 48 : brain.mode == .hide || brain.napping ? 30 : brain.mode == .roam ? 36 : 48
        if want != rate { rate = want; l.preferredFrameRateRange = CAFrameRateRange(minimum: min(want, 30), maximum: max(want, 60), preferred: want) }
        if brain.canRest { sleep() }
    }
    private func draw() {
        let aid = brain.visiting, swinging = brain.mode == .swing, roaming = !aid && (brain.outside || brain.wand), on = aid || aside.isShown && blankAside == nil ? aside : swinging ? swing : roaming ? roam : stage
        if aid || swinging || roaming { if onStage { onStage = false; stage.wipe() } } else { onStage = true }
        if aid { blankAside?.cancel(); blankAside = nil; aside.cover(brain.field); aside.show(true); aside.paint(brain) }
        else if aside.isShown, blankAside == nil { aside.wipe(); let w = DispatchWorkItem { [weak self] in self?.aside.show(false); self?.blankAside = nil }; blankAside = w; DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: w) }   // 走的时候扬起的灰还没落完，等一会儿再收
        if roaming { roam.cover(brain.wand ? brain.yard.screen : brain.field); roam.show(true); roam.paint(brain) } else if roam.isShown { roam.show(false) }
        if swinging, let p = brain.swingPivot { blankSwing?.cancel(); blankSwing = nil; swing.cover(CGRect(x: p.x - 200, y: p.y - 40, width: 400, height: 320)); swing.show(true); swing.paint(brain) }
        else if aid { if swing.isShown { swing.show(false) } }
        else if !roaming { stage.cover(strip); stage.paint(brain); if swing.isShown, blankSwing == nil { swing.paint(brain); let w = DispatchWorkItem { [weak self] in self?.swing.show(false); self?.blankSwing = nil }; blankSwing = w; DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: w) } }
        for e in brain.takeEffects() { on.play(e, night: brain.night) }
        let seen = brain.takeVisits(); if !seen.isEmpty { Diary.add(seen); haul += seen }
        for f in brain.takeFinds() { shelf.add(f.gift, from: f.app, Date(), opened: f.opened); keepShelf() }
        if brain.nest != savedNest { savedNest = brain.nest; UserDefaults.standard.set(savedNest.flatMap { try? JSONEncoder().encode($0) }, forKey: "nest"); survey() }
        if (brain.seat != nil) != (seatWatch != nil) { seatWatch?.invalidate(); seatWatch = nil; if brain.seat != nil { let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.survey() }; t.tolerance = 0.1; RunLoop.main.add(t, forMode: .common); seatWatch = t } }
        for d in brain.takeDeeds() { Diary.did(d); switch d { case .ate: routine.ate(Date()); case .peed: routine.relieved(.pee); case .pooped: routine.relieved(.poop); default: continue }; UserDefaults.standard.set(routine.saved, forKey: "routine") }
    }

    // MARK: 每两秒看一眼
    private func poll() {
        if sleptAt != nil, brain.mode != .loose, case let n = brain.dock.normal(Displays.mouse), n > -4, n <= brain.dock.edge { wake() }   // 万一漏了鼠标移动的消息：你正停在程序坞上，它却还歇着
        if DockReader.trusted != trusted { trusted.toggle(); reader.reload(); listen(); onState?(); wake() }
        if !trusted || !reader.ready { guess.reload() }
        reader.look(); if trusted { if reader.changed() { reader.reload(); wake() } else if reader.moved { wake() } }   // 歇着的时候程序坞变了大小：醒来挪一下位置
        let h = Calendar.current.component(.hour, from: Date()); brain.night = h >= 23 || h < 6
        if trusted { brain.badges(reader.badges(), front: NSWorkspace.shared.frontmostApplication?.bundleURL?.path) }
        if music.nearby { music.refresh() }   // 「停了」的通知不一定会来，自己再看一眼
        if brain.isPaused, Date().timeIntervalSince(pausedAt) > 1800 { brain.forgetPause() }
        if brain.headphones || brain.isPaused { findSpot() }
        panels.keep(Prefs.shared.visits && !Prefs.shared.away); meetYou(); checkEar(); look(); dress(); if brain.nest != nil, brain.seat == nil { survey() }; if keyed >= 300 { countKeys() }
        let idle = Lookout.idle, minutes = Prefs.shared.roamAfter; brain.away = idle > 60
        let free = minutes > 0 && idle >= minutes * 60 && !Prefs.shared.away && !Lookout.busy
        if free { let l = Lookout.ledges(brain.dock); if l != brain.ledges { brain.ledges = l; wake() } }
        if free != brain.free { brain.free = free; watch(free); if !free, idle < 5 { back() }; wake() }
        if !free { iconsAsked = false } else if !iconsAsked, !brain.dock.icons.isEmpty { iconsAsked = true; findMenuIcons() }   // 刚启动时还没认全屏幕，等认全了再找
        if !brain.queue.isEmpty || brain.headphones || free { let was = brain.holdOn; brain.holdOn = Displays.coveredByFullscreen(brain.dock.screen); if !brain.holdOn, was || !brain.queue.isEmpty { wake() } } else { brain.holdOn = false }
        onState?()
    }
    /// 看看是不是到饭点了、该上厕所了
    private func look() {
        guard Prefs.shared.daily else { if brain.hungry { brain.hungry = false; wake() }; brain.need = nil; return }
        let was = routine.saved, s = routine.look(Date()); if s.hungry != brain.hungry { brain.hungry = s.hungry; wake() }; if s.need != brain.need { brain.need = s.need; wake() }; if s.ateAlone { Diary.did(.ate(fed: false)) }; if routine.saved != was { UserDefaults.standard.set(routine.saved, forKey: "routine") }
    }

    // MARK: 你切换软件、搜索、叫 Siri；迎接你、陪着你
    private func panel(_ p: Panel?, _ screen: CGRect, _ bar: CGFloat, _ picked: Bool) {
        if p != nil, !brain.visiting {   // 刚弹出来
            guard !Prefs.shared.away, !Lookout.meeting else { return }   // 开会时可能在共享屏幕，不凑热闹
            if case .siri = p { envy() }
        }
        wake(); brain.show(p, screen: screen, menuBar: bar, picked: picked)   // 先醒过来补上歇着的时间，再告诉它，不然会算进「你找了多久」
    }
    /// 好久没理它了，你却找 Siri：吃醋。三小时里最多一回，摸一下就好
    private func envy() {
        let d = UserDefaults.standard, now = Date().timeIntervalSince1970, touched = d.double(forKey: "touched"), last = d.double(forKey: "envied")
        brain.envious = touched > 0 && now - touched > 4 * 3600 && now - last > 3 * 3600; if brain.envious { d.set(now, forKey: "envied") }
    }
    private func touched() { UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "touched") }
    /// 今天第一次见到你、你走开很久又回来、夜里还在忙：出来打个招呼，或者陪一会儿
    private func meetYou() {
        guard Prefs.shared.company, !Prefs.shared.away, !Lookout.locked else { return }
        let now = Date(), m = company.tick(now, idle: Lookout.idle, busy: Lookout.busy || Displays.coveredByFullscreen(brain.dock.screen))
        if m != nil || now.timeIntervalSince(companySaved) > 60 { companySaved = now; UserDefaults.standard.set(company.saved, forKey: "companyState") }
        switch m { case .morning, .back: brain.greeting = Company.hello(m!, now); perform(.hello); case .night: perform(.blanket); case nil: break }
    }

    // MARK: 过节、打字、礼物
    private func dress() {
        let now = Date(), k = "\(Prefs.shared.outfit) \(Calendar.current.ordinality(of: .day, in: .era, for: now) ?? 0)"; guard k != dressed.0 else { return }
        dressed = (k, Prefs.shared.outfit == "auto" ? Outfit.on(now) : Outfit(rawValue: Prefs.shared.outfit)); brain.outfit = dressed.1; wake()
    }
    /// 陪你打字。系统的按键计数器半秒才更新一次，跟不上手，所以收「有键按下」的通知：只当成敲了一下，不看是哪个键，也不记内容。
    /// 没开就不收；输密码时系统本来就不会通知。没有辅助功能权限时收不到，就按计数器匀着拍
    private func listen(again: Bool = false) {
        if again, let e = keyEar { NSEvent.removeMonitor(e); keyEar = nil }
        let live = Prefs.shared.typing && trusted; if live != (keyEar != nil) { keys = Lookout.keys; heard = 0; if let e = keyEar { NSEvent.removeMonitor(e); keyEar = nil } else { keyEar = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] e in self?.heard += 1; if !e.isARepeat { self?.keyDown() } } } }
        let guessing = Prefs.shared.typing && !trusted; guard guessing != (typist != nil) else { return }; typist?.invalidate(); typist = nil; guard guessing else { return }
        keys = Lookout.keys; let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }; let n = Lookout.keys, more = Int(n &- keys); keys = n; guard more > 0, more < 200 else { return }
            for k in 0..<min(more, 8) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 * Double(k) / Double(min(more, 8))) { self.keyDown() } }
        }
        t.tolerance = 0.02; RunLoop.main.add(t, forMode: .common); typist = t
    }
    /// 每两秒对一次账：你明明在敲键，却一个通知都没收到，就重新接上。正在输密码的不算，那是系统故意不说
    private func checkEar() { guard keyEar != nil else { return }; let n = Lookout.keys, more = Int(n &- keys), got = heard; keys = n; heard = 0; if got == 0, more > 2, more < 1000, !IsSecureEventInputEnabled() { listen(again: true) } }
    private func keyDown() { guard Prefs.shared.typing, !Prefs.shared.away else { return }; keyed += 1; wake(); brain.typed(1) }
    /// 你回来了：从它刚才逛过的软件里挑一件小东西带给你
    private func back() {
        let seen = Array(Set(haul)).sorted(), now = Date(); haul = []; guard Prefs.shared.gifts, !Prefs.shared.away, !seen.isEmpty, shelf.ready(now), !Lookout.busy, !Displays.coveredByFullscreen(brain.dock.screen) else { return }
        if let g = shelf.pick(seen.map { ($0, Lookout.kind(of: $0, icons: brain.dock.icons)) }, now, seed: .random(in: 0...UInt64.max), outfit: Outfit.on(now)) { brain.bring(g.gift, from: g.app) }
    }
    var gifts: Shelf { shelf }
    func seenGifts() { shelf.seen(); keepShelf() }
    private func keepShelf() { UserDefaults.standard.set(shelf.saved, forKey: "shelf"); onState?() }

    // MARK: 拎起来、逗猫棒
    /// 看看小猫离开程序坞时那块屏幕上，哪儿能站
    private func survey(_ near: CGPoint? = nil) { let y = Lookout.yard(brain.dock, nest: brain.nest, near: near ?? (brain.isHeld ? Displays.mouse : brain.wand ? wandAt : nil)); if y != brain.yard { brain.yard = y; wake() } }
    private func lift() { UserDefaults.standard.set(9, forKey: "liftHints"); let p = Displays.mouse; survey(p); brain.pointer = p; brain.grab(); touched(); wake() }
    /// 每一帧：手松开了没有，脚下的窗口挪了没有
    private func hold(_ p: CGPoint) {
        if brain.isHeld { let off = NSEvent.pressedMouseButtons & 1 == 0; if off || !brain.yard.screen.contains(p) { survey(p) }; if off { brain.drop() } }
        if brain.wand, wandHeld, NSEvent.pressedMouseButtons & 1 == 0 { putWand() }
        if let id = brain.seat, let f = Lookout.frame(of: id) { brain.ride(f) }
    }
    /// 拿出逗猫棒。`held` 是你正按着小猫头往外拖，松手就收；从菜单里拿的，点一下鼠标收起来
    func takeWand(held: Bool) {
        guard !brain.reducedMotion else { return }; if Prefs.shared.away { Prefs.shared.away = false }
        wandHeld = held; wandAt = Displays.mouse; survey(wandAt); brain.wand = true; wandWatch?.invalidate(); let end = Date().addingTimeInterval(180), t = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in if Date() > end { self?.putWand() } else { self?.survey() } }; RunLoop.main.add(t, forMode: .common); wandWatch = t; wake()
    }
    private func putWand() { wandWatch?.invalidate(); wandWatch = nil; brain.wand = false; hand.follow(nil); wake() }
    func comeHome() { brain.move(to: nil); wake() }

    // MARK: 你碰它
    private func tapped(_ clicks: Int) {
        if brain.wand { return putWand() }
        guard let s = brain.spot(at: Displays.mouse) else { return }; brain.tap(s); touched()
        if s == .swing {   // 点一下暂停或接着放，双击下一首
            if !Remote.press(clicks > 1 ? .next : .play) { brain.remote("要先在设置里开权限") } else if clicks > 1 { brain.remote("下一首", paused: false) } else { let stop = !brain.isPaused; pausedAt = Date(); brain.remote(stop ? "暂停" : "接着放", paused: stop) }
        }
        wake()
    }
    private func scrolled(_ d: CGFloat) { brain.remote(Remote.volume(by: Float(d)).map { "音量 \(Int(($0 * 100).rounded()))%" } ?? "这个设备调不了音量"); wake() }
    func perform(_ a: Act) { if Prefs.shared.away { Prefs.shared.away = false }; brain.perform(a); wake() }
    func menu(open: Bool) { brain.menuOpen = open; wake() }
    /// 敲键盘的次数攒一攒再记，打开菜单时也记一次
    func countKeys() { if keyed > 0 { Diary.typed(keyed); keyed = 0 } }

    /// 小猫在外面的时候盯紧一点：你一动，它马上知道
    private func watch(_ on: Bool) { sentry?.invalidate(); sentry = on ? .always(0.2) { [weak self] in if Lookout.idle < 1 { self?.caught() } } : nil }
    private func caught() { guard brain.free else { return }; brain.free = false; brain.away = false; watch(false); back(); wake() }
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
        if brain.wand { if !wandHeld { putWand() }; return }; brain.makeWay(for: Displays.mouse)
        guard let j = brain.hovered else { return }; let id = brain.dock.icons[j].id; brain.click(); wake()
        guard trusted, !reader.isRunning(id) else { return }
        brain.launching.insert(id); let w = DispatchWorkItem { [weak self] in self?.brain.launching.remove(id); self?.launches[id] = nil }; launches[id]?.cancel(); launches[id] = w; DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: w)
    }
    private func opened(_ n: Notification) {
        guard let id = (n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleURL?.path, launches[id] != nil else { return }
        launches.removeValue(forKey: id)?.cancel(); brain.opened(id); wake()
    }
}

extension Timer {
    /// 菜单开着、正拖着东西的时候也照样走的定时器
    static func always(_ seconds: Double, repeats: Bool = true, _ run: @escaping () -> Void) -> Timer { let t = Timer(timeInterval: seconds, repeats: repeats) { _ in run() }; RunLoop.main.add(t, forMode: .common); return t }
}

/// 出问题时用来看情况：HopCat --diagnose
enum Diagnose {
    static func run() {
        let r = DockReader(), m = MusicWatcher(), p = Displays.mouse
        print("版本: \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "开发版")  系统: \(ProcessInfo.processInfo.operatingSystemVersionString)")
        print("读图标位置的权限: \(DockReader.trusted ? "有" : "没有")  开机自动启动: \(LoginItem.on ? "开" : LoginItem.needsApproval ? "等你在系统设置里允许" : "关")")
        r.reload(); if let d = r.state(near: p, calm: true) { print("程序坞: \(d.side.rawValue)\(d.autohide ? "（自动隐藏，全出来时厚 \(d.full)）" : "")  厚度 \(d.edge)  一格 \(d.cell)  图标 \(d.icons.count) 个  范围 \(Int(d.icons.first!.along))…\(Int(d.icons.last!.along))  菜单栏底边 \(d.menuBar)  带红点的 \(r.badges().count) 个") }
        let g = DockGuess(); g.reload(); let e = g.state(near: p); print("没权限时的估计: \(e.side.rawValue)  厚度 \(e.edge)  一格 \(e.cell)  图标 \(e.icons.count) 个  范围 \(Int(e.icons.first?.along ?? 0))…\(Int(e.icons.last?.along ?? 0))")
        if let d = r.state(near: p, calm: true) { let l = Lookout.ledges(d); print("窗口 \(Lookout.windows().count) 个，边上能站的地方 \(l.count) 处（\(l.filter(\.inside).count) 处要压低身子）  停手 \(Int(Lookout.idle)) 秒  \(Lookout.busy ? "在开会或看视频" : "没在开会看视频")") }
        if let d = r.state(near: p, calm: true) { print("状态栏里够得着的图标 \(Lookout.menuIcons(on: d.screen, menuBar: d.menuBar).count) 个") }
        print("陪你打字: \(UserDefaults.standard.bool(forKey: "typing") ? "开" : "关")  收得到按键通知: \(CGPreflightListenEventAccess() ? "能" : "不能")")
        print("面板: \(Panels.found)  锁屏: \(Lookout.locked ? "是" : "否")")
        print("声音 \(Voice.count) 条  \(Diary.acts.isEmpty ? "今天还没干什么" : Diary.acts)")
        let s = Shelf(saved: UserDefaults.standard.data(forKey: "shelf")); print("收藏柜 \(s.items.count) 样 \(s.total) 件  住在 \(UserDefaults.standard.data(forKey: "nest").flatMap { String(data: $0, encoding: .utf8) } ?? "程序坞")  今天穿 \(Outfit.on(Date())?.name ?? "平常的")")
        m.refresh(); print("正在放歌的软件: \(m.player?.bundleIdentifier ?? "没有")")
    }
}
