import CoreGraphics

/// 过节穿戴的画法
extension CatArt {
    typealias Layer = (parts: [Part], detail: () -> Void)
    private static func shape(_ x: CGFloat, _ y: CGFloat, _ q: [(CGFloat, CGFloat, CGFloat, CGFloat)], closed: Bool = true) -> CGPath { let p = CGMutablePath(); p.move(to: CGPoint(x: x, y: y)); for s in q { p.addQuadCurve(to: CGPoint(x: s.2, y: s.3), control: CGPoint(x: s.0, y: s.1)) }; if closed { p.closeSubpath() }; return p }
    private static func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath { CGPath(ellipseIn: circle(x, y, rx, ry), transform: nil) }

    /// 头上戴的。`place` 是头这会儿的位置和角度，帽子坐在两只耳朵中间
    static func hat(_ g: CGContext, _ o: Outfit, _ place: CGAffineTransform, _ lx: CGFloat) -> [Layer] {
        let seat = CGAffineTransform(translationX: lx * 2.6, y: 0).concatenating(place)
        func put(_ p: CGPath, _ c: UInt32, _ w: CGFloat = 0) -> Part { let m = CGMutablePath(); m.addPath(p, transform: seat); return Part(path: m, width: w, color: Tint(c)) }
        func on(_ clip: CGPath?, _ f: () -> Void) { g.saveGState(); g.concatenate(seat); if let clip { g.addPath(clip); g.clip() }; f(); g.restoreGState() }
        func dot(_ p: CGPath, _ c: UInt32, _ a: CGFloat = 1) { g.setFillColor(Tint(c).cg(a)); g.addPath(p); g.fillPath() }
        func band(_ y1: CGFloat, _ y2: CGFloat, _ c: UInt32, _ w: CGFloat) { g.setStrokeColor(Tint(c).cg()); g.setLineWidth(w); g.move(to: CGPoint(x: -26, y: y1)); g.addLine(to: CGPoint(x: 26, y: y2)); g.strokePath() }
        switch o {
        case .party:
            let cone = shape(-11, -19, [(-3, -36, 3, -51), (8, -36, 13, -19), (1, -13.5, -11, -19)])
            return [([put(cone, 0x5b8def), put(oval(3, -51.5, 5, 5), 0xffd45c)], { on(cone) { band(-20, -27, 0xffd45c, 4); band(-31, -38, 0xff8fae, 4); band(-42, -49, 0xffd45c, 4) } })]
        case .santa:
            let cap = shape(-14, -22, [(-14, -44, 4, -46), (22, -46, 27, -30), (17, -37, 14, -22), (0, -28, -14, -22)])
            return [([put(cap, 0xe23b30), put(CGPath(roundedRect: CGRect(x: -17, y: -26, width: 34, height: 8.4), cornerWidth: 4.2, cornerHeight: 4.2, transform: nil), 0xffffff), put(oval(27, -28.5, 5.4, 5.4), 0xffffff)], {})]
        case .witch:
            let cone = shape(-12, -21, [(-6, -38, -3, -47), (1, -57, 13, -53), (7, -48, 7, -42), (9, -32, 13, -21), (0, -17, -12, -21)])
            return [([put(cone, 0x5a4a86)], { on(cone) { band(-24, -24, 0xf0803c, 5.4) } }), ([put(oval(0, -19.5, 22, 4.8), 0x6b59a0)], { on(nil) { dot(CGPath(roundedRect: CGRect(x: -2.6, y: -27.5, width: 6.4, height: 6), cornerWidth: 1.2, cornerHeight: 1.2, transform: nil), 0xffd45c) } })]
        case .rabbit:
            func ear(_ s: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath { var m = CGAffineTransform(translationX: s * 7.5, y: -24).rotated(by: s * 0.14); return oval(0, -17, rx, ry).copy(using: &m)! }
            return [([put(ear(-1, 6, 16), 0xfffaf5), put(ear(1, 6, 16), 0xfffaf5), put(shape(-23, -13, [(-16, -29, 0, -28), (16, -29, 23, -13)], closed: false), 0xf58fae, 4.4)], { on(nil) { dot(ear(-1, 2.7, 10.5), 0xf9b8c4); dot(ear(1, 2.7, 10.5), 0xf9b8c4) } })]
        case .scarf:   // 过年：耳朵根上两个红绒球，围巾画在脖子上
            return [([put(oval(-16, -21, 5.6, 5.6), 0xe23b30), put(oval(16, -21, 5.6, 5.6), 0xe23b30)], { on(nil) { for s in [-1, 1] as [CGFloat] { dot(oval(s * 16 - 1.8, -23, 1.7, 1.3), 0xffffff, 0.65); dot(oval(s * 14.6, -14.6, 2.1, 2.1), 0xffcf4a) } } })]
        }
    }

    /// 围在脖子上的红围巾，一头垂在胸前
    static func scarf(_ g: CGContext, _ p: Pose) -> Layer {
        let at = CGAffineTransform(translationX: lerp(p[.chx], p[.hdx], 0.4), y: lerp(p[.chy], p[.hdy], 0.4)).rotated(by: atan2(p[.hdy] - p[.chy], p[.hdx] - p[.chx]) + .pi / 2)
        func put(_ q: CGPath, _ c: UInt32, _ w: CGFloat) -> Part { let m = CGMutablePath(); m.addPath(q, transform: at); return Part(path: m, width: w, color: Tint(c)) }
        let tail = shape(5, 5, [(10, 13, 6, 23)], closed: false)
        return ([put(tail, 0xc92f26, 8), put(shape(-12, 0, [(0, 7, 12, 0)], closed: false), 0xe23b30, 8.6)], {
            g.saveGState(); g.concatenate(at); g.setStrokeColor(Tint(0xffcf4a).cg()); g.setLineWidth(1.7); for x in [3.4, 6, 8.6] as [CGFloat] { g.move(to: CGPoint(x: x, y: 22)); g.addLine(to: CGPoint(x: x - 0.4, y: 26.4)) }; g.move(to: CGPoint(x: 4.4, y: 17.6)); g.addLine(to: CGPoint(x: 11, y: 18.4)); g.strokePath(); g.restoreGState()
        })
    }
}
