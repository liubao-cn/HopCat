import AppKit
import ApplicationServices
import CoreAudio
import HopCatCore

/// 盯着系统弹出来的三样东西：切换软件的那一排、聚焦搜索、Siri。
/// 平时等系统来通知，不轮询；弹出来以后才勤看几眼，关掉就停。
/// 只读它们在哪、选中第几个；不读软件名，不读你搜了什么，也不听你说了什么。
final class Panels {
    static let switcherKind = "AXProcessSwitcherList"
    /// 面板、在哪块屏幕、菜单栏底边、关掉时你是不是选了东西
    var onChange: ((Panel?, CGRect, CGFloat, Bool) -> Void)?

    private enum Kind: CaseIterable { case dock, search, siri }
    private struct Ear { let app: NSRunningApplication, root: AXUIElement, observer: AXObserver, tag: Tag }
    /// 贴在通知上的名签，好知道是哪一个来的动静。Siri 的光球归「通知中心」管，按进程认会认错
    private final class Tag { unowned let owner: Panels; let kind: Kind; init(_ o: Panels, _ k: Kind) { owner = o; kind = k } }
    private var ears: [Kind: Ear] = [:], open: Kind?, shown: Panel?, watch: Timer?, looks = 0
    private var list: AXUIElement?, box = CGRect.zero, slots: [Slot] = []
    private var row: AXUIElement?, margin: (left: CGFloat, right: CGFloat, top: CGFloat, height: CGFloat)?
    private var orb: AXUIElement?, orbAt: CGPoint?
    private var closing: DispatchWorkItem?, front: pid_t = 0, switched = Date.distantPast, launched = Date.distantPast

    init() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.3)   // 别人卡住时，别跟着它一起卡
        let hub = NSWorkspace.shared.notificationCenter
        hub.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in guard let self, let a = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }; if open == nil { front = a.processIdentifier } else if a.processIdentifier != front { switched = Date() } }
        hub.addObserver(forName: NSWorkspace.willLaunchApplicationNotification, object: nil, queue: .main) { [weak self] _ in self?.launched = Date() }
    }

    // MARK: 接上、断开
    /// 每两秒看一眼：没开这个功能就全断开；系统的程序重启过就重新接上
    func keep(_ on: Bool) {
        guard on, AXIsProcessTrusted() else { if !ears.isEmpty { for k in Kind.allCases { drop(k) }; close(false) }; return }
        for k in Kind.allCases { if let e = ears[k], e.app.isTerminated { drop(k); if open == k { close(false) } }; if ears[k] == nil { attach(k) } }
    }
    private func attach(_ k: Kind) {
        /* 聚焦搜索在 macOS 27 上归「Siri AI」管，再早归 Spotlight */
        let ids: [String], news: [String]
        switch k {
        case .dock: ids = ["com.apple.dock"]; news = [kAXCreatedNotification, kAXSelectedChildrenChangedNotification]
        case .search: ids = ["com.apple.campo", "com.apple.Spotlight"]; news = [kAXWindowCreatedNotification, kAXFocusedWindowChangedNotification, kAXWindowResizedNotification, kAXWindowMovedNotification]
        case .siri: ids = ["com.apple.SiriNCService"]; news = [kAXWindowCreatedNotification]
        }
        guard let app = ids.lazy.compactMap({ NSRunningApplication.runningApplications(withBundleIdentifier: $0).first }).first else { return }
        var o: AXObserver?; let call: AXObserverCallback = { _, e, _, me in guard let me else { return }; let t = Unmanaged<Tag>.fromOpaque(me).takeUnretainedValue(); t.owner.heard(t.kind, e) }, tag = Tag(self, k)
        guard AXObserverCreate(app.processIdentifier, call, &o) == .success, let o else { return }
        let root = AXUIElementCreateApplication(app.processIdentifier); AXUIElementSetMessagingTimeout(root, 0.25); var ok = false
        for n in news where AXObserverAddNotification(o, root, n as CFString, Unmanaged.passUnretained(tag).toOpaque()) == .success { ok = true }
        guard ok else { return }; CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(o), .commonModes); ears[k] = Ear(app: app, root: root, observer: o, tag: tag)
    }
    private func drop(_ k: Kind) { if let e = ears.removeValue(forKey: k) { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(e.observer), .commonModes) } }
    /// 系统说有动静：看看是哪一个。先收掉上一个，再记下这一个，不然会把刚记下的又忘了
    private func heard(_ k: Kind, _ e: AXUIElement) {
        if k == .dock, text(e, kAXSubroleAttribute) != Self.switcherKind { return }   // 程序坞里别的动静不管
        if open != k {
            if open != nil { close(false) }; open = k; looks = 0; shown = nil
            let t = Timer(timeInterval: k == .dock ? 1.0 / 40 : 0.1, repeats: true) { [weak self] _ in self?.look() }; RunLoop.main.add(t, forMode: .common); watch = t
        }
        if k == .siri { orb = e; orbAt = nil } else if k == .dock, list == nil || !CFEqual(list, e) { list = e; slots = [] }
        closing?.cancel(); closing = nil; look()
    }

    // MARK: 弹出来以后
    private func look() {
        guard let k = open, closing == nil else { return }; looks += 1; let now = k == .dock ? switcher() : k == .search ? search() : siri()
        guard let now else { if shown != nil || looks > (k == .dock ? 20 : 25) { leave(k) }; return }   // 刚弹出来时可能还没摆好，等一等
        guard now != shown else { return }; shown = now; let s = Displays.screen(at: center(now)); onChange?(now, s.frame, s.menuBar, false)
    }
    private func center(_ p: Panel) -> CGPoint { switch p { case .switcher(let b, _, _), .search(let b), .siri(let b, _, _): CGPoint(x: b.midX, y: b.midY) } }
    private func leave(_ k: Kind) {
        guard shown != nil else { return close(false) }
        switch k {
        case .dock: close(!holding || CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseDown) < 0.4)   // ⌘ 松开了，或者直接点了图标：选好了
        case .siri: close(false)
        case .search:   // 打开软件要一小会儿，等等看
            let since = Date().addingTimeInterval(-0.6), w = DispatchWorkItem { [weak self] in guard let self else { return }; closing = nil; close(max(switched, launched) > since) }; closing = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: w)
        }
    }
    /// ⌘ 还按着吗。远程控制这类软件发来的鼠标事件会把其中一份状态弄乱，所以两份都看
    private var holding: Bool { [CGEventSourceStateID.combinedSessionState, .hidSystemState].contains { CGEventSource.flagsState($0).contains(.maskCommand) } }
    private func close(_ picked: Bool) {
        watch?.invalidate(); watch = nil; closing?.cancel(); closing = nil; let was = shown; open = nil; shown = nil; list = nil; slots = []; row = nil; orb = nil; front = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? front
        if was != nil { onChange?(nil, .zero, 0, picked) }
    }
    /// 出问题时用来看情况：三样东西各找到没有
    static var found: String { [("切换栏", ["com.apple.dock"]), ("搜索", ["com.apple.campo", "com.apple.Spotlight"]), ("Siri", ["com.apple.SiriNCService"])].map { n, ids in "\(n) \(ids.first { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty } ?? "没找到")" }.joined(separator: "  ") }
    /// 正叫着 Siri：这时候小猫一声都不能出
    var siriOpen: Bool { open == .siri }

    // MARK: 读位置
    private func value(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil }
    private func text(_ e: AXUIElement, _ k: String) -> String { value(e, k) as? String ?? "" }
    private func kids(_ e: AXUIElement) -> [AXUIElement] { value(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
    private func frame(_ e: AXUIElement) -> CGRect? {
        var p = CGPoint.zero, s = CGSize.zero; guard let a = value(e, kAXPositionAttribute), let b = value(e, kAXSizeAttribute), CFGetTypeID(a) == AXValueGetTypeID(), CFGetTypeID(b) == AXValueGetTypeID(), AXValueGetValue(a as! AXValue, .cgPoint, &p), AXValueGetValue(b as! AXValue, .cgSize, &s) else { return nil }
        return CGRect(origin: p, size: s)
    }
    private func switcher() -> Panel? {
        guard let list, let picked = (value(list, kAXSelectedChildrenAttribute) as? [AXUIElement])?.first else { return nil }
        let k = kids(list); guard let i = k.firstIndex(where: { CFEqual($0, picked) }) else { return nil }
        if k.count != slots.count || looks % 10 == 0 { guard let b = frame(list), b.width > 100 else { return nil }; box = b; slots = k.map { Slot(id: Int(bitPattern: CFHash($0)), x: frame($0)?.midX ?? 0) } }
        return .switcher(box: box, slots: slots, chosen: i)
    }
    private func windows(_ k: Kind) -> [AXUIElement] { ears[k].flatMap { value($0.root, kAXWindowsAttribute) as? [AXUIElement] } ?? [] }
    /// 搜索框。面板会随着你输字变大变小，可输入的那一行一直不动，所以认那一行，再往两边补上图标的位置
    private func search() -> Panel? {
        guard looks % 2 == 0 || onScreen, let w = windows(.search).first(where: { text($0, kAXSubroleAttribute) == "AXSystemDialog" }) else { row = nil; return nil }
        if row == nil || frame(row!) == nil { row = line(in: w, 0) }
        guard let row, let r = frame(row), r.width > 200, r.height > 20, r.height < 110 else { return nil }
        if let f = frame(w), f.height < 110, f.width < r.width + 240 { margin = (r.minX - f.minX, f.maxX - r.maxX, r.minY - f.minY, f.height) }   // 还没展开时，整个窗口就是搜索框
        let m = margin ?? (62, 20, 0, r.height); return .search(bar: CGRect(x: r.minX - m.left, y: r.minY - m.top, width: r.width + m.left + m.right, height: m.height))
    }
    /// 面板真的还在屏幕上吗。有的面板收起来以后，辅助功能里还留着它
    private var onScreen: Bool {
        guard let pid = ears[.search]?.app.processIdentifier, let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return false }
        return all.contains { $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int ?? 0 > 0 && $0[kCGWindowAlpha as String] as? Double ?? 1 > 0.05 }
    }
    /// 找到能输字的那一行：包着输入框的那一格；没有包着的就用输入框自己
    private func line(in e: AXUIElement, _ depth: Int, _ wrap: AXUIElement? = nil) -> AXUIElement? {
        guard depth < 9 else { return nil }; let role = text(e, kAXRoleAttribute); if role == kAXTextFieldRole || role == kAXTextAreaRole { return wrap ?? e }
        for k in kids(e) { if let r = line(in: k, depth + 1, role == kAXScrollAreaRole ? e : nil) { return r } }; return nil
    }
    /// Siri 的光球：窗口里的第一个按钮，四周有一圈留白。下面要是弹出了回答的卡片，也得让开
    private func siri() -> Panel? {
        guard let orb, let f = frame(orb), f.width > 60 else { return nil }
        if let p = orbAt { if hypot(f.minX - p.x, f.minY - p.y) > 200 { return nil } } else { orbAt = f.origin }   // 收起来时窗口会先挪走
        let area = kids(orb).first { text($0, kAXRoleAttribute) == kAXListRole } ?? orb, ball = kids(area).first { text($0, kAXRoleAttribute) == kAXButtonRole }.flatMap(frame) ?? CGRect(x: f.maxX - 121, y: f.minY - 16, width: 123, height: 123)
        let r = ball.width > 90 ? ball.insetBy(dx: ball.width / 4, dy: ball.height / 4) : ball, low = area == orb ? r.maxY : frame(area)?.maxY ?? r.maxY; return .siri(orb: r, below: max(r.maxY, min(low, f.maxY - 160)), speaking: talking)
    }
    /// Siri 正在出声。只看是不是有声音，不听内容
    private var talking: Bool {
        MusicWatcher.processes().contains { id in
            guard MusicWatcher.number(id, kAudioProcessPropertyIsRunningOutput) == 1, let pid = MusicWatcher.number(id, kAudioProcessPropertyPID) else { return false }
            var name = [CChar](repeating: 0, count: 256); proc_name(pid, &name, 256); let n = String(cString: name).lowercased(); return ["siri", "assistant", "tts"].contains { n.contains($0) }
        }
    }
}
