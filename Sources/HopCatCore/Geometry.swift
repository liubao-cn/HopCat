import CoreGraphics

/// 全库统一用「y 向下」的全局坐标，和辅助功能接口返回的一致。
@inlinable func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
@inlinable func clamp(_ v: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { min(max(v, a), b) }
/// 指数趋近：每帧往目标靠近的比例，和帧率无关
@inlinable func ease(_ dt: CGFloat, _ tau: CGFloat) -> CGFloat { 1 - exp(-dt / tau) }
let tau = CGFloat.pi * 2

/// 程序坞在屏幕的哪一边
public enum Side: String, CaseIterable, Sendable {
    case left, bottom, right

    public var sideways: Bool { self != .bottom }
    /// 朝屏幕里面的方向（只在左右两侧有意义）
    var out: CGFloat { self == .right ? -1 : 1 }
    /// 贴墙跑时身子转多少
    var wallAngle: CGFloat { self == .left ? .pi / 2 : self == .right ? -.pi / 2 : 0 }
    /// 从这条边往里走 `normal`、沿着边走到 `along` 的那个点
    func point(in s: CGRect, _ along: CGFloat, _ normal: CGFloat) -> CGPoint { switch self { case .bottom: CGPoint(x: along, y: s.maxY - normal); case .left: CGPoint(x: s.minX + normal, y: along); case .right: CGPoint(x: s.maxX - normal, y: along) } }
    /// 竖着的时候脸朝图标
    var sideFace: CGFloat { self == .left ? -1 : 1 }
}

public struct DockIcon: Equatable, Sendable {
    public var id: String
    public var name: String
    /// 沿程序坞方向的中心位置（左右两侧是 y，下面是 x）
    public var along: CGFloat
    public var size: CGFloat
    /// 图标外沿离屏幕边的距离
    public var outer: CGFloat
    public var running: Bool

    public init(id: String, name: String, along: CGFloat, size: CGFloat, outer: CGFloat, running: Bool = true) {
        self.id = id; self.name = name; self.along = along; self.size = size; self.outer = outer; self.running = running
    }
}

/// 某一刻程序坞的样子。正式运行时来自系统，检查时来自模拟。
public struct DockState: Equatable, Sendable {
    public var side: Side = .bottom
    public var screen: CGRect = .zero
    /// 菜单栏底边的 y
    public var menuBar: CGFloat = 0
    /// 程序坞外沿离屏幕边的距离
    public var edge: CGFloat = 0
    /// 没放大时一格多宽
    public var cell: CGFloat = 38
    public var icons: [DockIcon] = []
    public var visible = true
    /// 设成了自动隐藏：平时藏在屏幕外，鼠标推到边上才滑出来。`edge` 是这会儿露出来多少，滑动时一直在变；`full` 是全出来时有多厚
    public var autohide = false, full: CGFloat = 0
    /// 露出来几成：0 藏着，1 全出来了
    var shown: CGFloat { !autohide ? visible ? 1 : 0 : full > 1 ? clamp(edge / full, 0, 1) : 0 }
    /// 有没有程序坞可以待：看得见，或者只是藏起来了
    var handy: Bool { visible || autohide }

    public init() {}

    var start: CGFloat { (icons.first.map { $0.along - $0.size / 2 }) ?? (side.sideways ? screen.midY : screen.midX) }
    var end: CGFloat { (icons.last.map { $0.along + $0.size / 2 }) ?? (side.sideways ? screen.midY : screen.midX) }

    public func point(_ along: CGFloat, _ normal: CGFloat) -> CGPoint { side.point(in: screen, along, normal) }
    public func along(_ p: CGPoint) -> CGFloat { side.sideways ? p.y : p.x }
    public func normal(_ p: CGPoint) -> CGFloat {
        switch side {
        case .bottom: screen.maxY - p.y
        case .left: p.x - screen.minX
        case .right: screen.maxX - p.x
        }
    }

    public func nearest(_ a: CGFloat) -> Int? { icons.indices.min { abs(icons[$0].along - a) < abs(icons[$1].along - a) } }

    /// 鼠标离屏幕边多远以内算在程序坞上。图标放大时会伸到外面，鼠标在伸出来的那一截上也算
    func reach(_ a: CGFloat) -> CGFloat { guard let i = nearest(a), icons[i].size > cell * 1.03 else { return edge }; return max(edge, contour(a) + 4) }

    /// 图标外沿连成的轮廓：冲刺时小猫踩着它跑
    func contour(_ a: CGFloat) -> CGFloat {
        guard let i = nearest(a) else { return edge + 1 }
        let me = icons[i], j = a >= me.along ? i + 1 : i - 1
        guard icons.indices.contains(j) else { return max(edge + 1, me.outer + 2) }
        let other = icons[j], gap = abs(other.along - me.along)
        return max(edge + 1, lerp(me.outer, other.outer, gap > 1 ? clamp(abs(a - me.along) / gap, 0, 1) : 0) + 2)
    }

    /// 气泡在哪里。`gap` 是它和图标外沿的距离
    func bubble(_ i: Int, width w: CGFloat, gap: CGFloat) -> CGRect {
        let icon = icons[i], n = icon.outer + gap, h: CGFloat = 26
        switch side {
        case .bottom: return CGRect(x: clamp(icon.along - w / 2, screen.minX + 6, screen.maxX - w - 6), y: screen.maxY - n - h, width: w, height: h)
        case .left: return CGRect(x: screen.minX + n, y: icon.along - h / 2, width: w, height: h)
        case .right: return CGRect(x: screen.maxX - n - w, y: icon.along - h / 2, width: w, height: h)
        }
    }
}
