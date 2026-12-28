import CoreGraphics
import Testing
@testable import HopCatCore

/// 把画面拼成图，给人看的。平时不跑：HOPCAT_SHEETS=目录 ./scripts/test.sh --filter Sheets
@Suite("Sheets", .enabled(if: sheetDir != nil)) struct Sheets {
    @Test func breeds() {
        let poses: [(Pose, Look)] = [(.sit, Look()), (.run(0, 0.8), Look()), (.run(0.5, 0.8), Look()), (.air, Look()), (.skid, { var l = Look(); l.eyes = .wide; return l }()), (.groom, { var l = Look(); l.eyes = .closed; l.armInFront = true; return l }()), (Pose.sit.with([.ear: 0.9]), { var l = Look(); l.eyes = .angry; return l }()), (.sit, { var l = Look(); l.eyes = .happy; l.headphones = true; return l }()), (.sit, { var l = Look(); l.eyes = .dizzy; return l }()), (Pose.sit.with([.ear: 0.85]), { var l = Look(); l.turnedAway = true; return l }())]
        SheetKit.save(SheetKit.canvas(poses.count * 150, Breed.all.count * 125, 1) { g in for (r, b) in Breed.all.enumerated() { for (c, p) in poses.enumerated() { g.saveGState(); g.translateBy(x: CGFloat(c) * 150 + 72, y: CGFloat(r) * 125 + 114); CatArt.draw(g, p.0, b, p.1); g.restoreGState() } } }, "breeds")
    }
    /// README 里的八个品种
    @Test func lineup() {
        let faces: [(Pose, Eyes)] = [(.sit, .normal), (.sit, .happy), (Pose.sit.with([.mouth: 1, .hdr: -0.1]), .closed), (.sit, .normal), (.sit, .happy), (.sit, .normal), (Pose.sit.with([.eyeOpen: 0.5]), .normal), (.sit, .normal)]
        SheetKit.save(SheetKit.canvas(8 * 118 + 12, 146, 2, clear: true) { g in for (i, b) in Breed.all.enumerated() { var l = Look(); l.eyes = faces[i].1; g.saveGState(); g.translateBy(x: CGFloat(i) * 118 + 70, y: 136); g.scaleBy(x: 1.2, y: 1.2); CatArt.draw(g, faces[i].0, b, l); g.restoreGState() } }, "breeds-lineup")
    }
    @Test func motion() {
        for side in [Side.left, .bottom, .right] {
            let r = Rig(side); r.brain.temperLock = .calm; r.stay(4, 1); SheetKit.film(r, "flick-\(side)", frames: 132, every: 4, cols: 11) { r.go(4 + 12 * smooth($0 / 0.3)) }
            r.leave(); r.run(1.5); r.brain.badges(["软件2": 1], front: nil); SheetKit.film(r, "report-\(side)", frames: 330, every: 10, cols: 11) { _ in }
        }
        let r = Rig(.left); r.brain.swingPivot = CGPoint(x: 1400, y: 30); r.brain.playing(true); SheetKit.film(r, "swing", frames: 330, every: 15, cols: 11) { _ in }
    }

    /// 溜出去逛一趟
    @Test func roaming() {
        let wins = [WindowBox(id: 1, app: "备忘录", frame: CGRect(x: 300, y: 250, width: 500, height: 300)), WindowBox(id: 2, app: "微信", frame: CGRect(x: 1000, y: 420, width: 600, height: 400)), WindowBox(id: 3, app: "终端", frame: CGRect(x: 700, y: 700, width: 500, height: 300))]
        let full = [WindowBox(id: 9, app: "终端", frame: CGRect(x: 57, y: 30, width: 1863, height: 1050))], area = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        for (name, w) in [("roam", wins), ("roam-low", full)] {
            let r = Rig(.left); r.brain.ledges = Ledges.find(w, screen: area, menuBar: 30, keepOut: CGRect(x: 0, y: 0, width: 90, height: 1080)); r.pointer = CGPoint(x: 900, y: 1000); r.brain.free = true; r.brain.menuIcons = [MenuIcon(x: 700, app: "甲"), MenuIcon(x: 1100, app: "乙"), MenuIcon(x: 1450, app: "丙")]
            SheetKit.film(r, name, frames: 120 * 60, every: 54, cols: 19, cell: 105, windows: w) { _ in }
            r.brain.free = false; SheetKit.film(r, name + "-flee", frames: 60, every: 4, cols: 15, cell: 105, windows: w) { _ in }
        }
    }
}

extension Sheets {
    /// 吃喝拉撒和撒欢，一件事一张
    @Test func living() {
        let wins = [WindowBox(id: 1, app: "备忘录", frame: CGRect(x: 300, y: 250, width: 500, height: 300)), WindowBox(id: 2, app: "微信", frame: CGRect(x: 1000, y: 420, width: 600, height: 400))], area = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        for (side, breed) in [(Side.left, "blue"), (.bottom, "orange")] {
            for act in Act.allCases {
                let r = Rig(side), b = r.brain; b.breed = .named(breed); b.temperLock = .calm; b.size = 60; b.ledges = Ledges.find(wins, screen: area, menuBar: 30, keepOut: .zero); r.pointer = CGPoint(x: 900, y: 600); if act == .eat { b.hungry = true }; r.run(2); b.perform(act)
                SheetKit.film(r, "life-\(act.rawValue)-\(side)", frames: act == .race ? 780 : act == .roll ? 760 : 1080, every: act == .race ? 13 : 24, cols: act == .race ? 15 : 12, cell: 140, windows: wins) { _ in }
            }
        }
        let r = Rig(.left), b = r.brain; b.size = 60; b.swingPivot = CGPoint(x: 1050, y: 30); b.playing(true); SheetKit.film(r, "life-swing", frames: 300, every: 25, cols: 12, cell: 200) { t in if t > 1.5, t < 1.51 { b.remote("音量 45%") } }
    }
}

extension Sheets {
    /// 饿了叼着碗探头，三个方位，不同花色
    @Test func hungry() {
        for (side, ids) in [(Side.left, ["blue", "black", "ragdoll"]), (.bottom, ["orange", "siamese", "cow"]), (.right, ["tabby", "calico", "blue"])] {
            let r = Rig(side), b = r.brain; b.size = 60; b.temperLock = .calm; r.pointer = CGPoint(x: 900, y: 500); b.hungry = true; r.run(2); var n = 0
            SheetKit.film(r, "hungry-\(side)", frames: 360, every: 120, cols: 3, cell: 170) { _ in b.breed = .named(ids[min(n / 120, 2)]); n += 1 }
        }
    }
}

extension Sheets {
    /// README 里的「它的一天」
    @Test func moments() {
        let picks: [(Act, String, (Brain) -> Bool)] = [(.eat, "orange", { ($0.life?.t ?? 0) > 2.2 }), (.tantrum, "calico", { ($0.life?.t ?? 0) > 2.06 }), (.poop, "blue", { ($0.life?.t ?? 0) > 3.7 && $0.life?.act == .poop }), (.poop, "blue", { ($0.mat?.sand ?? 0) > 0.55 }), (.race, "cow", { $0.leg?.wall == .bottom && $0.grounded && ($0.life?.u ?? 0) > 0.4 }), (.roll, "ragdoll", { ($0.life?.t ?? 0) > 1.3 })]
        SheetKit.save(SheetKit.canvas(picks.count * 172 + 20, 120, 2, clear: true) { g in
            for (i, p) in picks.enumerated() {
                let r = Rig(.left), b = r.brain; b.breed = .named(p.1); b.size = 88; b.temperLock = .calm; b.ledges = Ledges.find([WindowBox(id: 1, app: "甲", frame: CGRect(x: 300, y: 250, width: 900, height: 300))], screen: r.sim.screen, menuBar: 30, keepOut: .zero); r.pointer = CGPoint(x: 900, y: 700); r.run(1); b.perform(p.0); var n = 0; while !p.2(b), n < 3000 { r.tick(); n += 1 }
                let c = b.mat.map { CGPoint(x: $0.at.x, y: $0.at.y) } ?? b.feet; g.saveGState(); g.translateBy(x: CGFloat(i) * 172 + 82 + (p.0 == .race ? 26 : 0) - c.x, y: 100 - c.y); Scene.draw(g, b); g.restoreGState()
            }
        }, "life")
    }
}

extension Sheets {
    private var wins: [WindowBox] { [WindowBox(id: 1, app: "备忘录", frame: CGRect(x: 300, y: 250, width: 500, height: 300)), WindowBox(id: 2, app: "微信", frame: CGRect(x: 1000, y: 420, width: 600, height: 400))] }
    private func rig(_ side: Side, _ breed: String, _ size: CGFloat = 60) -> Rig { let r = Rig(side), b = r.brain; b.breed = .named(breed); b.size = size; b.temperLock = .calm; b.yard = Yard(id: "主", screen: r.sim.screen, menuBar: 30, windows: wins, keepOut: .zero); r.pointer = CGPoint(x: 900, y: 700); r.run(1.5); return r }

    /// 拎起来、甩、放到窗口上、坐着、拖窗口
    @Test func carrying() {
        for (side, breed) in [(Side.left, "orange"), (.bottom, "blue")] {
            let r = rig(side, breed), b = r.brain, a = b.head; r.pointer = a; r.run(0.2); b.grab()
            SheetKit.film(r, "carry-\(side)", frames: 780, every: 20, cols: 13, cell: 150, windows: wins) { t in
                if t < 0.7 { let u = smooth(t / 0.7); r.pointer = CGPoint(x: a.x + (1200 - a.x) * u, y: a.y + (330 - a.y) * u) } else if t < 2 { r.pointer = CGPoint(x: 1200 + sin((t - 0.7) * 8) * 70, y: 330) } else if t < 2.5 { r.pointer = CGPoint(x: 1200, y: 356) } else if b.isHeld { b.drop(); r.pointer = CGPoint(x: 900, y: 900) } else if t > 4.6 { b.ride(wins[1].frame.offsetBy(dx: (t - 4.6) * 420, dy: 0)) }
            }
        }
        let r = rig(.left, "cow"), b = r.brain, a = b.head; r.pointer = a; r.run(0.2); b.grab(); SheetKit.film(r, "fall", frames: 330, every: 11, cols: 15, cell: 150, windows: wins) { t in if t < 0.8 { let u = smooth(t / 0.8); r.pointer = CGPoint(x: a.x + (860 - a.x) * u, y: a.y + (640 - a.y) * u) } else if b.isHeld { b.drop() } }
    }
    @Test func teasing() {
        for (side, breed) in [(Side.left, "tabby"), (.bottom, "ragdoll")] { let r = rig(side, breed), b = r.brain; b.wand = true; SheetKit.film(r, "wand-\(side)", frames: 900, every: 15, cols: 15, cell: 190, windows: wins) { t in r.pointer = CGPoint(x: 820 + sin(t * 0.9) * 200, y: 760 + cos(t * 1.3) * 60) } }
    }
    @Test func swapping() {
        for (side, old, new) in [(Side.left, "orange", "siamese"), (.bottom, "blue", "calico")] { for (i, p) in Plot.allCases.enumerated() { let r = rig(side, old), b = r.brain; b.plot = p; b.swap(to: .named(new)); SheetKit.film(r, "swap-\(side)-\(i)", frames: 680, every: 17, cols: 14, cell: 190) { _ in } } }
    }
    @Test func wearing() {
        let look: [(Outfit, String)] = [(.party, "orange"), (.scarf, "cow"), (.rabbit, "blue"), (.witch, "black"), (.santa, "siamese"), (.scarf, "ragdoll")]
        SheetKit.save(SheetKit.canvas(look.count * 150, 330, 2) { g in for (i, (o, id)) in look.enumerated() { var l = Look(); l.wear = o; let x = CGFloat(i) * 150 + 75; g.saveGState(); g.translateBy(x: x, y: 140); CatArt.draw(g, .sit, .named(id), l); g.restoreGState(); g.saveGState(); g.translateBy(x: x, y: 232); CatArt.portrait(g, .named(id), l); g.restoreGState(); g.saveGState(); g.translateBy(x: x - 10, y: 320); g.scaleBy(x: 0.46, y: 0.46); CatArt.draw(g, .run(0.2, 0.4), .named(id), l); g.restoreGState() } }, "wear")
    }
    @Test func gifts() {
        let all = Gift.allCases; SheetKit.save(SheetKit.canvas(9 * 70, 3 * 70 + 40, 3) { g in for (i, k) in all.enumerated() { g.saveGState(); g.translateBy(x: CGFloat(i % 9) * 70 + 35, y: CGFloat(i / 9) * 70 + 35); g.scaleBy(x: 1.5, y: 1.5); GiftArt.draw(g, k); g.restoreGState(); g.saveGState(); g.translateBy(x: CGFloat(i) * 24 + 14, y: 230); g.scaleBy(x: 0.56, y: 0.56); GiftArt.draw(g, k); g.restoreGState() } }, "gifts")
        for (side, id, k) in [(Side.left, "orange", Gift.letter), (.bottom, "siamese", .bug), (.right, "cow", .note)] { let r = rig(side, id), b = r.brain; b.bring(k, from: "微信"); SheetKit.film(r, "gift-\(side)", frames: 480, every: 60, cols: 8, cell: 170) { t in if t > 2.9, t < 2.91 { b.tap(.gift) } } }
    }
    @Test func typing() {
        for (side, id) in [(Side.left, "blue"), (.bottom, "orange"), (.right, "cow")] { let r = rig(side, id), b = r.brain; var n = 0; SheetKit.film(r, "type-\(side)", frames: 216, every: 9, cols: 12, cell: 130) { _ in n += 1; if n % 20 == 0 { b.typed(1) } } }
        let r = rig(.left, "calico"), b = r.brain; b.move(to: .window(app: "微信", at: 0.5)); r.run(3); var n = 0; SheetKit.film(r, "type-window", frames: 216, every: 9, cols: 12, cell: 130, windows: wins) { _ in n += 1; if n % 20 == 0 { b.typed(1) } }
        let q = rig(.left, "black"), c = q.brain; c.yard = Yard(id: "主", screen: q.sim.screen, menuBar: 30, windows: [WindowBox(id: 3, app: "终端", frame: CGRect(x: 100, y: 30, width: 1700, height: 1000))], keepOut: .zero); c.move(to: .window(app: "终端", at: 0.5)); q.run(3); n = 0; SheetKit.film(q, "type-zlow", frames: 216, every: 9, cols: 12, cell: 130, windows: [WindowBox(id: 3, app: "终端", frame: CGRect(x: 100, y: 30, width: 1700, height: 1000))]) { _ in n += 1; if n % 20 == 0 { c.typed(1) } }
    }
}

extension Sheets {
    /// README 里的「能上手玩的」
    @Test func playing() {
        let win = [WindowBox(id: 2, app: "微信", frame: CGRect(x: 1000, y: 420, width: 600, height: 400))]
        func make(_ id: String, _ setup: (Rig) -> Void) -> Rig { let r = Rig(.left), b = r.brain; b.breed = .named(id); b.size = 88; b.temperLock = .calm; b.yard = Yard(id: "主", screen: r.sim.screen, menuBar: 30, windows: win, keepOut: .zero); r.pointer = CGPoint(x: 900, y: 700); r.run(1.5); setup(r); return r }
        let held = make("orange") { r in r.pointer = r.brain.head; r.run(0.1); r.brain.grab(); r.pointer = CGPoint(x: 800, y: 500); r.run(1.6); r.run(0.32) { t in r.pointer = CGPoint(x: 800 + t * 150, y: 500) } }
        let wand = make("tabby") { r in r.brain.wand = true; var n = 0; while !(r.brain.looseStep == .grab && (r.brain.loose?.t ?? 0) > 0.3), n < 3000 { r.pointer = CGPoint(x: 820 + sin(CGFloat(n) / 140) * 120, y: 700); r.tick(); n += 1 } }
        let ride = make("cow") { r in r.pointer = r.brain.head; r.run(0.1); r.brain.grab(); r.pointer = CGPoint(x: 1200, y: 330); r.run(1.2); r.brain.drop(); r.pointer = CGPoint(x: 900, y: 1000); r.run(1); r.run(0.7) { t in r.brain.ride(win[0].frame.offsetBy(dx: t * 420, dy: 0)) } }
        let swap = make("blue") { r in r.brain.plot = .noses; r.brain.swap(to: .named("ragdoll")); r.run(2.2) }
        let gift = make("siamese") { r in r.brain.bring(.letter, from: "微信"); r.run(3) }, party = make("calico") { r in r.brain.outfit = .party; r.pointer = r.brain.head; r.run(0.1); r.brain.grab(); r.pointer = CGPoint(x: 1200, y: 330); r.run(1.2); r.brain.drop(); r.pointer = CGPoint(x: 900, y: 1000); r.run(1.2) }
        let spots: [(Rig, CGFloat, CGPoint)] = [(held, 130, CGPoint(x: held.brain.feet.x, y: held.brain.feet.y + 4)), (wand, 150, CGPoint(x: wand.brain.feet.x, y: wand.brain.feet.y + 4)), (ride, 170, CGPoint(x: ride.brain.feet.x - 4, y: ride.brain.feet.y + 20)), (swap, 250, CGPoint(x: swap.brain.mat!.at.x, y: swap.brain.mat!.at.y + 14)), (gift, 110, CGPoint(x: gift.brain.head.x - 4, y: gift.brain.head.y + 78)), (party, 130, CGPoint(x: party.brain.feet.x, y: party.brain.feet.y + 12))]
        SheetKit.save(SheetKit.canvas(Int(spots.reduce(0) { $0 + $1.1 }), 212, 2, clear: true) { g in
            var x: CGFloat = 0
            for (r, w, c) in spots { g.saveGState(); g.clip(to: CGRect(x: x, y: 0, width: w, height: 212)); g.translateBy(x: x + w / 2 - c.x, y: 186 - c.y); if r === ride { g.setFillColor(CGColor(gray: 0.8, alpha: 1)); g.fill(CGRect(x: c.x - 80, y: r.brain.feet.y, width: 160, height: 13)) }; Scene.draw(g, r.brain); if Scene.sideCenter(r.brain) != nil { Scene.drawSide(g, r.brain) }; g.restoreGState(); x += w }
        }, "play")
    }
}
