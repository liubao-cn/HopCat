import AppKit
import Combine
import HopCatCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let director = Director(), prefs = Prefs.shared
    private let menu = NSMenu()
    private var item: NSStatusItem?, window: NSWindow?, cabinet: NSWindow?, finding: AnyCancellable?, checking: Timer?, upgradedFrom: String?

    func applicationDidFinishLaunching(_ n: Notification) {
        let args = CommandLine.arguments, from = args.firstIndex(of: "--upgraded").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
        if from == nil, let id = Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current && !$0.isTerminated }) { NSApp.terminate(nil); return }   // 已经有一只了
        let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength); i.button?.image = AppIcon.menuBar; menu.delegate = self; i.button?.target = self; i.button?.action = #selector(pressed); i.button?.sendAction(on: [.leftMouseDown, .rightMouseDown]); item = i
        prefs.onChange = { [weak self] in self?.director.settingsChanged() }
        director.iconFrame = { [weak self] in self?.item?.button?.window?.frame }; director.onMenu = { [weak self] e, v in if let m = self?.menu { NSMenu.popUpContextMenu(m, with: e, for: v) } }
        director.start()
        /* 有新版时只在图标上点个小点，不弹窗 */
        finding = Updater.shared.$note.receive(on: DispatchQueue.main).sink { [weak self] n in self?.item?.button?.image = n == nil ? AppIcon.menuBar : AppIcon.menuBarDot }
        checking = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { _ in Updater.shared.checkIfDue() }; checking?.tolerance = 300; DispatchQueue.main.asyncAfter(deadline: .now() + 20) { Updater.shared.checkIfDue() }
        if let from { upgradedFrom = from; openSettings(); return }
        guard !prefs.welcomed, Bundle.main.bundleIdentifier != nil else { return }
        prefs.welcomed = true; if LoginItem.placed { _ = LoginItem.set(true) }; openSettings()
    }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { openSettings(); return false }

    // MARK: 菜单
    /// 按下小猫头：松手才开菜单；按着往外拖，拖出来的是逗猫棒
    @objc private func pressed() {
        guard NSApp.currentEvent?.type == .leftMouseDown, NSEvent.pressedMouseButtons & 1 == 1 else { return showMenu() }
        let from = NSEvent.mouseLocation; item?.button?.highlight(true)
        let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] t in
            guard let self else { return t.invalidate() }; let p = NSEvent.mouseLocation, out = hypot(p.x - from.x, p.y - from.y) > 9; guard out || NSEvent.pressedMouseButtons & 1 == 0 else { return }
            t.invalidate(); item?.button?.highlight(false); if out { director.takeWand(held: true) } else { showMenu() }
        }
        RunLoop.main.add(t, forMode: .common)
    }
    /// 菜单只在打开的时候挂上去，不然一按下就弹出来，没法拖。
    /// 要等按钮自己「等你松手」那一段结束了再开：在那里面开，松手的消息会被菜单吃掉，按钮就一直等下去，整只小猫都收不到鼠标
    private func showMenu() {
        RunLoop.main.perform(inModes: [.default]) { [weak self] in guard let self else { return }; item?.menu = menu; item?.button?.performClick(nil) }; CFRunLoopWakeUp(CFRunLoopGetMain())
    }
    func menuWillOpen(_ m: NSMenu) { if m === menu { director.menu(open: true) } }
    func menuDidClose(_ m: NSMenu) { if m === menu { director.menu(open: false); DispatchQueue.main.async { [weak self] in self?.item?.menu = nil } } }
    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems(); director.countKeys(); let b = director.brain
        func add(_ t: String, _ on: Bool = false, to menu: NSMenu? = nil, run: (() -> Void)?) { let x = NSMenuItem(title: t, action: run == nil ? nil : #selector(Runner.fire), keyEquivalent: ""); if let run { let r = Runner(run); x.target = r; x.representedObject = r }; x.state = on ? .on : .off; (menu ?? m).addItem(x) }
        func sub(_ t: String, _ fill: (NSMenu) -> Void) { let s = NSMenu(); fill(s); let x = NSMenuItem(title: t, action: nil, keyEquivalent: ""); x.submenu = s; m.addItem(x) }
        add("\(b.breed.name) · \(b.temper.name)", run: nil); let why = NSMenuItem(title: "", action: nil, keyEquivalent: ""); why.attributedTitle = NSAttributedString(string: b.temper.why, attributes: [.font: NSFont.menuFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]); m.addItem(why)
        for line in [prefs.roamAfter > 0 ? Diary.line : "", Diary.acts] where !line.isEmpty { let d = NSMenuItem(title: "", action: nil, keyEquivalent: ""); d.attributedTitle = NSAttributedString(string: line, attributes: [.font: NSFont.menuFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]); m.addItem(d) }
        if b.hungry { m.addItem(.separator()); add("喂它，它饿了") { [director] in director.perform(.eat) } }
        if b.nest != nil { m.addItem(.separator()); add("叫它搬回程序坞") { [director] in director.comeHome() } }
        if let n = Updater.shared.note { m.addItem(.separator()); add("升级到 \(n.version)…") { [weak self] in self?.openSettings(); Updater.shared.install() } }
        if !Permission.ok { m.addItem(.separator()); add("开启权限，让它落得更准、还能报信…") { Permission.ask() } }
        m.addItem(.separator())
        sub("品种") { s in for k in Breed.all { add(k.name, prefs.breed == k.id, to: s) { [prefs] in prefs.breed = k.id }; s.items.last?.image = AppIcon.head(k, 22) } }
        sub("脾气") { s in add("自动变化", prefs.temper.isEmpty, to: s) { [prefs] in prefs.temper = "" }; s.addItem(.separator()); for t in TemperID.allCases { add(Temper.of(t).name, prefs.temper == t.rawValue, to: s) { [prefs] in prefs.temper = t.rawValue } } }
        sub("个头") { s in for (n, v) in [("小", 36.0), ("中", 46), ("大", 58), ("特大", 72)] { add(n, prefs.size == v, to: s) { [prefs] in prefs.size = v } } }
        sub("换装") { s in
            add("过节才穿", prefs.outfit == "auto", to: s) { [prefs] in prefs.outfit = "auto" }; add("不穿", prefs.outfit == "none", to: s) { [prefs] in prefs.outfit = "none" }; s.addItem(.separator())
            for o in Outfit.allCases { add("\(o.name)（\(o.festival)）", prefs.outfit == o.rawValue, to: s) { [prefs] in prefs.outfit = o.rawValue } }
        }
        m.addItem(.separator())
        let g = director.gifts; add("收藏柜" + (g.fresh > 0 ? "（\(g.fresh) 件新的）" : g.items.isEmpty ? "" : "（\(g.items.count) 样）") + "…") { [weak self] in self?.openCabinet() }
        if !b.reducedMotion { add("逗猫棒（也可以按住小猫头往外拖）") { [director] in director.takeWand(held: false) } }
        sub("让它表演") { s in for a in Act.allCases { add(a.name, to: s) { [director] in director.perform(a) } } }
        sub("声音") { s in for w in Voice.When.allCases { add(w.name, prefs.voice == w.rawValue, to: s) { [prefs] in prefs.voice = w.rawValue } } }
        sub("没人时溜出来逛逛") { s in for (n, v) in [("不出来", 0.0), ("停手 1 分钟后", 1), ("停手 2 分钟后", 2), ("停手 5 分钟后", 5), ("停手 10 分钟后", 10)] { add(n, prefs.roamAfter == v, to: s) { [prefs] in prefs.roamAfter = v }; if v == 0 { s.addItem(.separator()) } } }
        sub("它平时做什么") { s in
            add("来消息时报信", prefs.reports, to: s) { [prefs] in prefs.reports.toggle() }; add("放歌时荡秋千", prefs.swings, to: s) { [prefs] in prefs.swings.toggle() }; add("按点吃饭、上厕所", prefs.daily, to: s) { [prefs] in prefs.daily.toggle() }
            add("切软件、搜索、叫 Siri 时来陪你", prefs.visits, to: s) { [prefs] in prefs.visits.toggle() }; add("每天迎接你，忙到很晚时陪你", prefs.company, to: s) { [prefs] in prefs.company.toggle() }
            add("趁你不在带小东西回来", prefs.gifts, to: s) { [prefs] in prefs.gifts.toggle() }; add("陪你打字", prefs.typing, to: s) { [prefs] in prefs.typing.toggle() }
        }
        add("开机自动启动", LoginItem.on) { [weak self] in if let e = LoginItem.set(!LoginItem.on) { self?.complain(e) } else if LoginItem.needsApproval { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!) } }
        m.addItem(.separator())
        add(prefs.away ? "叫它出来" : "让它先躲一会儿") { [prefs] in prefs.away.toggle() }
        add("设置…") { [weak self] in self?.openSettings() }
        add("检查更新…") { [weak self] in self?.openSettings(); Updater.shared.check() }
        add("项目主页") { NSWorkspace.shared.open(URL(string: "https://github.com/liubao-cn/HopCat")!) }
        add("退出跳坞猫") { NSApp.terminate(nil) }
    }
    private func complain(_ e: String) { let a = NSAlert(); a.messageText = "没能设置开机自动启动"; a.informativeText = LoginItem.placed ? e : "请先把跳坞猫拖到「应用程序」文件夹，再打开这一项。"; NSApp.activate(); a.runModal() }

    func openCabinet() {
        if cabinet == nil { let w = NSWindow(contentViewController: NSHostingController(rootView: CabinetView(director: director))); w.title = "收藏柜"; w.styleMask = [.titled, .closable]; w.isReleasedWhenClosed = false; w.center(); cabinet = w }
        NSApp.activate(); cabinet?.makeKeyAndOrderFront(nil); cabinet?.orderFrontRegardless()
    }

    // MARK: 设置窗口
    func openSettings() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(director: director, upgradedFrom: upgradedFrom))); w.title = "跳坞猫"; w.styleMask = [.titled, .closable]; w.isReleasedWhenClosed = false; w.center(); window = w
        }
        NSApp.activate(); window?.makeKeyAndOrderFront(nil); window?.orderFrontRegardless()
    }
}

/// 菜单项点了就跑一段代码
final class Runner: NSObject { let run: () -> Void; init(_ r: @escaping () -> Void) { run = r }; @objc func fire() { run() } }
