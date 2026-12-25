import AppKit

/// 系统窗口用「y 向上」，辅助功能接口用「y 向下」。这里统一换算成 y 向下。
enum Displays {
    static var mainHeight: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }
    static func flip(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: mainHeight - r.maxY, width: r.width, height: r.height) }
    static var mouse: CGPoint { let p = NSEvent.mouseLocation; return CGPoint(x: p.x, y: mainHeight - p.y) }

    /// 离某点最近的屏幕：整块范围，和菜单栏底边的 y
    static func screen(at p: CGPoint) -> (frame: CGRect, menuBar: CGFloat, visible: CGRect) {
        let all = NSScreen.screens.map { (flip($0.frame), flip($0.visibleFrame)) }
        let far = { (r: CGRect) in max(r.minX - p.x, p.x - r.maxX, 0) + max(r.minY - p.y, p.y - r.maxY, 0) }
        guard let s = all.min(by: { far($0.0) < far($1.0) }) else { return (.zero, 0, .zero) }
        return (s.0, s.1.minY, s.1)
    }

    /// 这块屏幕上有没有铺满整屏的软件窗口（看电影、放幻灯片）
    static func coveredByFullscreen(_ screen: CGRect) -> Bool {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.contains { w in
            guard w[kCGWindowLayer as String] as? Int == 0, let d = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: d) else { return false }
            return r.width >= screen.width && r.height >= screen.height && r.intersects(screen)
        }
    }
}
