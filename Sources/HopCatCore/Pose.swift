import CoreGraphics

/// 小猫的姿势。局部坐标：脚底中心为原点，x 朝前，y 向下为正；坐姿总高约 100。
public struct Pose: Sendable {
    public enum Key: Int, CaseIterable, Sendable {
        case hipx, hipy, hipr, midx, midy, midr, chx, chy, chr   // 三节脊柱：胯、腰、胸
        case hdx, hdy, hdr                                       // 头的位置和转角
        case fnx, fny, ffx, ffy, bnx, bny, bfx, bfy              // 四只脚：前近、前远、后近、后远
        case t0, t1, t2, t3, t4                                  // 尾巴五节的朝向（单位 π，1 朝后，1.5 朝上）
        case haunch, ear, lookX, lookY, eyeOpen, mouth

        var tailIndex: Int? { (Key.t0.rawValue...Key.t4.rawValue).contains(rawValue) ? rawValue - Key.t0.rawValue : nil }
    }
    var v: [CGFloat]
    public subscript(k: Key) -> CGFloat { get { v[k.rawValue] } set { v[k.rawValue] = newValue } }

    func with(_ changes: [Key: CGFloat]) -> Pose { var p = self; for (k, x) in changes { p[k] = x }; return p }

    init(_ hip: [CGFloat], _ mid: [CGFloat], _ chest: [CGFloat], _ head: [CGFloat], _ fn: [CGFloat], _ ff: [CGFloat], _ bn: [CGFloat], _ bf: [CGFloat], _ tail: [CGFloat], _ more: [Key: CGFloat] = [:]) {
        v = []
        for part in [hip, mid, chest, head.count > 2 ? head : head + [0], fn, ff, bn, bf, tail, [0, 0, 0.18, 0, 1, 0]] { v.append(contentsOf: part) }
        for (k, x) in more { self[k] = x }
    }

    static let sit = Pose([-12, -17, 17], [-5, -30, 15.5], [4, -39, 14.5], [8, -67], [12, -3.5], [19, -3.5], [1, -3.5], [-4, -3.5], [1.0, 1.04, 1.2, 1.45, 1.62], [.haunch: 14])
    static let crouch = Pose([-19, -20, 16], [-3, -18, 13.5], [13, -17, 13.5], [27, -33], [22, -3.5], [28, -3.5], [-15, -3.5], [-9, -3.5], [1.08, 1.14, 1.08, 0.98, 0.94], [.haunch: 13, .lookX: 0.35, .ear: 0.15, .lookY: -0.2])
    static let air = Pose([-25, -31, 13], [-3, -36, 13.5], [18, -37, 14], [33, -57, 0.02], [55, -21], [48, -14], [-49, -18], [-43, -11], [1.0, 1.02, 1.05, 1.0, 0.96], [.lookX: 0.5, .ear: 0.35])
    static let tuck = Pose([-14, -32, 15.5], [0, -39, 15], [14, -36, 14.5], [27, -55], [25, -17], [31, -20], [-9, -14], [-3, -12], [1.22, 1.38, 1.42, 1.3, 1.18], [.lookX: 0.4, .ear: 0.1])
    static let reach = Pose([-19, -40, 14], [-2, -36, 13.5], [14, -29, 14], [28, -46, 0.1], [26, -4], [33, -5], [-24, -17], [-17, -14], [1.3, 1.45, 1.5, 1.42, 1.3], [.lookX: 0.4, .lookY: 0.3])
    static let skid = Pose([-16, -17, 16.5], [-4, -26, 14], [9, -33, 14], [11, -58, -0.12], [37, -3.5], [43, -4], [3, -3.5], [9, -3.5], [1.3, 1.46, 1.5, 1.5, 1.52], [.haunch: 13, .lookX: 0.45, .ear: 0.7])
    static let swatUp = Pose([-12, -17, 17], [-5, -30, 15.5], [5, -39, 14.5], [6, -68, -0.06], [37, -46], [19, -3.5], [1, -3.5], [-4, -3.5], [1.0, 1.04, 1.2, 1.45, 1.62], [.haunch: 14, .lookX: 0.5])
    static let swatDown = Pose([-11, -17, 17], [-3, -29, 15.5], [8, -37, 14.5], [15, -62, 0.1], [43, -20], [20, -3.5], [1, -3.5], [-4, -3.5], [1.02, 1.12, 1.3, 1.5, 1.6], [.haunch: 14, .lookX: 0.6, .lookY: 0.3])
    static let groom = Pose([-12, -17, 17], [-5, -30, 15.5], [4, -39, 14.5], [10, -62, 0.16], [17, -47], [19, -3.5], [1, -3.5], [-4, -3.5], [1.0, 1.04, 1.2, 1.45, 1.62], [.haunch: 14, .lookX: 0.3, .lookY: 0.5])
    static let loaf = Pose([-15, -15, 15.5], [1, -17, 16], [14, -15, 14.5], [25, -27, 0.05], [18, -3], [22, -3], [-10, -3], [-5, -3], [1.0, 0.98, 0.98, 1.05, 1.2], [.haunch: 12, .lookX: 0.2])

    /// 奔跑：phase 是步态相位，stretch 是身子拉长的程度（0 到 1）
    static func run(_ phase: CGFloat, _ stretch: CGFloat) -> Pose {
        let a = phase * tau, c = cos(a), s = sin(a), c2 = cos(a - 0.55), s2 = sin(a - 0.55), up = { (v: CGFloat) in max(0, v) }
        var p = Pose([-21 - 3 * c, -30 - 3 * s, 14], [0, -34 + 3.2 * c, 13.5], [18 + 4 * c, -33 + 3 * s, 14.5], [36 + 4 * c, -51 + 2 * s, 0.05 * s],
                     [20 + 25 * c, -3.5 - 13 * up(s)], [24 + 24 * c2, -3.5 - 13 * up(s2)], [-19 - 25 * c, -3.5 - 11 * up(-s)], [-15 - 24 * c2, -3.5 - 11 * up(-s2)],
                     [1.04 + 0.05 * s, 1.08 + 0.07 * s, 1.06, 1.0 - 0.07 * s, 0.97 - 0.09 * s], [.haunch: 11, .lookX: 0.55, .ear: 0.25 + 0.5 * stretch])
        for k in [Key.hipx, .midx, .chx, .hdx, .fnx, .ffx, .bnx, .bfx] { p[k] *= 1 + stretch * 0.18 }
        return p
    }
}
