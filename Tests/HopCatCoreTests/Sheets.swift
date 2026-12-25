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
