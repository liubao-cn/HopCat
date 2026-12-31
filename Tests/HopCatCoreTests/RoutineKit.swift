import Foundation
@testable import HopCatCore

/// 造时间用。和 Testing 分开放，原因见 SheetKit。
enum Clock {
    static let zone: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Shanghai")!; return c }()
    static func at(_ h: Int, _ m: Int = 0, day: Int = 25) -> Date { zone.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m))! }
    static func fresh() -> Routine { Routine(calendar: zone) }
    /// 存下来再读回来
    static func reopened(_ r: Routine) -> Routine { Routine(saved: r.saved, calendar: zone) }
    static func reopened(_ s: Shelf) -> Shelf { Shelf(saved: s.saved, calendar: zone) }
    static func company() -> Company { Company(calendar: zone) }
    static func reopened(_ c: Company) -> Company { Company(saved: c.saved, calendar: zone) }
    static func day(_ y: Int, _ m: Int, _ d: Int) -> Date { zone.date(from: DateComponents(year: y, month: m, day: d, hour: 10))! }
}
