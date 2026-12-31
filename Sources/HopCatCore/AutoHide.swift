import CoreGraphics

/// 鼠标是不是正往程序坞那条边推。只看它离边多远、多快，好让小猫提前一点冒头
public struct Approach {
    private var last: (n: CGFloat, t: Double)?, v: CGFloat = 0
    public init() {}
    /// `n` 是鼠标离那条边多远，`t` 是这会儿的时间。正冲着边去、马上就到，或者已经顶在边上，就是
    public mutating func feed(_ n: CGFloat, at t: Double) -> Bool {
        defer { last = (n, t) }; guard let l = last, t > l.t, t - l.t < 0.12 else { v = 0; return n > -4 && n <= 2 }
        v += ((l.n - n) / (t - l.t) - v) * 0.5; return n > -4 && (n <= 2 || n < 180 && v > 400 && n / v < 0.2)
    }
}

/// 程序坞设成自动隐藏时：平时跟着它一起藏好，屏幕干干净净；你把鼠标推到边上，它先冒两只耳朵等着，再扒着程序坞一起升上来
extension Brain {
    /// 你正把鼠标往程序坞那条边推
    public func expect(_ p: CGPoint) {
        guard dock.autohide, mode == .hide, trip == nil, shy <= 0, p != pointer || pointerStill < 2.5 else { return }; let a = dock.along(p); guard a > dock.start - 12, a < dock.end + 12 else { return }
        if peek < 0.05, dock.shown == 0 { let aside = 46 * scale + 12; along = clamp(a + (a > (dock.start + dock.end) / 2 ? -aside : aside), innerStart, innerEnd) }   // 冒在旁边，别冒在鼠标底下
        waiting = 0.9
    }
    /// 躲着时想探出来多少
    func wish(_ usual: CGFloat) -> CGFloat {
        guard dock.autohide else { return dock.visible ? usual : 0 }; let alone: CGFloat = holdOn ? 0 : present != nil || hungry && (calling > 0 || waiting > 0) ? 1.5 : waiting > 0 ? 0.78 : 0
        return max(alone, usual * min(1, dock.shown * 1.5))   // 程序坞往回收，它也跟着缩，一起没影
    }
    /// 往程序坞后面跳时，落到探出多少的位置：程序坞正在收，就直接落进去
    var sunk: CGFloat { dock.autohide ? min(1, dock.shown * 1.5) : 1 }
    /// 程序坞正滑着，或者正等它滑出来：画面要跟得紧
    public var gliding: Bool { dock.autohide && (waiting > 0 || dock.shown > 0 && dock.shown < 1) }
    /// 程序坞滑进滑出了一截：脚下的垫子跟着挪，不盖住程序坞，也不被它盖住
    func shift(_ d: CGFloat) {
        guard mat != nil, mode == .life || mode == .meet || mode == .hop && life != nil, !racing else { return }; let q = dock.side == .bottom ? CGVector(dx: 0, dy: -d) : CGVector(dx: dock.side.out * d, dy: 0)
        mat!.at.x += q.dx; mat!.at.y += q.dy; guard mode != .hop else { return }; feet.x += q.dx; feet.y += q.dy; if guest != nil { guest!.feet.x += q.dx; guest!.feet.y += q.dy }
    }
    /// 程序坞还在动，或者随时会动：先别歇
    var dockStill: Bool { !dock.autohide || sliding == 0 && waiting == 0 && (calling == 0 || !hungry) }
}
