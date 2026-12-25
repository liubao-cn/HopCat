import CoreGraphics

extension Brain {
    /// 溜达时的姿势
    func roamPose(_ to: inout Pose, _ look: inout Eyes, _ slow: inout CGFloat, _ lx: inout CGFloat?, _ ly: inout CGFloat?, _ arm: inout Bool) {
        guard let trip else { return }; let low = trip.ledge?.inside == true, t = trip.t
        switch trip.step {
        case .walk: to = .walk(gait, low: low); slow = 0.03
        case .climb: to = low ? .sneak : .sit; slow = 0.05; if !low { lx = sin(t * 5.5) * 0.7; ly = 0 }
        case .duck: to = low ? .sneak : trip.fleeing ? .crouch : .sit; slow = 0.03; if trip.fleeing { look = .wide }
        case .leap: let u = t / trip.T; to = u < 0.5 ? .air : u < 0.74 ? .tuck : .reach; slow = 0.03
        case .corner: lx = sin(t * 2.6) * 0.8; ly = 0
        case .nap: to = .loaf; look = .closed; slow = 0.16
        case .listen: break
        case .wall: to = .walk(gait, low: false); slow = 0.03
        case .look(let a), .browse(let a):
            slow = 0.07
            switch a {
            case .sniff: to = low ? Pose.crouch.with([.lookY: -0.5]) : Pose.sniff; to[.hdy] += sin(t * 16) * 1.3
            case .sit: if low { to = .loaf } else { ly = sin(t * 1.7) * 0.5 }; lx = 0.3
            case .tap: if low { to = .loaf; ly = -0.6 } else { let u = (t - 0.35) / 0.36; to = t > 0.12 && u < 3 ? (u - floor(u) > 0.5 || u < 0 ? .swatUp : .swatDown) : .sit; slow = 0.03 }
            case .reach: to = t.truncatingRemainder(dividingBy: 0.5) < 0.28 ? .reachUp : Pose.reachUp.with([.fny: -52, .fnx: 30]); slow = 0.04
            case .groom: if low { to = .loaf; look = .closed } else { to = .groom; arm = true; look = .closed; slow = 0.09 }
            }
        }
    }
}

extension Pose {
    static let stand = Pose([-20, -29, 14.5], [-2, -32, 14], [15, -34, 14.5], [29, -57], [18, -3.5], [23, -3.5], [-19, -3.5], [-14, -3.5], [1.15, 1.32, 1.46, 1.52, 1.42], [.haunch: 12, .lookX: 0.35])
    /// 压低身子，耳朵贴着，溜着墙根走
    static let sneak = Pose([-20, -23, 14], [-2, -23, 12.5], [15, -23, 13], [30, -39], [18, -3.5], [23, -3.5], [-19, -3.5], [-14, -3.5], [1.0, 1.02, 1.05, 1.02, 0.98], [.haunch: 11, .lookX: 0.35, .ear: 0.85])
    /// 趴低了，伸一只爪子往上够状态栏
    static let reachUp = Pose([-19, -20, 16], [-3, -20, 13.5], [13, -22, 13.5], [23, -36, -0.12], [35, -76], [26, -3.5], [-15, -3.5], [-9, -3.5], [1.08, 1.2, 1.35, 1.4, 1.3], [.haunch: 13, .lookX: 0.45, .lookY: -0.9, .ear: 0.3])
    static let sniff = Pose([-20, -30, 14.5], [-2, -30, 14], [15, -27, 14.5], [33, -37, 0.18], [20, -3.5], [25, -3.5], [-19, -3.5], [-14, -3.5], [1.2, 1.38, 1.5, 1.55, 1.5], [.haunch: 12, .lookX: 0.5, .lookY: 0.8, .ear: 0.1])
    static func walk(_ phase: CGFloat, low: Bool) -> Pose {
        var p = low ? sneak : stand
        func leg(_ x: Key, _ y: Key, _ off: CGFloat) { let a = (phase + off) * tau; p[x] -= 9 * cos(a); p[y] -= 5.5 * max(0, sin(a)) }
        leg(.fnx, .fny, 0); leg(.ffx, .ffy, 0.5); leg(.bnx, .bny, 0.25); leg(.bfx, .bfy, 0.75)
        let bob = sin(phase * tau * 2) * 0.9; p[.midy] += bob; p[.chy] += bob * 0.6; p[.hdy] -= bob * 0.7; return p
    }
}
