import CoreGraphics
@testable import HopCatCore

/// 模拟的程序坞：会跟着鼠标放大，规律和真的一样（中间大、两边小、鼠标下的图标不跑；鼠标还在放大的图标上就不缩回去，这条是在真机上量的）。
struct SimDock {
    var side: Side, screen = CGRect(x: 0, y: 0, width: 1920, height: 1080), names: [String]
    var cell: CGFloat = 38, big: CGFloat = 56.0 / 39; let margin: CGFloat = 6, pad: CGFloat = 6
    var zoom: CGFloat = 0, focus: CGFloat = 0, hidden = false
    /// 自动隐藏：`held` 是不靠鼠标也出来（用键盘叫出来、有软件在里面蹦）；滑出来几成、鼠标在边上顶了多久、离开了多久。藏着时图标退到屏幕外 5 个点，和真机一样
    var auto = false, held = false, slide: CGFloat = 0, push: CGFloat = 0, idle: CGFloat = 0
    /// 鼠标离开后过多久才往回收。真机上量到的是马上就收；顶住 0.26 秒开始滑出来，滑一趟 0.25 秒
    var linger: CGFloat = 0
    var full: CGFloat { margin + cell + 12 }
    var away: CGFloat { auto ? (full + 5) * (1 - slide) : 0 }

    var span: CGFloat { CGFloat(names.count) * cell }
    var first: CGFloat { (side.sideways ? (30 + screen.height) / 2 : screen.width / 2) - span / 2 }
    func rest(_ k: CGFloat) -> CGFloat { first + (k + 0.5) * cell }
    var inside: CGFloat { margin + pad + cell / 2 }

    mutating func follow(_ pointer: CGPoint?, _ dt: CGFloat) {
        if auto {
            let s = state(), n = pointer.map(s.normal) ?? 999, a = pointer.map(s.along) ?? -999, over = a > first - 8 && a < first + span + 8; push = over && n <= 1 ? push + dt : 0
            if held || push > 0.26 || slide > 0 && over && n >= -2 && n < max(s.edge, 16) + 16 * zoom { idle = 0; slide = min(1, slide + dt / 0.25) } else { idle += dt; if idle > linger { slide = max(0, slide - dt / 0.25) } }
            if slide < 0.9 { zoom = max(0, zoom - dt / 0.1); return }
        }
        let s = state(), on = pointer.map { p in s.normal(p) >= -2 && s.normal(p) < max(s.edge, zoom > 0.05 ? s.nearest(s.along(p)).map { s.icons[$0].outer } ?? 0 : 0) && s.along(p) > first - 8 && s.along(p) < first + span + 8 } ?? false
        if on, let p = pointer { focus = min(max(s.along(p), first + 1), first + span - 1) }
        zoom = min(max(zoom + (on ? dt / 0.11 : -dt / 0.15), 0), 1)
    }

    func state() -> DockState {
        let bump = { (d: CGFloat) -> CGFloat in let x = abs(d) / (cell * 2.7); return x < 1 ? pow(cos(x * .pi / 2), 2) : 0 }
        let sizes = names.indices.map { cell * (1 + (big - 1) * zoom * bump(rest(CGFloat($0)) - focus)) }
        var at: CGFloat = 0, anchor: CGFloat = 0, begins: [CGFloat] = []
        for (i, w) in sizes.enumerated() { begins.append(at); let r0 = first + CGFloat(i) * cell; if focus >= r0, focus <= r0 + cell { anchor = at + (focus - r0) / cell * w }; at += w }
        var s = DockState(); s.side = side; s.screen = screen; s.menuBar = 30; s.cell = cell; s.visible = !hidden; s.full = full; s.autohide = auto; s.edge = hidden ? 0 : max(0, full - away); if auto { s.visible = s.edge > 12 }
        s.icons = names.indices.map { DockIcon(id: names[$0], name: names[$0], along: (zoom > 0 ? focus - anchor : first) + begins[$0] + sizes[$0] / 2, size: sizes[$0], outer: hidden ? 0 : max(0, margin + pad + sizes[$0] * 0.93 - away)) }
        return s
    }
}

final class Rig {
    var sim: SimDock
    let brain = Brain()
    let dt: CGFloat = 1.0 / 120
    var pointer: CGPoint?

    init(_ side: Side, icons: Int = 20, seed: UInt64 = 7) { sim = SimDock(side: side, names: (0..<icons).map { "软件\($0)" }); brain.seed = seed; brain.measure = { CGFloat($0.count) * 13 }; brain.update(sim.state()); brain.badges([:], front: nil); leave(); run(1.2) }

    func tick() { sim.follow(pointer, dt); brain.update(sim.state()); brain.pointer = pointer; brain.step(dt) }
    func run(_ seconds: CGFloat, _ drive: ((CGFloat) -> Void)? = nil) { for i in 0..<Int(seconds / dt) { drive?(CGFloat(i) * dt); tick() } }
    func go(_ k: CGFloat) { pointer = sim.state().point(sim.rest(k), sim.inside) }
    func leave() { pointer = sim.state().point(sim.rest(9), 420) }
    func stay(_ k: CGFloat, _ s: CGFloat) { run(s) { _ in self.go(k) } }
    var sitting: Bool { brain.mode == .perch && brain.current == brain.hovered }
    /// 从现在起多久站稳在第 k 个图标上
    func settle(_ k: CGFloat, limit: CGFloat = 4) -> CGFloat { var t: CGFloat = 0; while t < limit { go(k); tick(); t += dt; if sitting, brain.current == Int(k) { return t } }; return 99 }
}

func smooth(_ u: CGFloat) -> CGFloat { let x = min(max(u, 0), 1); return x * x * (3 - 2 * x) }
