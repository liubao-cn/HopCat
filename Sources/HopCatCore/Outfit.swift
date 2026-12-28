import Foundation

/// 过节穿什么。只看日子，不联网
public enum Outfit: String, CaseIterable, Sendable {
    case party, scarf, rabbit, witch, santa
    public var name: String { switch self { case .party: "尖角帽"; case .scarf: "红围巾"; case .rabbit: "兔耳朵"; case .witch: "女巫帽"; case .santa: "圣诞帽" } }
    public var festival: String { switch self { case .party: "元旦"; case .scarf: "春节"; case .rabbit: "中秋"; case .witch: "万圣节"; case .santa: "圣诞节" } }
    /// 过节当天带回来的第一件礼物
    var gift: Gift { switch self { case .party: .firework; case .scarf: .envelope; case .rabbit: .mooncake; case .witch: .candy; case .santa: .sock } }

    public static func on(_ now: Date, calendar: Calendar = .current) -> Outfit? {
        let d = calendar.dateComponents([.month, .day], from: now), m = d.month ?? 0, n = d.day ?? 0
        if m == 12 && n == 31 || m == 1 && n <= 3 { return .party }
        if m == 12, 20...26 ~= n { return .santa }
        if m == 10 && n >= 29 || m == 11 && n == 1 { return .witch }
        var moon = Calendar(identifier: .chinese); moon.timeZone = calendar.timeZone
        let l = moon.dateComponents([.month, .day, .isLeapMonth], from: now), next = moon.dateComponents([.month, .day], from: now.addingTimeInterval(86400)); guard l.isLeapMonth != true, let lm = l.month, let ld = l.day else { return nil }
        if lm == 1 && ld <= 15 || next.month == 1 && next.day == 1 { return .scarf }   // 除夕到元宵
        return lm == 8 && 14...16 ~= ld ? .rabbit : nil
    }
}
