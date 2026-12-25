import Foundation

/// 一天的作息：中午和傍晚各饿一次，吃完过一阵要上厕所。只算「到没到时候」，不碰画面。
/// 没人管也没关系：饭点一过它自己翻粮吃，太久没机会上厕所就算了。
public struct Routine {
    public struct Status: Equatable { public var hungry = false, need: Act?, ateAlone = false }
    private struct State: Codable { var done = "", open: String?, ateAt: Date?, peed = false, pooped = false }
    private var state = State()
    private let calendar: Calendar
    /// 几点开饭，过多久收摊；吃完多久要嘘嘘、拉臭臭，多久以后就不提了
    private static let meals = [12, 18], lasts: TimeInterval = 90 * 60, pee: TimeInterval = 12 * 60, poop: TimeInterval = 35 * 60, forget: TimeInterval = 5 * 3600

    public init(calendar: Calendar = .current) { self.calendar = calendar }
    public init(saved: Data?, calendar: Calendar = .current) { self.init(calendar: calendar); if let saved, let s = try? JSONDecoder().decode(State.self, from: saved) { state = s } }
    public var saved: Data { (try? JSONEncoder().encode(state)) ?? Data() }

    /// 现在正好在哪一顿的饭点里
    private func meal(_ now: Date) -> String? {
        for h in Self.meals {
            guard let from = calendar.date(bySettingHour: h, minute: 0, second: 0, of: now), now >= from, now < from.addingTimeInterval(Self.lasts) else { continue }
            let d = calendar.dateComponents([.year, .month, .day], from: now); return "\(d.year ?? 0)-\(d.month ?? 0)-\(d.day ?? 0) \(h)"
        }
        return nil
    }

    public mutating func look(_ now: Date) -> Status {
        var s = Status()
        if let m = meal(now) { if m != state.done { state.open = m; s.hungry = true } }
        else if let m = state.open { state.open = nil; if m != state.done { s.ateAlone = true; state.done = m; digest(from: now) } }
        if let t = state.ateAt.map({ now.timeIntervalSince($0) }), t >= 0, t < Self.forget { s.need = !state.peed && t >= Self.pee ? .pee : state.peed && !state.pooped && t >= Self.poop ? .poop : nil }
        return s
    }
    public mutating func ate(_ now: Date) { if let m = meal(now) { state.done = m }; state.open = nil; digest(from: now) }
    public mutating func relieved(_ a: Act) { if a == .pee { state.peed = true } else if a == .poop { state.peed = true; state.pooped = true } }
    private mutating func digest(from now: Date) { state.ateAt = now; state.peed = false; state.pooped = false }
}
