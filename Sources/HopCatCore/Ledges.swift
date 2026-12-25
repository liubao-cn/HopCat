import CoreGraphics

/// 屏幕上的一个窗口：只要位置和属于哪个软件，不要标题和内容
public struct WindowBox: Sendable {
    public let id: Int, app: String, frame: CGRect
    public init(id: Int, app: String, frame: CGRect) { self.id = id; self.app = app; self.frame = frame }
}

/// 窗口边上一段能站的地方
public struct Ledge: Equatable, Sendable {
    public let id: Int, app: String
    /// 脚踩的高度，和左右能走到哪
    public let y: CGFloat, from: CGFloat, to: CGFloat
    /// 窗口顶着菜单栏，上面没地方：站在标题栏里，得压低身子
    public let inside: Bool
}

/// 状态栏里某个软件的图标
public struct MenuIcon: Equatable, Sendable {
    public let x: CGFloat, app: String
    public init(x: CGFloat, app: String) { self.x = x; self.app = app }
}

public enum Ledges {
    /// `windows` 从前到后排。被前面窗口挡住的地方、`keepOut`（程序坞）附近都不能站。
    public static func find(_ windows: [WindowBox], screen: CGRect, menuBar: CGFloat, keepOut: CGRect) -> [Ledge] {
        var out: [Ledge] = []
        for (i, w) in windows.enumerated() {
            let seen = w.frame.intersection(screen); guard !seen.isNull, w.frame.width >= 160, w.frame.height >= 100, seen.height > 60 else { continue }
            let inside = w.frame.minY - menuBar < 50, y = inside ? max(w.frame.minY, menuBar) + 38 : w.frame.minY
            var spans = [(seen.minX + 24, seen.maxX - 24)]
            for b in windows[..<i].map(\.frame) + [keepOut] where b.minY < y + 4 && b.maxY > y - 48 && b.width > 0 {
                spans = spans.flatMap { s in [(s.0, min(s.1, b.minX - 20)), (max(s.0, b.maxX + 20), s.1)].filter { $0.1 > $0.0 } }
            }
            out += spans.filter { $0.1 - $0.0 >= 100 }.map { Ledge(id: w.id, app: w.app, y: y, from: $0.0, to: $0.1, inside: inside) }
        }
        return out
    }
}
