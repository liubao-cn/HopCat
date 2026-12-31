import Foundation

/// 什么时候该迎接你、什么时候该陪着你。只看钟点和你停手了多久，不看你在忙什么
public struct Company {
    public enum Moment: Equatable, Sendable {
        /// 今天第一次见到你；走开很久又回来了；夜里还在忙，或者连着忙了很久
        case morning, back, night
    }
    private struct State: Codable { var greeted = "", stayed = "", worked = "", since: Date?, seen: Date? }
    private var state = State()
    private let calendar: Calendar
    /// 走开多久算「很久」；夜里忙多久、白天连着忙多久才来陪；停手多久算歇过了
    private static let long: TimeInterval = 2 * 3600, late: TimeInterval = 20 * 60, busy: TimeInterval = 150 * 60, pause: TimeInterval = 300

    public init(calendar: Calendar = .current) { self.calendar = calendar }
    public init(saved: Data?, calendar: Calendar = .current) { self.init(calendar: calendar); if let saved, let s = try? JSONDecoder().decode(State.self, from: saved) { state = s } }
    public var saved: Data { (try? JSONEncoder().encode(state)) ?? Data() }

    /// 隔一两秒问一次。`idle` 是你停手了多少秒；`busy` 是在开会、看视频，这时候不打扰（要出来的时候才问）
    public mutating func tick(_ now: Date, idle: TimeInterval, busy: @autoclosure () -> Bool = false) -> Moment? {
        guard idle < 60 else { if idle >= Self.pause { state.since = nil }; return nil }
        let day = name(now), gap = state.seen.map { now.timeIntervalSince($0) } ?? .infinity; state.seen = now; if gap >= Self.pause || state.since == nil { state.since = now }
        if state.greeted != day {   // 凌晨五点才算新的一天；正忙着跨过五点的不算
            state.greeted = day; if gap >= 1800, !busy() { return .morning }
        } else if gap >= Self.long, !busy() { return .back }
        guard let since = state.since else { return nil }
        let h = calendar.component(.hour, from: now), worked = now.timeIntervalSince(since), night = h >= 23 || h < 5
        if night, worked >= Self.late, state.stayed != day, !busy() { state.stayed = day; return .night }
        if !night, worked >= Self.busy, state.worked != day, !busy() { state.worked = day; return .night }
        return nil
    }
    private func name(_ now: Date) -> String { let d = calendar.dateComponents([.year, .month, .day], from: now.addingTimeInterval(-5 * 3600)); return "\(d.year ?? 0)-\(d.month ?? 0)-\(d.day ?? 0)" }
    /// 见面说什么
    public static func hello(_ m: Moment, _ now: Date, calendar: Calendar = .current) -> String {
        if m == .back { return "你回来啦" }; let h = calendar.component(.hour, from: now); return h < 5 ? "这么晚呀" : h < 11 ? "早呀" : h < 18 ? "下午好呀" : "晚上好呀"
    }
}
