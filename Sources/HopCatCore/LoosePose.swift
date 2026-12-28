import CoreGraphics

extension Brain {
    func loosePose(_ to: inout Pose, _ look: inout Eyes, _ slow: inout CGFloat, _ lx: inout CGFloat?, _ ly: inout CGFloat?, _ arm: inout Bool) {
        guard let l = loose else { return }; let t = l.t, low = l.ledge?.inside == true || feet.y - 100 * scale < yard.menuBar
        /* 绳子按屏幕算，姿势按朝向算 */
        let n = l.rope.p.map { CGPoint(x: $0.x * (turn < 0 ? -1 : 1), y: $0.y) }
        switch l.step {
        case .held: to = .hang(n, t); slow = 0.012; look = t < 0.7 || hypot(l.v.dx, l.v.dy) > 1100 ? .wide : .normal; lx = 0.25; ly = t < 0.7 ? 0.7 : 0.1
        case .grab: to = .cling(n, t); slow = 0.014; look = .happy
        case .air: to = l.play && l.v.dy < 0 ? .pounce : l.sink && t < 0.2 ? Pose.reach.with([.ear: 0.1]) : l.v.dy < 200 && l.to == nil ? .tuck : .reach; slow = 0.03; if l.sink { look = .wide } else if l.play { look = .wide }
        case .climb, .duck: to = low ? .sneak : .sit; slow = 0.03
        case .stay:
            if windy { to = low ? .sneak : .ride; to[.hdx] += clamp(abs(l.wind.dx) / 400, 0, 3); slow = 0.05; look = .happy; lx = 0.4 }
            else if desk > 0 { to = .loaf; slow = 0.05 }
            else if quiet < 7, !low { to = t < 1.4 ? .sit : quiet > 3.4 && quiet < 6 ? .groom : .sit; if quiet > 3.4, quiet < 6 { arm = true; look = .closed; slow = 0.09 }; lx = near ? nil : t < 1.4 ? sin(t * 5) * 0.8 : 0.15; ly = near ? nil : 0 }
            else { to = .loaf; slow = 0.16; if quiet > 14 { look = .closed } }
        case .wall: break
        case .stalk:
            if worn { to = swat > 0 ? Pose.loaf.with([.fnx: 38, .fny: -22, .lookX: 0.6, .lookY: -0.5]) : Pose.loaf.with([.lookX: 0.5, .lookY: -0.6]); slow = swat > 0 ? 0.03 : 0.08 }
            else { to = .crouch; to[.hipy] -= 5; to[.hipx] += sin(t * 25) * 2.2; to[.lookY] = -0.5; slow = 0.035 }   // 扭屁股
        case .chase: to = .run(gait, 0.55); slow = 0.016
        case .gone: to = .run(gait, 0.3)
        }
    }
}

extension Pose {
    /// 拎着时，手到脚底有多长
    static let long: CGFloat = 140
    private static func at(_ q: CGPoint, _ r: CGFloat, _ x: CGFloat, _ y: CGFloat) -> [CGFloat] { [q.x + x * cos(r) + y * sin(r), q.y - long - x * sin(r) + y * cos(r)] }
    private static func dangling(_ b: CGFloat, _ t: CGFloat) -> [CGFloat] {
        let hang: [CGFloat] = [0.66, 0.56, 0.47, 0.36, 0.22]
        return hang.indices.map { i in let n = CGFloat(i), lag = b / .pi * (1 + n * 0.18), sway = sin(t * 2.4 - n * 0.7) * 0.02 * n; return hang[i] - lag + sway }
    }
    /// 拎着后颈：胸、腰、胯顺着绳子往下坠，四条腿耷拉着。`n` 是绳子上几个点相对手的位置
    static func hang(_ n: [CGPoint], _ t: CGFloat) -> Pose {
        let a = atan2(n[1].x, max(n[1].y, 1)), b = atan2(n[3].x - n[2].x, max(n[3].y - n[2].y, 1)), s = sin(t * 2.3) * 1.4
        return Pose(at(n[3], b, -1, 0) + [13.5], at(n[2], (a + b) / 2, 0, 0) + [12.5], at(n[1], a, 1, 2) + [13], at(.zero, a, 5, 20) + [-a * 0.35], at(n[1], a, 13, 27 + s), at(n[1], a, 19, 21 - s), at(n[3], b, 6, 31 - s), at(n[3], b, 13, 25 + s), dangling(b, t), [.haunch: 0, .lookX: 0.25, .ear: 0.45])
    }
    /// 两只前爪抱住羽毛，整个身子吊着，后腿乱蹬
    static func cling(_ n: [CGPoint], _ t: CGFloat) -> Pose {
        let a = atan2(n[1].x, max(n[1].y, 1)), b = atan2(n[3].x - n[2].x, max(n[3].y - n[2].y, 1)), s = sin(t * 17) * 6
        return Pose(at(n[3], b, -1, 0) + [13.5], at(n[2], (a + b) / 2, 0, 0) + [13], at(n[1], a, 0, 0) + [13], at(.zero, a, 3, 44) + [-a * 0.3], at(.zero, a, 6, 2), at(.zero, a, -5, 0), at(n[3], b, 8 + s, 23), at(n[3], b, 14 - s, 18), dangling(b, t * 2), [.haunch: 0, .lookX: 0.2, .lookY: -0.4, .ear: 0.1])
    }
    /// 扑出去，两只前爪往前抱
    static let pounce = Pose([-23, -30, 13], [-3, -37, 13.5], [16, -42, 14], [26, -63, -0.05], [46, -62], [40, -54], [-44, -14], [-38, -8], [1.0, 1.03, 1.08, 1.06, 1.0], [.lookX: 0.45, .lookY: -0.3, .ear: 0.05])
    /// 坐在跑着的窗口上：压低身子，耳朵往后，尾巴飘起来
    static let ride = Pose([-17, -19, 16], [-3, -24, 14], [11, -27, 13.5], [22, -48, 0.06], [21, -3.5], [27, -3.5], [-9, -3.5], [-3, -3.5], [1.02, 1.0, 0.98, 1.0, 1.03], [.haunch: 13, .lookX: 0.4, .ear: 0.8])
}
