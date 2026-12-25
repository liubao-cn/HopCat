import CoreGraphics

public struct Tint: Equatable, Sendable {
    let r: CGFloat, g: CGFloat, b: CGFloat
    init(_ hex: UInt32) { r = CGFloat(hex >> 16 & 255) / 255; g = CGFloat(hex >> 8 & 255) / 255; b = CGFloat(hex & 255) / 255 }
    init(r: CGFloat, g: CGFloat, b: CGFloat) { self.r = r; self.g = g; self.b = b }
    func cg(_ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
    func shaded(_ f: CGFloat) -> Tint { Tint(r: min(r * f, 1), g: min(g * f, 1), b: min(b * f, 1)) }
}

public struct Breed: Identifiable, Sendable {
    public let id: String, name: String, trait: String
    let outline: Tint, base: Tint, belly: Tint, muzzle: Tint, earIn: Tint, nose: Tint, paw: Tint, eye: Tint
    var stripe: Tint?, capL: Tint?, capR: Tint?, capGap: CGFloat = 6, spots: [Tint] = []
    var tail: Tint?, tip: Tint?, leg: Tint?, ears: Tint?, saddle: Tint?, mask: Tint?
    var fluffy = false, slim = false, chubby = false, rim = false
    /// 天生的精力（0 到 1）和心情（-1 到 1），脾气围着它们变
    let energy: CGFloat, mood: CGFloat
    /// 心情变化的快慢
    var moody: CGFloat = 1
    var nightOwl = false

    init(_ id: String, _ name: String, _ trait: String, _ c: [UInt32], energy: CGFloat, mood: CGFloat, _ more: (inout Breed) -> Void = { _ in }) {
        self.id = id; self.name = name; self.trait = trait; self.energy = energy; self.mood = mood
        let t = c.map { Tint($0) }
        outline = t[0]; base = t[1]; belly = t[2]; muzzle = t[3]; earIn = t[4]; nose = t[5]; paw = t[6]; eye = t[7]
        more(&self)
    }

    public static func named(_ id: String) -> Breed { all.first { $0.id == id } ?? all[0] }

    /// 颜色顺序：描边、底色、肚皮、嘴套、耳内、鼻子、爪子、眼睛
    public static let all: [Breed] = [
        Breed("orange", "橘猫", "贪吃爱睡，容易犯懒", [0x5a2f14, 0xf6a445, 0xfff3df, 0xfff3df, 0xffc9b0, 0xe8766c, 0xfff3df, 0x8fbf4d], energy: 0.5, mood: 0.25) { $0.stripe = Tint(0xdd7f24) },
        Breed("tabby", "狸花猫", "身手最好，几乎不打滑", [0x2f261d, 0xb39a7a, 0xe9dcc6, 0xefe5d3, 0xd9a796, 0xb9685c, 0xa58b6a, 0xc9c343], energy: 0.75, mood: 0.1) { $0.stripe = Tint(0x5a4733) },
        Breed("cow", "奶牛猫", "精力旺盛，爱抽风", [0x26262b, 0xffffff, 0xffffff, 0xffffff, 0xf5b8b8, 0xef8f95, 0xffffff, 0xe3b92f], energy: 0.92, mood: 0.2) {
            let k = Tint(0x2f3036); $0.capL = k; $0.capR = k; $0.capGap = 7; $0.spots = [k, k]; $0.tail = k
        },
        Breed("calico", "三花猫", "有点傲娇，心情变得快", [0x3d2a20, 0xfffaf2, 0xfffaf2, 0xfffaf2, 0xf7bdb0, 0xee8f86, 0xfffaf2, 0x74b06a], energy: 0.6, mood: -0.05) {
            let o = Tint(0xf0953c), k = Tint(0x3b3433); $0.capL = o; $0.capR = k; $0.capGap = 9; $0.spots = [o, k]; $0.tail = k; $0.tip = o; $0.moody = 1.8
        },
        Breed("ragdoll", "布偶猫", "特别黏人，跟得最紧", [0x4a3d38, 0xfbf5ec, 0xffffff, 0xffffff, 0xd9b3a8, 0xe39a98, 0xffffff, 0x5aa7e8], energy: 0.5, mood: 0.55) {
            let c = Tint(0xa08d80); $0.capL = c; $0.capR = c; $0.capGap = 9; $0.ears = Tint(0x7d6b61); $0.saddle = Tint(0xe2d3c2); $0.tail = Tint(0x8d7a6e); $0.fluffy = true
        },
        Breed("siamese", "暹罗猫", "是个话痨，报信最积极", [0x33241d, 0xf1e2c8, 0xf8efdd, 0x5a4034, 0x8d6a5c, 0x2b1c17, 0x4c352b, 0x58b4ee], energy: 0.72, mood: 0.3) {
            $0.leg = Tint(0xd9c3a4); $0.mask = Tint(0x5a4034); $0.ears = Tint(0x4c352b); $0.tail = Tint(0x4c352b); $0.slim = true
        },
        Breed("blue", "英短蓝猫", "稳重，慢悠悠", [0x2e3540, 0x8d9bad, 0xa3afbe, 0xa3afbe, 0xc5a5ac, 0x5d6878, 0x8391a4, 0xf0a02c], energy: 0.42, mood: 0.2) { $0.chubby = true },
        Breed("black", "黑猫", "天生夜猫，越晚越精神", [0x0c0d11, 0x33353f, 0x3b3d48, 0x3e404c, 0x6f5560, 0x15161b, 0x2d2f38, 0xf2d338], energy: 0.55, mood: 0.1) { $0.rim = true; $0.nightOwl = true },
    ]
}
