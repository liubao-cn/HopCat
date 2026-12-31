import AppKit
import HopCatCore
import ServiceManagement

/// 你的设置，退出后也记着
final class Prefs: ObservableObject {
    static let shared = Prefs()
    private let store = UserDefaults.standard
    var onChange: (() -> Void)?
    private func keep(_ k: String, _ v: Any?) { store.set(v, forKey: k); onChange?() }

    @Published var breed: String { didSet { keep("breed", breed) } }
    /// 空字符串表示脾气自己变
    @Published var temper: String { didSet { keep("temper", temper) } }
    @Published var size: Double { didSet { keep("size", size) } }
    @Published var lag: Double { didSet { keep("lag", lag) } }
    @Published var bounce: Double { didSet { keep("bounce", bounce) } }
    @Published var reports: Bool { didSet { keep("reports", reports) } }
    @Published var swings: Bool { didSet { keep("swings", swings) } }
    /// 你停手几分钟后它可以溜出来；0 表示不出来
    @Published var roamAfter: Double { didSet { keep("roamAfter", roamAfter) } }
    /// 什么时候出声，多大声
    @Published var voice: String { didSet { keep("voice", voice) } }
    @Published var volume: Double { didSet { keep("volume", volume) } }
    /// 按点吃饭、上厕所
    @Published var daily: Bool { didSet { keep("daily", daily) } }
    /// 你打字时跟着拍爪子；趁你不在带小东西回来；过节穿什么（auto 是只在过节穿，none 是不穿）
    @Published var typing: Bool { didSet { keep("typing", typing) } }
    @Published var gifts: Bool { didSet { keep("gifts", gifts) } }
    /// 你切换软件、搜索、叫 Siri 时过来；每天迎接你、熬夜时陪你
    @Published var visits: Bool { didSet { keep("visits", visits) } }
    @Published var company: Bool { didSet { keep("company", company) } }
    @Published var outfit: String { didSet { keep("outfit", outfit) } }
    /// 每天自己看一次有没有新版
    @Published var checks: Bool { didSet { keep("checks", checks) } }
    /// 只在这次运行里躲着，重启后会出来
    @Published var away = false { didSet { onChange?() } }
    var welcomed: Bool { get { store.bool(forKey: "welcomed") } set { store.set(newValue, forKey: "welcomed") } }

    private init() {
        store.register(defaults: ["breed": "orange", "temper": "", "size": 46.0, "lag": 1.0, "bounce": 1.0, "reports": true, "swings": true, "roamAfter": 2.0, "checks": true, "voice": "touched", "volume": 0.45, "daily": true, "typing": false, "gifts": true, "outfit": "auto", "visits": true, "company": true])
        breed = store.string(forKey: "breed") ?? "orange"; temper = store.string(forKey: "temper") ?? ""; size = store.double(forKey: "size"); lag = store.double(forKey: "lag"); bounce = store.double(forKey: "bounce"); reports = store.bool(forKey: "reports"); swings = store.bool(forKey: "swings"); roamAfter = store.double(forKey: "roamAfter"); checks = store.bool(forKey: "checks"); voice = store.string(forKey: "voice") ?? "touched"; volume = store.double(forKey: "volume"); daily = store.bool(forKey: "daily"); typing = store.bool(forKey: "typing"); gifts = store.bool(forKey: "gifts"); visits = store.bool(forKey: "visits"); company = store.bool(forKey: "company"); outfit = store.string(forKey: "outfit") ?? "auto"
    }
    /// `first` 是刚启动：直接换上，不演换猫
    func apply(to b: Brain, first: Bool = false) {
        if first || away { b.breed = .named(breed) } else { b.swap(to: .named(breed)) }; b.temperLock = TemperID(rawValue: temper); b.size = min(max(size, 30), 90); b.lag = min(max(lag, 0.3), 2.5); b.bounce = min(max(bounce, 0.4), 2); b.reportsOn = reports; b.swingsOn = swings; b.visitsOn = visits; b.roamsOn = roamAfter > 0
    }
}

/// 开机自动启动
enum LoginItem {
    /// 要先放进「应用程序」文件夹：从下载文件夹登记，软件一挪走就失效了
    static var placed: Bool { let p = Bundle.main.bundlePath; return p.hasSuffix(".app") && p.contains("/Applications/") }
    static var on: Bool { SMAppService.mainApp.status == .enabled }
    static var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }
    /// 返回出错原因，成功时为空
    static func set(_ want: Bool) -> String? {
        do { if want { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; return nil } catch { return error.localizedDescription }
    }
}

enum Permission {
    static var ok: Bool { AXIsProcessTrusted() }
    static func ask() {
        /* 换过签名后，系统里那条旧的授权会「开着却不管用」。先清掉自己那条，再重新申请 */
        if let id = Bundle.main.bundleIdentifier { let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil"); p.arguments = ["reset", "Accessibility", id]; p.standardOutput = FileHandle.nullDevice; if (try? p.run()) != nil { p.waitUntilExit() } }
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { NSWorkspace.shared.open(u) }
    }
}
