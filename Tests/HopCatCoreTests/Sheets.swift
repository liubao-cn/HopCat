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
}
