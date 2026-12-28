import CoreGraphics

/// 陪你打字时的样子：正对着你，趴在小键盘后面，两只前爪一上一下。
/// 尺寸按坐着高 100 算，原点在键盘底边正中；腿和爪子都用平时的大小。
enum TypeArt {
    static let raise: CGFloat = 28, pawScale: CGFloat = 1
    static func shoulder(_ s: CGFloat) -> CGPoint { CGPoint(x: s * 22, y: -14) }
    /// `s` 是左右（-1、1），`up` 是举多高（0 落在键盘上）
    static func paw(_ s: CGFloat, _ up: CGFloat) -> CGPoint { CGPoint(x: s * (34 + up * 2), y: -14.5 - up * raise) }
    static func head(low: Bool) -> CGPoint { CGPoint(x: 0, y: low ? -38.5 : -41) }

    /// 脸后面那一截：尾巴、趴着的身子、两条胳膊。坐标相对头
    static func body(_ g: CGContext, _ b: Breed, _ paws: (CGFloat, CGFloat), from h: CGPoint, time: CGFloat, tail wag: Bool) -> [CatArt.Layer] {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x - h.x, y: y - h.y) }
        let sway = wag ? sin(time * 2.6) * 4 : 0, tail = CGMutablePath(), mound = CGPath(ellipseIn: CGRect(x: -31 - h.x, y: -45 - h.y, width: 62, height: 44), transform: nil), wide: CGFloat = b.fluffy ? 14 : b.slim ? 7.4 : 9.2
        tail.move(to: at(22, -9)); tail.addQuadCurve(to: at(47, -20), control: at(43, -5)); tail.addQuadCurve(to: at(43 + sway, -37), control: at(50, -31))
        var arms: [CatArt.Part] = []
        for (s, up) in [(-1, paws.0), (1, paws.1)] as [(CGFloat, CGFloat)] { let a = CGMutablePath(), p = paw(s, up), q = shoulder(s); a.move(to: at(q.x, q.y)); a.addLine(to: at(p.x, p.y)); arms.append(CatArt.Part(path: a, width: 9.6, color: b.leg ?? b.base)) }
        return [([CatArt.Part(path: tail, width: wide, color: b.tail ?? b.base)], {
            if let c = b.tip ?? b.stripe { g.saveGState(); g.setLineCap(.butt); g.setLineWidth(wide); g.setStrokeColor(c.cg()); if b.tip == nil { g.setLineDash(phase: -16, lengths: [4.5, 6]) } else { g.setLineDash(phase: -36, lengths: [30, 90]) }; g.addPath(tail); g.strokePath(); g.restoreGState() }
        }), ([CatArt.Part(path: mound, color: b.base)], {
            guard let c = b.stripe ?? b.saddle ?? b.spots.first else { return }
            g.saveGState(); g.addPath(mound); g.clip(); g.setStrokeColor(c.cg()); g.setLineWidth(4.2)
            if b.stripe != nil { for s in [-1, 1] as [CGFloat] { for y in [-29, -20] as [CGFloat] { g.move(to: at(s * 34, y)); g.addLine(to: at(s * 24, y + 1.5)) } }; g.strokePath() } else { g.setFillColor(c.cg()); g.fillEllipse(in: CGRect(origin: at(17, -34), size: CGSize(width: 22, height: 19))) }
            g.restoreGState()
        }), (arms, {})]
    }
}
