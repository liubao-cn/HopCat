import AppKit
import HopCatCore
import IOSurface

/// 小猫自己的气泡：报信的内容写在上面，它站在上面
private final class BubbleView: NSView {
    static let font = NSFont.systemFont(ofSize: 13, weight: .medium)
    var text = "", side: Side? = .bottom   // 小尖角朝哪边，空就是没有
    override var isFlipped: Bool { true }
    override func draw(_ dirty: NSRect) {
        let r = bounds.insetBy(dx: 10, dy: 10), p = NSBezierPath(roundedRect: r, xRadius: 8, yRadius: 8)
        switch side {
        case .bottom: p.move(to: NSPoint(x: r.midX - 6, y: r.maxY)); p.line(to: NSPoint(x: r.midX, y: r.maxY + 6)); p.line(to: NSPoint(x: r.midX + 6, y: r.maxY))
        case .left: p.move(to: NSPoint(x: r.minX, y: r.midY - 6)); p.line(to: NSPoint(x: r.minX - 6, y: r.midY)); p.line(to: NSPoint(x: r.minX, y: r.midY + 6))
        case .right: p.move(to: NSPoint(x: r.maxX, y: r.midY - 6)); p.line(to: NSPoint(x: r.maxX + 6, y: r.midY)); p.line(to: NSPoint(x: r.maxX, y: r.midY + 6))
        case nil: break
        }
        NSGraphicsContext.saveGraphicsState(); let s = NSShadow(); s.shadowColor = NSColor.black.withAlphaComponent(0.28); s.shadowBlurRadius = 7; s.shadowOffset = NSSize(width: 0, height: -2); s.set()
        NSColor(srgbRed: 1, green: 0.945, blue: 0.84, alpha: 1).setFill(); p.fill(); NSGraphicsContext.restoreGraphicsState()
        let line = NSBezierPath(roundedRect: r.insetBy(dx: 0.6, dy: 0.6), xRadius: 7.4, yRadius: 7.4); line.lineWidth = 1.2; NSColor(srgbRed: 0.88, green: 0.66, blue: 0.33, alpha: 1).setStroke(); line.stroke()
        let t = NSAttributedString(string: text, attributes: [.font: Self.font, .foregroundColor: NSColor(srgbRed: 0.36, green: 0.22, blue: 0.06, alpha: 1)]), z = t.size(); t.draw(at: NSPoint(x: r.midX - z.width / 2, y: r.midY - z.height / 2))
    }
}

/// 一张能直接交给显卡的小图
private final class Sheet {
    let surface: IOSurface, g: CGContext
    init?(side: CGFloat, scale: CGFloat) {
        let n = Int(side * scale), space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let s = IOSurface(properties: [.width: n, .height: n, .bytesPerElement: 4, .pixelFormat: kCVPixelFormatType_32BGRA]) else { return nil }
        IOSurfaceSetValue(s, kIOSurfaceColorSpace, CGColorSpace.sRGB)
        guard let c = CGContext(data: s.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: s.bytesPerRow, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        c.translateBy(x: 0, y: CGFloat(n)); c.scaleBy(x: scale, y: -scale); surface = s; g = c
    }
    func draw(_ paint: (CGContext) -> Void) { surface.lock(options: [], seed: nil); paint(g); g.flush(); surface.unlock(options: [], seed: nil) }
}

/// 一张跟着跑的小画布：三张图轮着用，比让视图重画省好几倍
private final class Board {
    let layer = CALayer()
    private let half: CGFloat = 130
    private var sheets: [Sheet] = [], sharp: CGFloat = 0, turn = 0
    init(z: CGFloat) { layer.zPosition = z; layer.anchorPoint = .zero; layer.bounds.size = CGSize(width: half * 2, height: half * 2) }
    func paint(_ c: CGPoint, sharp s: CGFloat, place: (CGPoint) -> CGPoint, _ draw: (CGContext) -> Void) {
        let origin = CGPoint(x: (c.x - half).rounded(), y: (c.y - half).rounded()), side = half * 2
        if sheets.isEmpty || sharp != s { sharp = s; layer.contentsScale = s; sheets = (0..<3).compactMap { _ in Sheet(side: side, scale: s) } }
        guard !sheets.isEmpty else { return }
        turn = (turn + 1) % sheets.count; let sheet = sheets[turn]
        sheet.draw { g in g.clear(CGRect(x: 0, y: 0, width: side, height: side)); g.saveGState(); g.translateBy(x: -origin.x, y: -origin.y); draw(g); g.restoreGState() }
        layer.contents = sheet.surface; layer.position = place(CGPoint(x: origin.x, y: origin.y + side))
    }
    func wipe() { if layer.contents != nil { layer.contents = nil } }
}

/// 系统默认会把窗口往下推、不让它碰菜单栏，这里不要它推
private final class FreePanel: NSPanel { override func constrainFrameRect(_ r: NSRect, to s: NSScreen?) -> NSRect { r } }

/// 盖在程序坞上面的一层透明窗口。鼠标点击会直接穿过去。
final class Stage {
    private let panel: NSPanel, cat = Board(z: 5), side = Board(z: 6), bubble = BubbleView(), root = NSView()
    private var area = CGRect.zero

    /// `above` 是陪你切软件、搜索时用的那层：要盖在系统面板上面，全屏的软件里也看得到
    init(above: Bool = false) {
        panel = FreePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false; panel.ignoresMouseEvents = true; panel.isReleasedWhenClosed = false; panel.hidesOnDeactivate = false; panel.animationBehavior = .none
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1); panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        if above { panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow))); panel.collectionBehavior.insert(.fullScreenAuxiliary) }
        root.wantsLayer = true; panel.contentView = root
        bubble.wantsLayer = true; bubble.layerContentsRedrawPolicy = .onSetNeedsDisplay; bubble.isHidden = true; root.addSubview(bubble)
        root.layer?.addSublayer(cat.layer); root.layer?.addSublayer(side.layer)
    }
    var view: NSView { root }
    var isShown: Bool { panel.isVisible }

    /// 把窗口铺到某块区域（y 向下的全局坐标）
    func cover(_ r: CGRect) { guard r != area else { return }; area = r; panel.setFrame(Displays.flip(r), display: false) }
    func show(_ on: Bool) { if on, !panel.isVisible { panel.orderFrontRegardless() } else if !on, panel.isVisible { panel.orderOut(nil) } }
    private func local(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x - area.minX, y: area.maxY - p.y) }

    func paint(_ b: Brain) {
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        let sharp = panel.backingScaleFactor; cat.paint(Scene.center(b), sharp: sharp, place: local) { Scene.draw($0, b) }
        if let c = Scene.sideCenter(b) { side.paint(c, sharp: sharp, place: local) { Scene.drawSide($0, b) } } else { side.wipe() }   // 换猫时的另一只、逗猫棒
        guard let q = b.bubble else { bubble.isHidden = true; return }
        let tail = b.bubbleTail, r = q.rect.insetBy(dx: -10, dy: -10), low = local(CGPoint(x: r.minX, y: r.maxY)), f = NSRect(x: low.x.rounded(), y: low.y.rounded(), width: r.width.rounded(), height: r.height)
        if bubble.isHidden || bubble.text != q.text || bubble.side != tail || bubble.frame.size != f.size { bubble.text = q.text; bubble.side = tail; bubble.needsDisplay = true }
        bubble.isHidden = false; bubble.frame = f; bubble.alphaValue = q.shown
    }

    /// 小猫换到别的层去了，把这层上最后一帧擦掉，不然会留一小条在原地
    func wipe() { CATransaction.begin(); CATransaction.setDisableActions(true); cat.wipe(); side.wipe(); bubble.isHidden = true; CATransaction.commit() }

    // MARK: 小特效：放出去就不用管，由系统自己播完
    func play(_ e: Effect, night: Bool) {
        let art: CGImage?, at: CGPoint; var move = CGVector.zero, life = 0.9, grow: (CGFloat, CGFloat) = (1, 1), spin: CGFloat = 0, strong = 1.0
        switch e {
        case .dust(let p, let v): art = Sprites.dust; at = p; move = CGVector(dx: v.dx * 0.35, dy: v.dy * 0.35); life = 0.38; grow = (0.7, 1.4)
        case .heart(let p): art = Sprites.heart; at = p; move = CGVector(dx: 0, dy: -34); life = 1
        case .note(let p, let v): art = Sprites.note; at = p; move = CGVector(dx: v.dx * 1.5, dy: v.dy * 1.5); life = 1.5
        case .snore(let p, let s): art = Sprites.snore; at = p; move = CGVector(dx: s * 13, dy: -26); life = 1.9; grow = (0.75, 1.25)
        case .alert(let p): art = Sprites.alert; at = p; life = 1.5
        case .pawPrint(let p, let size, let angle): art = Sprites.paw; at = p; life = 1; grow = (size / 12, size / 15); spin = -angle
        case .step(let p, let way): art = Sprites.paw; at = p; life = 3.4; grow = (0.24, 0.24); spin = way > 0 ? -.pi / 2 : .pi / 2; strong = 0.55
        case .grain(let p, let v, let kind): art = kind == .kibble ? Sprites.kibble : Sprites.sand; at = p; move = CGVector(dx: v.dx * 0.32, dy: v.dy * 0.32); life = 0.34
        case .tear(let p, let v): art = Sprites.tear; at = p; move = CGVector(dx: v.dx * 0.5, dy: v.dy * 0.5); life = 0.5
        case .whiff(let p): art = Sprites.whiff; at = p; move = CGVector(dx: 0, dy: -20); life = 1.3; grow = (0.8, 1.2); strong = 0.8
        case .fluff(let p, let v): art = Sprites.fluff; at = p; move = CGVector(dx: v.dx * 0.8, dy: v.dy * 0.8 + 18); life = 0.8; spin = v.dx / 40; strong = 0.95
        case .gift(let p, let g): art = Sprites.gift(g); at = p; move = CGVector(dx: 0, dy: -58); life = 1.5; grow = (0.9, 1.7)
        }
        guard let art, let host = root.layer else { return }
        let l = CALayer(); l.contents = art; l.contentsScale = Sprites.scale; l.bounds = CGRect(x: 0, y: 0, width: CGFloat(art.width) / Sprites.scale, height: CGFloat(art.height) / Sprites.scale); l.zPosition = 10; l.opacity = 0; l.setAffineTransform(CGAffineTransform(rotationAngle: spin))
        let from = local(at), to = CGPoint(x: from.x + move.dx, y: from.y - move.dy); l.position = to
        let a = CABasicAnimation(keyPath: "position"); a.fromValue = NSValue(point: from); a.toValue = NSValue(point: to)
        let o = CAKeyframeAnimation(keyPath: "opacity"); o.values = [0, strong, strong, 0]; o.keyTimes = [0, 0.12, 0.55, 1]
        let z = CABasicAnimation(keyPath: "transform.scale"); z.fromValue = grow.0; z.toValue = grow.1
        let g = CAAnimationGroup(); g.animations = [a, o, z]; g.duration = life; CATransaction.begin(); CATransaction.setCompletionBlock { l.removeFromSuperlayer() }; host.addSublayer(l); l.add(g, forKey: "once"); CATransaction.commit()
    }
}
