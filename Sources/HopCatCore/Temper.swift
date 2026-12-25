import CoreGraphics

public enum TemperID: String, CaseIterable, Sendable { case hyper, cling, calm, lazy, sulk }

/// 一种脾气怎么影响跑跳。只改跑法，不影响报信，也不影响最后站在哪。
public struct Temper: Sendable {
    public let name: String, why: String
    let time: CGFloat, hop: CGFloat, accel: CGFloat, slide: CGFloat, react: CGFloat, wagSpeed: CGFloat, wagSize: CGFloat

    public static func of(_ id: TemperID) -> Temper {
        switch id {
        case .hyper: Temper(name: "兴奋", why: "精力足，心情好：跳得高，刹车也更容易打滑", time: 0.86, hop: 1.4, accel: 1.3, slide: 1.6, react: 0.55, wagSpeed: 9, wagSize: 0.16)
        case .cling: Temper(name: "黏人", why: "心情特别好：跟得更紧，你走开它还探头看你", time: 0.92, hop: 1.05, accel: 1.25, slide: 0.8, react: 0.35, wagSpeed: 4, wagSize: 0.12)
        case .calm: Temper(name: "平静", why: "平常状态", time: 1, hop: 1, accel: 1, slide: 1, react: 1, wagSpeed: 2.4, wagSize: 0.07)
        case .lazy: Temper(name: "犯懒", why: "没什么精神：跳得矮，慢吞吞才跟上来", time: 1.35, hop: 0.68, accel: 0.5, slide: 0.3, react: 3, wagSpeed: 1.2, wagSize: 0.04)
        case .sulk: Temper(name: "闹脾气", why: "不高兴了：背过头去不看你。慢慢摸摸它的头，能哄好", time: 1.05, hop: 0.85, accel: 0.9, slide: 0.8, react: 4.6, wagSpeed: 7, wagSize: 0.2)
        }
    }

    /// 由精力和心情得出脾气。已经处在某种脾气时放宽一点，免得在边界上来回跳。
    static func judge(energy e: CGFloat, mood m: CGFloat, now: TemperID) -> TemperID {
        let h = { (id: TemperID) -> CGFloat in now == id ? 0.07 : 0 }
        if m < -0.34 + h(.sulk) { return .sulk }
        if e < 0.27 + h(.lazy) { return .lazy }
        if m > 0.58 - h(.cling) { return .cling }
        if e > 0.72 - h(.hyper), m > -0.05 { return .hyper }
        return .calm
    }
}
