import AppKit
import ApplicationServices
import CoreAudio

/// 看看有没有音乐软件正在出声。只问系统「谁在出声」，不录音，也不需要权限。
final class MusicWatcher {
    var onChange: ((Bool) -> Void)?, onSong: (() -> Void)?
    private(set) var player: NSRunningApplication?
    private var watched: [AudioObjectID: AudioObjectPropertyListenerBlock] = [:], told: [String: Bool] = [:], song: [String: String] = [:], off: DispatchWorkItem?, playing = false
    private let system = AudioObjectID(kAudioObjectSystemObject)

    private static func address(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress { AudioObjectPropertyAddress(mSelector: s, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain) }
    /// 这里要读的两个值（进程号、有没有出声）都是 4 字节整数
    static func number(_ id: AudioObjectID, _ s: AudioObjectPropertySelector) -> Int32? { var a = address(s), v: Int32 = 0, n = UInt32(MemoryLayout<Int32>.size); return AudioObjectGetPropertyData(id, &a, 0, nil, &n, &v) == noErr ? v : nil }
    static func processes() -> [AudioObjectID] {
        let system = AudioObjectID(kAudioObjectSystemObject); var a = address(kAudioHardwarePropertyProcessObjectList), n: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &n) == noErr, n > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(n) / MemoryLayout<AudioObjectID>.size); return AudioObjectGetPropertyData(system, &a, 0, nil, &n, &ids) == noErr ? ids : []
    }

    /// 出声的进程属于哪个音乐软件。很多播放器用内嵌的小进程出声，所以顺着路径找到最外层的软件。
    private static let known: Set<String> = ["com.netease.163music", "com.apple.Music", "com.spotify.client", "com.tencent.QQMusicMac", "com.apple.podcasts"]
    private func owner(_ id: AudioObjectID) -> NSRunningApplication? {
        guard let pid = Self.number(id, kAudioProcessPropertyPID), let path = NSRunningApplication(processIdentifier: pid)?.bundleURL?.path, let cut = path.range(of: ".app") else { return nil }
        let outer = Bundle(path: String(path[..<cut.upperBound])); guard let name = outer?.bundleIdentifier, Self.known.contains(name) || outer?.infoDictionary?["LSApplicationCategoryType"] as? String == "public.app-category.music" else { return nil }
        return NSRunningApplication.runningApplications(withBundleIdentifier: name).first
    }

    func start() {
        var a = Self.address(kAudioHardwarePropertyProcessObjectList)
        AudioObjectAddPropertyListenerBlock(system, &a, .main) { [weak self] _, _ in self?.refresh() }
        for (name, id) in [("com.apple.Music.playerInfo", "com.apple.Music"), ("com.spotify.client.PlaybackStateChanged", "com.spotify.client")] {
            DistributedNotificationCenter.default().addObserver(forName: .init(name), object: nil, queue: .main) { [weak self] n in self?.heard(id, n.userInfo) }
        }
        refresh()
    }
    /// 这两个播放器会主动说自己在放还是停、换到了哪首，比「有没有出声」更准
    private func heard(_ id: String, _ info: [AnyHashable: Any]?) {
        told[id] = info?["Player State"] as? String == "Playing"; let name = "\(info?["Name"] ?? "")-\(info?["Artist"] ?? "")", old = song[id]; song[id] = name; refresh()
        if told[id] == true, let old, old != name { onSong?() }
    }

    /// 有音乐软件开着、出过声
    var nearby: Bool { !watched.isEmpty || playing }
    func refresh() {
        let mine = Self.processes().compactMap { id in owner(id).map { (id, $0) } }, live = Set(mine.map(\.0))
        for (id, block) in watched where !live.contains(id) { var a = Self.address(kAudioProcessPropertyIsRunningOutput); AudioObjectRemovePropertyListenerBlock(id, &a, .main, block); watched[id] = nil }
        for (id, _) in mine where watched[id] == nil { var a = Self.address(kAudioProcessPropertyIsRunningOutput); let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.refresh() }; if AudioObjectAddPropertyListenerBlock(id, &a, .main, block) == noErr { watched[id] = block } }
        let now = mine.first { id, app in told[app.bundleIdentifier ?? ""] ?? (Self.number(id, kAudioProcessPropertyIsRunningOutput) == 1) }
        if let now { off?.cancel(); off = nil; player = now.1; if !playing { playing = true; onChange?(true) } }
        else if playing, off == nil {   // 两首歌之间会断一下，等两秒再摘耳机
            let w = DispatchWorkItem { [weak self] in self?.off = nil; self?.playing = false; self?.onChange?(false) }; off = w; DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: w)
        }
    }

    /// 播放器在菜单栏上的图标在哪（y 向下）。读不到就给个靠右的位置。
    func menuBarSpot(on screen: CGRect, menuBar: CGFloat) -> CGRect {
        let spare = CGRect(x: screen.maxX - 420, y: screen.minY, width: 60, height: max(menuBar - screen.minY, 1))
        guard AXIsProcessTrusted(), let pid = player?.processIdentifier else { return spare }
        func value(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil }
        let app = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(app, 0.3)
        guard let bar = value(app, "AXExtrasMenuBar"), let kids = value(bar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement] else { return spare }
        let all = kids.compactMap { k -> CGRect? in
            var p = CGPoint.zero, s = CGSize.zero; guard let a = value(k, kAXPositionAttribute), let b = value(k, kAXSizeAttribute), AXValueGetValue(a as! AXValue, .cgPoint, &p), AXValueGetValue(b as! AXValue, .cgSize, &s) else { return nil }
            let r = CGRect(origin: p, size: s); return s.width > 4 && screen.contains(CGPoint(x: r.midX, y: r.midY)) ? r : nil
        }
        return all.reduce(CGRect.null) { $0.union($1) }.isNull ? spare : all.reduce(CGRect.null) { $0.union($1) }
    }
}
