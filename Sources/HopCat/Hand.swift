import AppKit

/// 整层画面都不挡鼠标，只有鼠标正停在小猫身上时，才在鼠标底下垫一小块能接住点击的地方。
/// 鼠标一离开就撤走，所以别处的点击一直照常。
final class Hand {
    private final class Pad: NSView {
        weak var hand: Hand?
        override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
        override func mouseDown(with e: NSEvent) { hand?.onTap?(e.clickCount) }
        override func rightMouseDown(with e: NSEvent) { hand?.onMenu?(e) }
        override func scrollWheel(with e: NSEvent) {
            guard hand?.scrolls == true else { hand?.stepAside(); return }
            let up = (e.isDirectionInvertedFromDevice ? -1 : 1) * e.scrollingDeltaY; if up != 0 { hand?.onScroll?(up * (e.hasPreciseScrollingDeltas ? 0.0025 : 0.03)) }
        }
    }
    private let panel: NSPanel, pad = Pad(), side: CGFloat = 26
    private var aside = Date.distantPast
    var onTap: ((Int) -> Void)?, onScroll: ((CGFloat) -> Void)?, onMenu: ((NSEvent) -> Void)?
    /// 滚动归不归它管。不归的话马上让开，别耽误你滚页面
    var scrolls = false

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false; panel.isReleasedWhenClosed = false; panel.hidesOnDeactivate = false; panel.animationBehavior = .none; panel.ignoresMouseEvents = false; panel.acceptsMouseMovedEvents = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 2); panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]; pad.hand = self; panel.contentView = pad
    }
    var isOut: Bool { panel.isVisible }
    private func stepAside() { aside = Date().addingTimeInterval(1.2); follow(nil) }
    /// 跟到鼠标底下；给空就撤走
    func follow(_ p: CGPoint?) {
        /* 正拖着文件或窗口经过时也不接 */
        guard let p, Date() > aside, panel.isVisible || NSEvent.pressedMouseButtons == 0 else { if panel.isVisible { panel.orderOut(nil) }; return }
        let f = Displays.flip(CGRect(x: p.x - side / 2, y: p.y - side / 2, width: side, height: side)); if panel.frame != f { panel.setFrame(f, display: false) }; if !panel.isVisible { panel.orderFrontRegardless() }
    }
}
