import AppKit
import HopCatCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let director = Director(), prefs = Prefs.shared
    private var item: NSStatusItem?, window: NSWindow?

    func applicationDidFinishLaunching(_ n: Notification) {
        if let id = Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) { NSApp.terminate(nil); return }   // 已经有一只了
        let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength); i.button?.image = AppIcon.menuBar; i.menu = NSMenu(); i.menu?.delegate = self; item = i
        prefs.onChange = { [weak self] in self?.director.settingsChanged() }
        director.start()
        guard !prefs.welcomed, Bundle.main.bundleIdentifier != nil else { return }
        prefs.welcomed = true; if LoginItem.placed { _ = LoginItem.set(true) }; openSettings()
    }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { openSettings(); return false }

    // MARK: 菜单
    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems(); let b = director.brain
        func add(_ t: String, _ on: Bool = false, to menu: NSMenu? = nil, run: (() -> Void)?) { let x = NSMenuItem(title: t, action: run == nil ? nil : #selector(Runner.fire), keyEquivalent: ""); if let run { let r = Runner(run); x.target = r; x.representedObject = r }; x.state = on ? .on : .off; (menu ?? m).addItem(x) }
        func sub(_ t: String, _ fill: (NSMenu) -> Void) { let s = NSMenu(); fill(s); let x = NSMenuItem(title: t, action: nil, keyEquivalent: ""); x.submenu = s; m.addItem(x) }
        add("\(b.breed.name) · \(b.temper.name)", run: nil); let why = NSMenuItem(title: "", action: nil, keyEquivalent: ""); why.attributedTitle = NSAttributedString(string: b.temper.why, attributes: [.font: NSFont.menuFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]); m.addItem(why)
        if !Permission.ok { m.addItem(.separator()); add("开启权限，让它落得更准、还能报信…") { Permission.ask() } }
        m.addItem(.separator())
        sub("品种") { s in for k in Breed.all { add(k.name, prefs.breed == k.id, to: s) { [prefs] in prefs.breed = k.id }; s.items.last?.image = AppIcon.head(k, 22) } }
        sub("脾气") { s in add("自动变化", prefs.temper.isEmpty, to: s) { [prefs] in prefs.temper = "" }; s.addItem(.separator()); for t in TemperID.allCases { add(Temper.of(t).name, prefs.temper == t.rawValue, to: s) { [prefs] in prefs.temper = t.rawValue } } }
        sub("个头") { s in for (n, v) in [("小", 36.0), ("中", 46), ("大", 58), ("特大", 72)] { add(n, prefs.size == v, to: s) { [prefs] in prefs.size = v } } }
        m.addItem(.separator())
        add("来消息时报信", prefs.reports) { [prefs] in prefs.reports.toggle() }
        add("放歌时荡秋千", prefs.swings) { [prefs] in prefs.swings.toggle() }
        add("开机自动启动", LoginItem.on) { [weak self] in if let e = LoginItem.set(!LoginItem.on) { self?.complain(e) } else if LoginItem.needsApproval { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!) } }
        m.addItem(.separator())
        add(prefs.away ? "叫它出来" : "让它先躲一会儿") { [prefs] in prefs.away.toggle() }
        add("设置…") { [weak self] in self?.openSettings() }
        add("项目主页") { NSWorkspace.shared.open(URL(string: "https://github.com/liubao-cn/HopCat")!) }
        add("退出跳坞猫") { NSApp.terminate(nil) }
    }
    private func complain(_ e: String) { let a = NSAlert(); a.messageText = "没能设置开机自动启动"; a.informativeText = LoginItem.placed ? e : "请先把跳坞猫拖到「应用程序」文件夹，再打开这一项。"; NSApp.activate(); a.runModal() }

    // MARK: 设置窗口
    func openSettings() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(director: director))); w.title = "跳坞猫"; w.styleMask = [.titled, .closable]; w.isReleasedWhenClosed = false; w.center(); window = w
        }
        NSApp.activate(); window?.makeKeyAndOrderFront(nil); window?.orderFrontRegardless()
    }
}

/// 菜单项点了就跑一段代码
final class Runner: NSObject { let run: () -> Void; init(_ r: @escaping () -> Void) { run = r }; @objc func fire() { run() } }
