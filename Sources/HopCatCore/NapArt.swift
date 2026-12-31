import CoreGraphics

/// 裹着小毯子陪你时的样子：正对着你趴着，毯子披到肩上，只露脑袋、两只前爪和一截尾巴。
/// 尺寸按坐着高 100 算，原点在垫子上沿正中
enum NapArt {
    static let head = CGPoint(x: 0, y: -31)
    /// 脸后面那一截：尾巴和毯子。坐标相对头
    static func body(_ g: CGContext, _ b: Breed, time: CGFloat, breathe: Bool) -> [CatArt.Layer] {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x - head.x, y: y - head.y) }
        let puff = breathe ? sin(time * 1.6) * 0.9 : 0, tail = CGMutablePath(), rug = CGMutablePath(), wide: CGFloat = b.fluffy ? 14 : b.slim ? 7.4 : 9.2
        tail.move(to: at(30, -7)); tail.addQuadCurve(to: at(58, -12), control: at(50, -2)); tail.addQuadCurve(to: at(53, -23), control: at(62, -20))
        rug.move(to: at(-43, 0)); rug.addCurve(to: at(0, -50 - puff), control1: at(-47, -30), control2: at(-28, -50 - puff)); rug.addCurve(to: at(43, 0), control1: at(28, -50 - puff), control2: at(47, -30))
        for i in 0..<6 { let x = 43 - CGFloat(i) * 86 / 6; rug.addQuadCurve(to: at(x - 86 / 6, 0), control: at(x - 43 / 6, 6)) }; rug.closeSubpath()   // 下摆是一圈小波浪
        return [([CatArt.Part(path: tail, width: wide, color: b.tail ?? b.base)], {
            guard let c = b.tip ?? b.stripe else { return }; g.saveGState(); g.setLineCap(.butt); g.setLineWidth(wide); g.setStrokeColor(c.cg()); if b.tip == nil { g.setLineDash(phase: -8, lengths: [4.5, 6]) } else { g.setLineDash(phase: -26, lengths: [30, 90]) }; g.addPath(tail); g.strokePath(); g.restoreGState()
        }), ([CatArt.Part(path: rug, color: Tint(0x7fa8e8))], {
            g.saveGState(); g.addPath(rug); g.clip(); g.setFillColor(CGColor(gray: 1, alpha: 0.9))
            for (x, y) in [(-33, -15), (-36, -28), (-22, -40), (0, -46), (22, -40), (36, -28), (33, -15), (-28, -4), (28, -4)] as [(CGFloat, CGFloat)] { CatArt.star(g, at(x, y), 3.4) }
            g.setStrokeColor(Tint(0x5d86c9).cg(0.75)); g.setLineWidth(2); for s in [-1, 1] as [CGFloat] { g.move(to: at(s * 23, -1)); g.addQuadCurve(to: at(s * 31, -24), control: at(s * 30, -11)); g.strokePath() }; g.restoreGState()
        })]
    }
}

extension CatArt {
    /// 毯子上的小白星
    static func star(_ g: CGContext, _ c: CGPoint, _ r: CGFloat) {
        for i in 0..<10 { let a = CGFloat(i) * .pi / 5 - .pi / 2, q = i % 2 == 1 ? r * 0.45 : r, p = CGPoint(x: c.x + cos(a) * q, y: c.y + sin(a) * q); if i == 0 { g.move(to: p) } else { g.addLine(to: p) } }; g.closePath(); g.fillPath()
    }
}
