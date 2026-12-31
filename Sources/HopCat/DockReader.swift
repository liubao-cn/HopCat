import AppKit
import ApplicationServices
import HopCatCore

/// 通过「辅助功能」读程序坞：图标在哪、叫什么、有几个红点。只读，不操作。
final class DockReader {
    private struct Item { let el: AXUIElement, id: String, name: String, isApp: Bool }
    private var list: AXUIElement?, items: [Item] = [], frames: [CGRect] = [], pid: pid_t = 0, age = 0, read: CFTimeInterval = 0, latest: DockState?
    /// 没放大时的厚度和一格的大小：放大时这两个数不可信，所以记住平时的
    /// 上回量到的整排图标的范围；`moved` 是它变了：大小改了，或者多了、少了图标
    private var lastBox = CGRect.zero
    private(set) var moved = false
    /// 自动隐藏：开没开；全露出来时多厚，其中图标外面那圈多宽；上回量到露出来多少，什么时候停下的
    private(set) var autohide = false
    private var full: CGFloat = 0, margin: CGFloat = 5, lastOut: CGFloat = -99, still: CFTimeInterval = 0
    private var edge: CGFloat = 0, cell: CGFloat = 38, side = Side.bottom, area = (frame: CGRect.zero, menuBar: CGFloat(0), visible: CGRect.zero)

    static var trusted: Bool { AXIsProcessTrusted() }
    var ready: Bool { !items.isEmpty }

    private func value(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil }
    private func frame(_ e: AXUIElement) -> CGRect? {
        var out: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(e, [kAXPositionAttribute, kAXSizeAttribute] as CFArray, .init(rawValue: 0), &out) == .success, let v = out as? [AnyObject], v.count == 2, CFGetTypeID(v[0]) == AXValueGetTypeID(), CFGetTypeID(v[1]) == AXValueGetTypeID() else { return nil }
        var p = CGPoint.zero, s = CGSize.zero
        guard AXValueGetValue(v[0] as! AXValue, .cgPoint, &p), AXValueGetValue(v[1] as! AXValue, .cgSize, &s) else { return nil }
        return CGRect(origin: p, size: s)
    }

    /// 重新认一遍图标清单。程序坞重启过、换了位置、开关了软件之后都要来一次。
    @discardableResult func reload() -> Bool {
        look()
        guard Self.trusted, let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { list = nil; items = []; return false }
        if dock.processIdentifier != pid || list == nil {
            pid = dock.processIdentifier; let app = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(app, 0.3)
            list = (value(app, kAXChildrenAttribute) as? [AXUIElement])?.first { value($0, kAXRoleAttribute) as? String == kAXListRole && value($0, kAXSubroleAttribute) as? String != Panels.switcherKind }   // 切换软件的那一排也是个列表，别认错
        }
        guard let list, let kids = value(list, kAXChildrenAttribute) as? [AXUIElement], !kids.isEmpty else { self.list = nil; items = []; return false }
        let kinds = kids.map { value($0, kAXSubroleAttribute) as? String ?? "" }
        items = zip(kids, kinds).filter { $0.1 != "AXSeparatorDockItem" }.enumerated().map { i, k in
            let name = value(k.0, kAXTitleAttribute) as? String ?? ""
            return Item(el: k.0, id: (value(k.0, kAXURLAttribute) as? URL)?.path ?? "\(k.1)-\(name)-\(i)", name: name, isApp: k.1 == "AXApplicationDockItem")
        }
        frames = items.map { frame($0.el) ?? .zero }; latest = nil
        guard let box = frame(list) else { return false }
        let mid = CGPoint(x: box.midX, y: box.midY), vertical = value(list, kAXOrientationAttribute) as? String == kAXVerticalOrientationValue as String
        area = Displays.screen(at: mid); side = vertical ? (mid.x < area.frame.midX ? .left : .right) : .bottom
        return true
    }

    /// 系统设置里开没开自动隐藏。每两秒看一次就够
    func look() { CFPreferencesAppSynchronize("com.apple.dock" as CFString); autohide = CFPreferencesGetAppBooleanValue("autohide" as CFString, "com.apple.dock" as CFString, nil) }

    /// 此刻的样子。`calm` 表示鼠标不在程序坞上，这时量到的厚度才算数。
    func state(near pointer: CGPoint, calm: Bool, retry: Bool = true) -> DockState? {
        guard !items.isEmpty else { return nil }
        let s = area.frame, a = side.sideways ? pointer.y : pointer.x, now = CACurrentMediaTime(), again = { [self] () -> DockState? in retry && reload() ? state(near: pointer, calm: calm, retry: false) : nil }
        let reach = { [side] (f: CGRect) -> CGFloat in side == .bottom ? s.maxY - f.minY : side == .left ? f.maxX - s.minX : s.maxX - f.minX }, thick = { [side] (f: CGRect) -> CGFloat in side.sideways ? f.width : f.height }
        /* 自动隐藏时整排随时会滑，每帧都问一下头尾两个图标：离鼠标远的那个不会被放大，它挪了就是整排在滑 */
        var slid = false, out = edge
        if autohide {
            guard let f = frame(items[0].el), let l = frame(items[items.count - 1].el) else { return again() }; let e = reach(f) < reach(l) ? f : l; out = reach(e); slid = abs(out - lastOut) > 0.3; lastOut = out; if slid { still = now }
            if calm, out > 12, now - still > 0.4 { margin = min(max(out - thick(e), 0), 24) }; full = thick(e) + margin
        }
        /* 鼠标不在程序坞上时图标不动，隔一会儿读一次；在的时候，附近的每帧都读，远处的隔几帧读一次 */
        if calm, !slid, let latest, now - read < 0.3 { return latest }
        read = now; age += 1
        for i in items.indices where calm || slid || age % 8 == 0 || abs((side.sideways ? frames[i].midY : frames[i].midX) - a) < cell * 4.5 {
            guard let f = frame(items[i].el) else { return again() }; frames[i] = f
        }
        if calm { edge = frames.map(reach).sorted()[frames.count / 2]; cell = frames.map { side.sideways ? $0.height : $0.width }.sorted()[frames.count / 2] }; if autohide { edge = out }
        var d = DockState(); d.side = side; d.screen = s; d.menuBar = area.menuBar; d.cell = cell; d.visible = edge > 12; d.edge = max(0, edge); d.autohide = autohide; d.full = autohide ? full : d.edge
        /* 图标刚加进来时量不到大小，先不算，免得把整排的头尾带偏 */
        d.icons = items.indices.filter { frames[$0].width > 4 && frames[$0].height > 4 }.map { i in DockIcon(id: items[i].id, name: items[i].name, along: side.sideways ? frames[i].midY : frames[i].midX, size: side.sideways ? frames[i].height : frames[i].width, outer: max(0, reach(frames[i]))) }
        guard !d.icons.isEmpty else { return nil }; latest = d; return d
    }

    func isRunning(_ id: String) -> Bool { items.first { $0.id == id }.map { !$0.isApp || value($0.el, "AXIsApplicationRunning") as? Bool ?? true } ?? true }

    /// 每个图标上的红点数字。不是数字的（比如一个点）算 1。
    func badges() -> [String: Int] {
        var out: [String: Int] = [:]
        for i in items { if let s = value(i.el, "AXStatusLabel") as? String, !s.isEmpty { out[i.id] = max(1, Int(s.filter(\.isNumber)) ?? 1) } }
        return out
    }
    /// 图标有没有增减、程序坞有没有挪地方
    func changed() -> Bool {
        guard let list, let kids = value(list, kAXChildrenAttribute) as? [AXUIElement], let box = frame(list) else { return true }; moved = box != lastBox; lastBox = box
        let vertical = value(list, kAXOrientationAttribute) as? String == kAXVerticalOrientationValue as String, mid = CGPoint(x: box.midX, y: box.midY)
        return kids.filter { value($0, kAXSubroleAttribute) as? String != "AXSeparatorDockItem" }.count != items.count || vertical != side.sideways || Displays.screen(at: mid).frame != area.frame || (vertical && (mid.x < area.frame.midX) != (side == .left))
    }
}

/// 没有权限时，按程序坞的设置估一个大概：能跟着跳，但落点差一点，也看不到红点。
final class DockGuess {
    private var base = DockState(), grow: CGFloat = 0
    /// 自动隐藏时猜它滑出来几成：上回什么时候猜的、鼠标在边上顶了多久、离开了多久
    private var slide: CGFloat = 0, at: CFTimeInterval = 0, push: CFTimeInterval = 0, gone: CFTimeInterval = 0

    /// 设置和开着的软件变得不快，隔几秒看一次就够
    func reload() {
        let d = UserDefaults(suiteName: "com.apple.dock"), tile = CGFloat(d?.double(forKey: "tilesize") ?? 0), size = tile > 0 ? tile : 48
        grow = d?.bool(forKey: "magnification") == true ? max(0, CGFloat(d?.double(forKey: "largesize") ?? 0) - size) : 0
        let kept = (d?.array(forKey: "persistent-apps") as? [[String: Any]] ?? []).compactMap { (($0["tile-data"] as? [String: Any])?["bundle-identifier"] as? String) } + ["com.apple.finder"]
        let extra = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && !kept.contains($0.bundleIdentifier ?? "") }.count, tail = (d?.array(forKey: "persistent-others")?.count ?? 1) + 1
        let f = NSScreen.screens.first.map { Displays.flip($0.frame) } ?? .zero, area = Displays.screen(at: CGPoint(x: f.midX, y: f.midY))
        var s = DockState(); s.side = Side(rawValue: d?.string(forKey: "orientation") ?? "bottom") ?? .bottom; s.screen = area.frame; s.menuBar = area.menuBar; s.cell = size * 0.977
        let inset = s.side == .bottom ? f.maxY - area.visible.maxY : s.side == .left ? area.visible.minX - f.minX : f.maxX - area.visible.maxX, mid = s.side.sideways ? (area.menuBar + f.maxY) / 2 : f.midX
        s.autohide = d?.bool(forKey: "autohide") == true; s.full = s.autohide ? size + 18 : max(0, inset - 2); s.visible = s.autohide || inset > 12; s.edge = s.full
        /* 三段：固定的、开着的、文件夹和废纸篓，段与段之间有条分隔线 */
        let gap = s.cell * 0.45, parts = [kept.count, extra, tail].filter { $0 > 0 }; var at = mid - (CGFloat(parts.reduce(0, +)) * s.cell + gap * CGFloat(parts.count - 1)) / 2
        for (k, n) in parts.enumerated() { for i in 0..<n { s.icons.append(DockIcon(id: "格子\(k)-\(i)", name: "　　　", along: at + s.cell / 2, size: s.cell, outer: s.edge)); at += s.cell }; at += gap }
        base = s
    }
    func state(near p: CGPoint) -> DockState {
        var s = base; let n = s.normal(p), a = s.along(p)
        if s.autohide, let head = s.icons.first, let tail = s.icons.last {   // 读不到它滑没滑，按你的鼠标猜：在边上顶一小会儿就出来，离开就收
            let now = CACurrentMediaTime(), dt = min(now - at, 0.1), over = a > head.along - s.cell && a < tail.along + s.cell; at = now; push = over && n <= 1 ? push + dt : 0
            if push > 0.2 || slide > 0 && over && n >= -2 && n < max(s.full * slide, 16) + grow { gone = 0; slide = min(1, slide + CGFloat(dt / 0.25)) } else { gone += dt; if gone > 0.25 { slide = max(0, slide - CGFloat(dt / 0.25)) } }
            let away = (s.full + 5) * (1 - slide); s.edge = max(0, s.full - away); s.visible = s.edge > 12; for i in s.icons.indices { s.icons[i].outer = max(0, s.icons[i].outer - away) }
        }
        guard s.visible, n < s.edge + grow, let i = s.nearest(a) else { return s }; s.icons[i].outer += grow; return s
    }
}
