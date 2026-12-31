import AppKit
import CoreAudio
import HopCatCore
import IOKit.pwr_mgt

/// 放哨：看你是不是停手了、是不是在开会看视频，好让小猫决定能不能溜出来。
/// 只知道你停手了多久，不知道你按了什么、点了哪里。
enum Lookout {
    static var idle: Double {
        let any = CGEventType(rawValue: ~0)!; return [CGEventSourceStateID.hidSystemState, .combinedSessionState].map { CGEventSource.secondsSinceLastEventType($0, eventType: any) }.min() ?? 0
    }
    /// 有软件不让屏幕变暗（放视频、开会、演示），或者有软件在用麦克风
    static var busy: Bool {
        var d: Unmanaged<CFDictionary>?
        if IOPMCopyAssertionsStatus(&d) == kIOReturnSuccess, let s = d?.takeRetainedValue() as? [String: Int], (s[kIOPMAssertPreventUserIdleDisplaySleep] ?? 0) + (s[kIOPMAssertionTypeNoDisplaySleep] ?? 0) > 0 { return true }
        return meeting
    }
    /// 有软件在用麦克风。Siri 自己听你说话不算，它不是普通软件
    static var meeting: Bool { MusicWatcher.processes().contains { MusicWatcher.number($0, kAudioProcessPropertyIsRunningInput) == 1 && MusicWatcher.number($0, kAudioProcessPropertyPID).flatMap { NSRunningApplication(processIdentifier: $0) } != nil } }
    static var locked: Bool { (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false }
    /// 屏幕上的窗口，从前到后。只取位置和软件名，不读标题和内容
    static func windows() -> [WindowBox] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { w in
            guard w[kCGWindowLayer as String] as? Int == 0, w[kCGWindowAlpha as String] as? Double ?? 1 > 0.1, let id = w[kCGWindowNumber as String] as? Int, let b = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b) else { return nil }
            return WindowBox(id: id, app: w[kCGWindowOwnerName as String] as? String ?? "", frame: r)
        }
    }
    /// 只问一个窗口这会儿在哪，很快，拖窗口时每一帧都能问
    static func frame(of id: Int) -> CGRect? {
        var ids = [UnsafeRawPointer(bitPattern: UInt(id))]; guard let one = ids.withUnsafeMutableBufferPointer({ CFArrayCreate(nil, $0.baseAddress, 1, nil) }), let w = (CGWindowListCreateDescriptionFromArray(one) as? [[String: Any]])?.first, w[kCGWindowIsOnscreen as String] as? Bool == true, let b = w[kCGWindowBounds as String] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: b)
    }
    /// 小猫离开程序坞时在哪块屏幕活动、能站哪儿。`near` 是你手里拎着它的位置；不给就看它住在哪
    static func yard(_ d: DockState, nest: Nest?, near: CGPoint?) -> Yard {
        let all = windows(); var at = near
        if at == nil { switch nest { case .window(let app, _): at = all.first { $0.app == app && $0.frame.width >= 160 }.map { CGPoint(x: $0.frame.midX, y: $0.frame.minY + 4) }; case .floor(let id, _), .wall(let id, _, _): at = Displays.frame(of: id).map { CGPoint(x: $0.midX, y: $0.midY) }; case nil: break } }
        let s = Displays.screen(at: at ?? CGPoint(x: d.screen.midX, y: d.screen.midY)); return Yard(id: Displays.id(of: s.frame), screen: s.frame, menuBar: s.menuBar, windows: all, keepOut: s.frame == d.screen ? keepOut(d) : .zero)
    }
    private static func keepOut(_ d: DockState) -> CGRect {
        guard d.visible || d.autohide else { return .zero }; let s = d.screen, e = max(d.edge, d.full) + 34   // 自动隐藏的也让开，免得它滑出来盖住小猫
        return d.side == .left ? CGRect(x: s.minX, y: s.minY, width: e, height: s.height) : d.side == .right ? CGRect(x: s.maxX - e, y: s.minY, width: e, height: s.height) : CGRect(x: s.minX, y: s.maxY - e, width: s.width, height: e)
    }
    /// 你一共敲过多少下键盘。系统半秒才更新一次，没有权限时才靠它
    static var keys: UInt32 { CGEventSource.counterForEventType(.hidSystemState, eventType: .keyDown) }
    /// 软件自己在安装包里写的类别，用来决定从它那儿带回什么
    static func kind(of app: String, icons: [DockIcon]) -> String? {
        let url = NSWorkspace.shared.runningApplications.first { $0.localizedName == app }?.bundleURL ?? icons.first { $0.name == app && $0.id.hasSuffix(".app") }.map { URL(fileURLWithPath: $0.id) }
        return url.flatMap { Bundle(url: $0) }?.infoDictionary?["LSApplicationCategoryType"] as? String
    }
    /// 状态栏里都有哪些软件的图标。只读位置和软件名；一个个问要点时间，别在主线程上调
    static func menuIcons(on screen: CGRect, menuBar: CGFloat) -> [MenuIcon] {
        guard AXIsProcessTrusted() else { return [] }
        func value(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil }
        return NSWorkspace.shared.runningApplications.flatMap { a -> [MenuIcon] in
            guard a != .current, let full = a.localizedName, let id = a.bundleIdentifier, !id.hasPrefix("com.apple.") else { return [] }
            let e = AXUIElementCreateApplication(a.processIdentifier); AXUIElementSetMessagingTimeout(e, 0.2)
            guard let bar = value(e, "AXExtrasMenuBar"), CFGetTypeID(bar) == AXUIElementGetTypeID(), let kids = value(bar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement] else { return [] }
            return kids.compactMap { k in
                var p = CGPoint.zero, s = CGSize.zero; guard let x = value(k, kAXPositionAttribute), let y = value(k, kAXSizeAttribute), AXValueGetValue(x as! AXValue, .cgPoint, &p), AXValueGetValue(y as! AXValue, .cgSize, &s), s.width > 4, p.y < menuBar, screen.contains(CGPoint(x: p.x + s.width / 2, y: p.y + s.height / 2)) else { return nil }
                /* 有的图标归一个后台小程序管，名字带个 Service、Helper 之类的尾巴 */
                return MenuIcon(x: p.x + s.width / 2, app: full.replacingOccurrences(of: " (Service|Helper|Agent)$", with: "", options: .regularExpression))
            }
        }
    }
    static func ledges(_ d: DockState) -> [Ledge] {
        Ledges.find(windows(), screen: d.screen, menuBar: d.menuBar, keepOut: keepOut(d))
    }
}

/// 今天的足迹：去过哪些软件的窗口、吃了几顿、干了什么。只存在本机，第二天清零
enum Diary {
    private static let store = UserDefaults.standard
    private static var today: String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date()) }
    static var places: [String] { store.string(forKey: "diaryDay") == today ? store.stringArray(forKey: "diaryPlaces") ?? [] : [] }
    private static func open() { if store.string(forKey: "diaryDay") != today { store.set(today, forKey: "diaryDay"); store.removeObject(forKey: "diaryPlaces"); store.removeObject(forKey: "diaryDeeds") } }
    static func add(_ names: [String]) { open(); var p = places; for n in names where !p.contains(n) { p.append(n) }; store.set(p, forKey: "diaryPlaces") }
    static func did(_ d: Deed) {
        open(); var c = deeds; let k: String; switch d { case .ate(let fed): k = fed ? "你喂了" : "自己吃了"; case .rolled: k = "打滚"; case .tantrum: k = "撒泼"; case .peed: k = "嘘嘘"; case .pooped: k = "埋屎"; case .raced: k = "跑酷" }
        c[k, default: 0] += 1; store.set(c, forKey: "diaryDeeds")
    }
    private static var deeds: [String: Int] { store.string(forKey: "diaryDay") == today ? store.dictionary(forKey: "diaryDeeds") as? [String: Int] ?? [:] : [:] }
    /// 比如「你喂了 1 顿、埋屎 1 次、跑酷 2 次」
    static var acts: String { let c = deeds; return (["你喂了", "自己吃了", "撒泼", "嘘嘘", "埋屎", "跑酷", "打滚"].compactMap { k in c[k].map { "\(k) \($0) \(k.hasSuffix("了") ? "顿" : "次")" } } + (c["敲键盘"].map { ["陪你敲了 \($0) 下键盘"] } ?? [])).joined(separator: "、") }
    static func typed(_ n: Int) { open(); var c = deeds; c["敲键盘", default: 0] += n; store.set(c, forKey: "diaryDeeds") }
    static var line: String { let p = places; return p.isEmpty ? "今天还没溜出去过" : "今天逛过：" + p.prefix(6).joined(separator: "、") + (p.count > 6 ? " 等 \(p.count) 个软件" : "") }
}
