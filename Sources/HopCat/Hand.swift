import AppKit

/// 整层画面都不挡鼠标，只有鼠标正停在小猫身上时，才在鼠标底下垫一小块能接住点击的地方。
/// 鼠标一离开就撤走，所以别处的点击一直照常。
final class Hand {
    private final class Pad: NSView {
        weak var hand: Hand?
        override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
        override func mouseDown(with e: NSEvent) { hand?.pressed(e) }
        override func mouseDragged(with e: NSEvent) { hand?.dragged() }
        override func mouseUp(with e: NSEvent) { hand?.released(e) }
        override func rightMouseDown(with e: NSEvent) { hand?.onMenu?(e) }
        override func scrollWheel(with e: NSEvent) {
            guard hand?.scrolls == true else { hand?.stepAside(); return }
            let up = (e.isDirectionInvertedFromDevice ? -1 : 1) * e.scrollingDeltaY; if up != 0 { hand?.onScroll?(up * (e.hasPreciseScrollingDeltas ? 0.0025 : 0.03)) }
        }
    }
    private let panel: NSPanel, pad = Pad(), side: CGFloat = 26
    private var aside = Date.distantPast
    private var from: CGPoint?, press = 0
    var onTap: ((Int) -> Void)?, onGrab: (() -> Void)?, onScroll: ((CGFloat) -> Void)?, onMenu: ((NSEvent) -> Void)?
    /// 滚动归不归它管。不归的话马上让开，别耽误你滚页面
    var scrolls = false

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false; panel.isReleasedWhenClosed = false; panel.hidesOnDeactivate = false; panel.animationBehavior = .none; panel.ignoresMouseEvents = false; panel.acceptsMouseMovedEvents = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 2); panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]; pad.hand = self; panel.contentView = pad
    }
    var isOut: Bool { panel.isVisible }

    /* 点一下是逗它；按住拖开，或按住不放一会儿，就是拎起来。秋千上的点击马上算数，不等松手 */
    private func pressed(_ e: NSEvent) {
        if scrolls { onTap?(e.clickCount); return }
        from = NSEvent.mouseLocation; press += 1; let n = press; DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { [weak self] in if let self, press == n, from != nil, NSEvent.pressedMouseButtons & 1 == 1 { lift() } }
    }
    private func dragged() { guard let from else { return }; let p = NSEvent.mouseLocation; if hypot(p.x - from.x, p.y - from.y) > 5 { lift() } }
    private func released(_ e: NSEvent) { if from != nil { from = nil; onTap?(max(e.clickCount, 1)) } }
    private func lift() { from = nil; onGrab?() }
    private func stepAside() { aside = Date().addingTimeInterval(1.2); follow(nil) }
    /// 跟到鼠标底下；给空就撤走
    func follow(_ p: CGPoint?) {
        /* 正拖着文件或窗口经过时也不接 */
        guard let p, Date() > aside, panel.isVisible || NSEvent.pressedMouseButtons == 0 else { if panel.isVisible { panel.orderOut(nil) }; return }
        let f = Displays.flip(CGRect(x: p.x - side / 2, y: p.y - side / 2, width: side, height: side)); if panel.frame != f { panel.setFrame(f, display: false) }; if !panel.isVisible { panel.orderFrontRegardless() }
    }
}
