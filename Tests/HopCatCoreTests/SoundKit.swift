import Foundation
@testable import HopCatCore

/// 录音齐不齐。和 Testing 分开放，原因见 SheetKit。
enum SoundKit {
    private static let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Assets/Sounds").standardizedFileURL
    static let files = Set((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [])
    static var missing: [String] {
        let own = Breed.all.flatMap { b in [Cue.hi, .hungry, .happy, .sad].map { "\(b.id)-\($0.rawValue)-0.m4a" } + ["\(b.id)-purr-0.caf"] }
        return (own + [Cue.eat, .dig, .hiss].map { "\($0.rawValue)-0.m4a" }).filter { !files.contains($0) }
    }
    /// 要求署名的作者，说明里都得有
    static var credits: String { (try? String(contentsOf: dir.appendingPathComponent("CREDITS.txt"), encoding: .utf8)) ?? "" }
}
