import CoreGraphics

extension Brain {
    func lifePose(_ to: inout Pose, _ look: inout Eyes, _ slow: inout CGFloat, _ lx: inout CGFloat?, _ ly: inout CGFloat?, _ arm: inout Bool) {
        guard let l = life else { return }; let t = l.t
        switch l.act {
        case .eat:
            if t < 0.9 { lx = 0.6; ly = 0.7 } else if t < 5.4 { to = .eat; to[.hdy] += sin(t * 15) * 1.8; to[.hdr] += sin(t * 7.5) * 0.04; slow = 0.05; look = Int(t * 1.1) % 2 == 0 ? .closed : .normal } else { to = .groom; arm = true; look = .closed; slow = 0.09 }
        case .tantrum:
            if t < 0.5 { to = Pose.sit.with([.mouth: 0.9, .ear: 0.6]); look = .angry; lx = 0.5 }
            else if t < 4.9 { to = .kick(t); look = .angry; slow = 0.03; if t > 0.85 { to[.mouth] = 0.55 + 0.45 * sin(t * 11) } }
            else { to = Pose.sit.with([.ear: 0.85, .hdr: 0.08]); look = t < 5.5 ? .closed : .angry; lx = -0.2; ly = 0.5; slow = 0.08 }
        case .roll: to = l.rising > 0 ? .sit : .belly(t); look = .happy; slow = 0.07
        case .pee, .poop:
            let big = l.act == .poop, a: CGFloat = 0.9 + (big ? 3.2 : 2), b = a + 0.55, c = b + 2.3
            if t < 0.9 { to = .sniff; to[.hdy] += sin(t * 16) * 1.2 } else if t < a { to = .squat; let push: CGFloat = big ? 0.9 : 0.4; to[.midy] += sin(t * 31) * push; to[.hdx] += sin(t * 37) * push; look = big ? .closed : .normal; ly = -0.4 }
            else if t < b { to = .sniff; look = big ? .wide : .normal } else if t < c { to = .dig(t); slow = 0.025; ly = 0.8 } else { look = .happy }
        case .hello:
            if t < 0.3 { lx = 0.4 } else if t < 1.4 { to = .stretch; to[.hdy] += sin(t * 9) * 0.8; look = .closed; to[.mouth] = clamp((t - 0.6) / 0.25, 0, 1) * 0.9; slow = 0.1 } else { if t > 1.6, t < 3.1 { to = Int((t - 1.6) / 0.19) % 2 == 0 ? .swatUp : .wave; slow = 0.045 }; look = .happy; lx = 0.1 }
        case .blanket: if t < 1.6 { to[.mouth] = t > 0.2 && t < 1.2 ? 1 : 0; to[.hdr] = -0.1; look = t > 0.2 && t < 1.3 ? .closed : .normal } else { to = .loaf }; if t > 7 { look = .closed }; to[.eyeOpen] = 0.6; to[.ear] = 0.25; lx = 0; ly = 0.2; slow = 0.09   // 先陪你看几眼，再闭上眼睛
        case .race:
            guard let g = leg else { return }; slow = 0.016; look = .wide
            switch g.kind { case .run: to = .run(gait, 0.7); case .leap: to = l.u < 0.5 ? .air : l.u < 0.74 ? .tuck : .reach; slow = 0.025; case .slip, .gone: to = .run(gait, 0.7) }
        }
    }
}

extension Pose {
    /// 伸懒腰：前爪往前够，屁股撅高
    static let stretch = Pose([-21, -33, 16], [-3, -27, 13.5], [15, -15, 14], [33, -27, -0.12], [46, -3.5], [52, -3.5], [-22, -3.5], [-16, -3.5], [1.32, 1.5, 1.56, 1.5, 1.4], [.haunch: 12, .lookX: 0.4, .ear: 0.45])
    /// 挥爪子的另一半：爪子举在脸旁边往外摆
    static let wave = swatUp.with([.fnx: 45, .fny: -58])
    static let eat = Pose([-20, -25, 15.5], [-3, -24, 14], [13, -20, 14], [31, -27, 0.3], [17, -3.5], [22, -3.5], [-17, -3.5], [-11, -3.5], [1.12, 1.28, 1.42, 1.5, 1.45], [.haunch: 13, .lookX: 0.6, .lookY: 1, .ear: 0.2])
    static let squat = Pose([-15, -16, 16.5], [-4, -26, 15], [8, -34, 14.5], [15, -60, -0.06], [19, -3.5], [24, -3.5], [-2, -3.5], [-8, -3.5], [1.28, 1.46, 1.54, 1.52, 1.4], [.haunch: 15, .lookX: 0.35, .ear: 0.35])
    /// 四脚朝天。画的时候整个身子转半圈，所以这里腿朝下、背朝上
    static let back = Pose([-20, -47, 16], [0, -49, 15.5], [18, -47, 15], [38, -42, -0.25], [23, -20], [31, -24], [-24, -16], [-14, -15], [1.14, 1.1, 1.0, 0.95, 0.9], [.haunch: 0, .lookX: 0.05, .ear: 0.1])
    static func belly(_ t: CGFloat) -> Pose { var p = back; p[.fnx] += sin(t * 2.3) * 5; p[.ffx] += sin(t * 2.3 + 0.8) * 5; p[.fny] += cos(t * 1.9) * 2; p[.bnx] += sin(t * 2.3 + 0.4) * 4; p[.bfx] += sin(t * 2.3 + 1.1) * 4; p[.hdr] = -0.25 + sin(t * 1.15) * 0.3; return p }
    /// 蹬腿
    static func kick(_ t: CGFloat) -> Pose {
        var p = back; let a = t * 26, s = sin(a), c = cos(a)
        p[.bnx] += 9 * c; p[.bny] += 9 * s; p[.bfx] -= 9 * c; p[.bfy] -= 9 * s; p[.fnx] -= 8 * c; p[.fny] += 8 * s; p[.ffx] += 8 * c; p[.ffy] -= 8 * s; p[.hdr] = sin(t * 9) * 0.38; p[.ear] = 0.7; return p
    }
    static func dig(_ t: CGFloat) -> Pose {
        var p = Pose([-19, -27, 15], [-2, -26, 14], [14, -24, 14], [28, -41, 0.2], [24, -3.5], [29, -3.5], [-19, -3.5], [-13, -3.5], [1.2, 1.38, 1.5, 1.55, 1.5], [.haunch: 12, .lookX: 0.5, .lookY: 0.8, .ear: 0.15]); let a = t * 19
        p[.fnx] += 11 * cos(a); p[.fny] -= 9 * max(0, sin(a)); p[.ffx] -= 11 * cos(a); p[.ffy] -= 9 * max(0, -sin(a)); p[.chy] += sin(a * 2) * 0.8; p[.hdy] += sin(a * 2) * 0.9; return p
    }
}
