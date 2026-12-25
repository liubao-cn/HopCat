import AVFoundation
import HopCatCore

/// 小猫的声音。默认只在你碰它时出，很轻；开会、用麦克风、看视频时一律不出
final class Voice: NSObject, AVAudioPlayerDelegate {
    enum When: String, CaseIterable { case never, touched, always; var name: String { switch self { case .never: "不出声"; case .touched: "我碰它时出声"; case .always: "随时出声" } } }

    /// 每种声音备了好几条，文件名是「品种-哪种-第几条」
    private static let files: [String: [URL]] = {
        let all = (try? FileManager.default.contentsOfDirectory(at: (Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")).appendingPathComponent("Sounds"), includingPropertiesForKeys: nil)) ?? []
        return Dictionary(grouping: all.filter { ["m4a", "caf"].contains($0.pathExtension) }.sorted { $0.path < $1.path }) { String($0.deletingPathExtension().lastPathComponent.split(separator: "-").dropLast().joined(separator: "-")) }
    }()
    static var count: Int { files.values.reduce(0) { $0 + $1.count } }
    static var credits: String { (Bundle.main.resourceURL?.appendingPathComponent("Sounds/CREDITS.txt")).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "" }

    private var playing: Set<AVAudioPlayer> = [], next: [String: Int] = [:], purr: AVAudioPlayer?, purring = "", retry = Date.distantPast
    private var when: When { When(rawValue: Prefs.shared.voice) ?? .touched }
    private var loud: Float { let h = Calendar.current.component(.hour, from: Date()); return Float(pow(Prefs.shared.volume, 1.6)) * (h >= 23 || h < 7 ? 0.55 : 1) }   // 夜里再轻一些

    private func player(_ key: String) -> AVAudioPlayer? {
        guard let list = Self.files[key], !list.isEmpty else { return nil }
        let i = next[key] ?? Int.random(in: 0..<list.count); next[key] = (i + 1) % list.count; return try? AVAudioPlayer(contentsOf: list[i % list.count])
    }
    func play(_ s: Sound, breed: String) {
        guard when == .always || when == .touched && s.touched, playing.count < 3, !Lookout.busy else { return }
        let shared: Set<Cue> = [.eat, .dig, .hiss]; guard let p = player(shared.contains(s.cue) ? s.cue.rawValue : "\(breed)-\(s.cue.rawValue)") else { return }
        p.volume = loud; p.delegate = self; playing.insert(p); p.play()
    }
    func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully _: Bool) { playing.remove(p) }

    /// 摸着它的时候一直呼噜，手拿开慢慢停
    func purr(_ on: Bool, breed: String) {
        guard on, when != .never else { if let p = purr { purr = nil; p.setVolume(0, fadeDuration: 0.9); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { p.stop() } }; return }
        if purr != nil, purring != breed { purr?.stop(); purr = nil }
        guard purr == nil, Date() > retry else { return }
        if Lookout.busy { retry = Date().addingTimeInterval(3); return }
        guard let p = player("\(breed)-purr") else { return }
        p.numberOfLoops = -1; p.volume = 0; p.play(); p.setVolume(loud, fadeDuration: 0.6); purr = p; purring = breed
    }
}
