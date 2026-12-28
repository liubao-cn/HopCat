import CoreGraphics
import Testing
@testable import HopCatCore

private let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
private func box(_ id: Int, _ app: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> WindowBox { WindowBox(id: id, app: app, frame: CGRect(x: x, y: y, width: w, height: h)) }
private let wins = [box(1, "备忘录", 300, 250, 500, 300), box(2, "微信", 1000, 420, 600, 400), box(4, "日历", 1300, 120, 400, 200)]
private func yard(_ w: [WindowBox]) -> Yard { Yard(id: "主", screen: screen, menuBar: 30, windows: w, keepOut: .zero) }
private func rig(_ side: Side = .left, seed: UInt64 = 7, _ w: [WindowBox] = wins) -> Rig { let r = Rig(side, seed: seed), b = r.brain; b.yard = yard(w); b.temperLock = .calm; r.pointer = CGPoint(x: 900, y: 1000); r.run(1); return r }
/// 从现在的位置拎起来，带到某处，停一下再松手
private func carry(_ r: Rig, to p: CGPoint, _ seconds: CGFloat = 0.7, hold: CGFloat = 0.3) {
    let b = r.brain, a = b.head; r.pointer = a; r.run(0.1); b.grab(); #expect(b.isHeld)
    r.run(seconds) { t in let u = smooth(t / seconds); r.pointer = CGPoint(x: a.x + (p.x - a.x) * u, y: a.y + (p.y - a.y) * u) }; r.pointer = p; r.run(hold); b.drop()
}
private let away = CGPoint(x: 900, y: 1000)

@Suite("拎起来换地方") struct CarryTests {
    @Test("拎着的时候软成一长条，头跟着鼠标，身子往下坠，左右甩会晃", arguments: Side.allCases) func dangles(side: Side) {
        let r = rig(side), b = r.brain; r.pointer = b.head; r.run(0.1); b.grab(); r.pointer = CGPoint(x: 900, y: 400); r.run(2); let k = b.scale
        #expect(hypot(b.head.x - 900, b.head.y - 400) < 40 * k); #expect(b.feet.y - 400 > 118 * k); #expect(b.pose[.hipy] - b.pose[.chy] > 45); let calm = abs(b.pose[.hipx]); var most: CGFloat = 0
        r.run(1.5) { t in r.pointer = CGPoint(x: 900 + sin(t * 9) * 160, y: 400); most = max(most, abs(b.pose[.hipx])) }; #expect(calm < 6 && most > 14, "\(calm) \(most)"); #expect(b.pose.v.allSatisfy(\.isFinite) && b.feet.x.isFinite)
    }
    @Test("放在窗口边上就坐在那儿，一直待着，不耗电", arguments: Side.allCases) func sits(side: Side) {
        let r = rig(side), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.run(1.2); #expect(b.seat == 2 && abs(b.feet.y - 420) < 1 && abs(b.feet.x - 1200) < 6); guard case .window("微信", let at) = b.nest else { Issue.record("没记住住在哪：\(String(describing: b.nest))"); return }; #expect(abs(at - 1.0 / 3) < 0.02)
        r.pointer = away; r.run(50); #expect(b.seat == 2); var still = 0; r.run(10) { _ in if b.canRest { still += 1 } }; #expect(still > 1050, "\(still)")
    }
    @Test("放在半空就往下掉，掉到下面的窗口边上；下面什么都没有就落到屏幕底边") func falls() {
        let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1450, y: 330)); r.run(1.5); #expect(b.seat == 2)
        carry(r, to: CGPoint(x: 900, y: 500)); r.run(1.6); #expect(b.looseStep == .stay && b.seat == nil && abs(b.feet.y - 1080) < 1); guard case .floor = b.nest else { Issue.record("\(String(describing: b.nest))"); return }
    }
    @Test("放到屏幕侧边就躲在边后面探头", arguments: [Side.left, .bottom]) func wall(side: Side) { let r = rig(side), b = r.brain; carry(r, to: CGPoint(x: 1908, y: 500)); r.pointer = away; r.run(1.5); #expect(b.walled && b.peek > 0.8 && b.head.x > 1880); if case .wall(_, let right, _) = b.nest { #expect(right) } else { Issue.record("\(String(describing: b.nest))") } }
    @Test("放回程序坞就回家", arguments: Side.allCases) func home(side: Side) {
        let r = rig(side), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.run(1); let s = r.sim.state(); carry(r, to: s.point(s.icons[6].along, 30)); r.pointer = away; r.run(2); #expect(b.mode == .hide && b.nest == nil && b.peek > 0.8 && abs(b.along - s.icons[6].along) < 40)
    }
    @Test("甩出去也不会飞出屏幕") func thrown() {
        for i in 0..<16 {
            let r = rig(seed: UInt64(i + 2)), b = r.brain, a = CGFloat(i) / 16 * 2 * .pi; r.pointer = b.head; r.run(0.1); b.grab(); r.run(0.5) { _ in r.pointer = CGPoint(x: 900, y: 500) }; r.run(0.12) { t in r.pointer = CGPoint(x: 900 + cos(a) * 3000 * t, y: 500 + sin(a) * 3000 * t) }; b.drop()
            r.run(4) { _ in #expect(b.feet.x > -30 && b.feet.x < 1950 && b.feet.y < 1090 && b.feet.y > -260, "\(i) \(b.feet)") }; #expect(b.looseStep == .stay || b.walled || b.mode == .hide, "\(i) \(b.mode)")
        }
    }
    @Test("你拖那个窗口，它坐在上面跟着走；窗口变宽了也还在原来的比例上") func rides() {
        let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.pointer = away; r.run(1.5); var f = wins[1].frame, windy = false
        r.run(1) { t in f.origin = CGPoint(x: 1000 - t * 500, y: 420 + t * 200); b.ride(f); #expect(abs(b.feet.y - f.minY) < 1 && abs(b.feet.x - f.minX - 200) < 3); windy = windy || b.windy }; #expect(windy)
        b.yard = yard([wins[0], box(2, "微信", f.minX, f.minY, 600, 400)]); r.run(2); #expect(b.seat == 2 && !b.windy && abs(b.feet.x - f.minX - 200) < 3); f.size.width = 900; b.ride(f); r.run(0.1); #expect(abs(b.feet.x - f.minX - 300) < 6)
    }
    @Test("窗口被挡住就躲到后面回程序坞；露出来又回去。中间不悬空") func covered() {
        let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.pointer = away; r.run(3); b.yard = yard([box(9, "浏览器", 900, 200, 900, 700)] + wins); var t: CGFloat = 0; while b.mode == .loose, t < 2 { r.tick(); t += r.dt }; #expect(t < 0.5); r.run(3); #expect(b.mode == .hide && b.peek > 0.8 && b.nest != nil)
        b.yard = yard(wins); r.run(2.5); #expect(b.seat == 2 && abs(b.feet.y - 420) < 1)
    }
    @Test("窗口关了，它掉下去，过一会儿回程序坞") func closed() { let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.pointer = away; r.run(3); b.yard = yard([wins[0], wins[2]]); r.run(0.5); #expect(b.feet.y > 460 || b.mode == .hide); r.run(3); #expect(b.mode == .hide && b.peek > 0.8) }
    @Test("住在窗口上时：来消息去报信，报完回来；你用程序坞它不动；饿了回程序坞叼碗") func priorities() {
        let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.pointer = away; r.run(3); r.stay(5, 2); #expect(b.seat == 2); r.pointer = away; r.run(1); b.badges(["软件2": 1], front: nil); r.run(4.5); #expect(b.mode == .report && b.current == 2); r.run(11); #expect(b.seat == 2)
        b.hungry = true; r.run(4); #expect(b.holdsBowl); b.feed(); r.run(13); #expect(b.seat == 2); b.move(to: nil); r.run(3); #expect(b.mode == .hide && b.nest == nil)
    }
    @Test("住在窗口上又饿了，叼着碗在程序坞等的时候也能歇着，不白耗电") func hungryRests() { let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.pointer = CGPoint(x: 900, y: 500); r.run(2); b.hungry = true; r.run(4); #expect(b.holdsBowl && b.nest != nil); var still = 0; r.run(10) { _ in if b.canRest { still += 1 } }; #expect(still > 1050, "\(still)") }
    @Test("切到别的桌面，它马上收起来，不表演掉下去；切回来又在") func spaces() {
        let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.pointer = away; r.run(3); b.spaceChanged(); b.yard = yard([]); var low: CGFloat = 0; r.run(0.4) { _ in if b.mode == .loose { low = max(low, b.feet.y) } }; #expect(b.mode == .hide && low < 425); b.yard = yard(wins); r.run(3); #expect(b.seat == 2)
        carry(r, to: CGPoint(x: 900, y: 700)); r.pointer = away; r.run(2); b.spaceChanged(); r.run(1); #expect(b.looseStep == .stay)   // 蹲在屏幕底边的不用动
    }
    @Test("屏幕换了分辨率或者拔掉了，它跟着挪，或者先回程序坞") func displays() {
        let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 900, y: 700)); r.pointer = away; r.run(2); b.yard = Yard(id: "主", screen: CGRect(x: 0, y: 0, width: 1280, height: 720), menuBar: 30, windows: [], keepOut: .zero); r.run(0.2); #expect(b.looseStep == .stay && abs(b.feet.y - 720) < 1 && b.feet.x < 1280 && b.feet.x > 500); b.yard = Yard(id: "另一块", screen: screen, menuBar: 30, windows: [], keepOut: .zero); r.run(3); #expect(b.mode == .hide && b.nest != nil)
        let q = rig(), c = q.brain; carry(q, to: CGPoint(x: 1908, y: 800)); q.pointer = away; q.run(2); #expect(c.walled); c.yard = Yard(id: "主", screen: CGRect(x: 0, y: 0, width: 1280, height: 720), menuBar: 30, windows: [], keepOut: .zero); q.run(0.5); #expect(c.walled && c.head.x < 1290 && c.head.x > 1240 && c.head.y < 700)
    }
    @Test("在窗口上也能摸、能戳；路过随手点一下不接") func touch() {
        let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.pointer = away; r.run(3); let h = b.head; r.pointer = h; r.run(0.15); #expect(b.spot(at: h) == nil); r.run(0.4); #expect(b.spot(at: h) == .cat); b.tap(.cat); #expect(b.takeCues().contains { $0.cue == .hi }); r.run(1.5) { t in r.pointer = CGPoint(x: h.x + sin(t * 9) * 11, y: h.y) }; #expect(b.purring && b.seat == 2)
    }
    @Test("重启后搬回原来住的地方；软件没开就先待在程序坞") func remembers() { let r = rig(), b = r.brain; b.move(to: .window(app: "日历", at: 0.5)); r.run(3); #expect(b.seat == 4 && abs(b.feet.x - 1500) < 3); let q = rig(), c = q.brain; c.move(to: .window(app: "没开的软件", at: 0.5)); q.run(4); #expect(c.mode == .hide && c.peek > 0.8) }
}

@Suite("逗猫棒") struct WandTests {
    @Test("羽毛在哪它往哪扑，扑得到；松手就收，两秒多就回家", arguments: Side.allCases) func plays(side: Side) {
        for s in 1...5 as ClosedRange<UInt64> {
            let r = rig(side, seed: s * 13), b = r.brain; b.wand = true; r.run(10) { t in r.pointer = CGPoint(x: 820 + sin(t * 0.9) * 260, y: 560 + cos(t * 1.3) * 120); #expect(b.feet.y < 1090 && b.feet.y > -200 && b.feet.x > -20 && b.feet.x < 1940) }
            #expect(b.catches >= 2, "\(side) \(s)：\(b.catches)"); b.wand = false; #expect(b.feather == nil); r.pointer = away; r.run(2.6); #expect(b.mode == .hide && b.nest == nil, "\(side) \(s) \(b.mode) \(String(describing: b.looseStep))")
        }
    }
    @Test("玩着的时候不管程序坞，也不去报信；收起来以后补报") func focus() { let r = rig(), b = r.brain; b.wand = true; r.pointer = CGPoint(x: 700, y: 500); r.run(2); b.badges(["软件2": 1], front: nil); r.run(3) { t in r.pointer = CGPoint(x: 700 + sin(t) * 200, y: 500); #expect(b.mode == .loose) }; b.wand = false; r.pointer = away; r.run(7); #expect(b.mode == .report) }
    @Test("玩久了会累，趴下只伸爪子够；歇一会儿又有劲") func tired() { let r = rig(), b = r.brain; b.wand = true; var tired = 0; r.run(80) { t in r.pointer = CGPoint(x: 820 + sin(t * 0.9) * 260, y: 700); if b.tired { tired += 1 } }; #expect(tired > 600) }
    @Test("本来住在窗口上的，玩完回窗口上去") func returns() { let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.run(2); b.wand = true; r.run(5) { t in r.pointer = CGPoint(x: 820 + sin(t) * 260, y: 560) }; b.wand = false; r.pointer = away; r.run(6); #expect(b.seat == 2) }
}

@Suite("换猫") struct SwapTests {
    @Test("两只猫碰个面再交班，六秒内收场，留下的是新猫", arguments: Side.allCases, Plot.allCases) func meets(side: Side, plot: Plot) {
        let r = rig(side), b = r.brain; b.breed = .named("orange"); b.plot = plot; b.swap(to: .named("siamese")); #expect(b.breed.id == "siamese"); var both = 0, close: CGFloat = 999
        r.run(6.4) { _ in if let g = b.guest, b.mode == .meet { both += 1; #expect(g.breed.id == "orange"); if g.shown > 0.9 { close = min(close, hypot(g.feet.x - b.feet.x, g.feet.y - b.feet.y)) } } }; #expect(both > 300 && close < 1.2 * b.size, "\(both) \(close)"); #expect(b.mode == .hide && b.guest == nil && b.mat == nil && b.breed.id == "siamese")
    }
    @Test("一口气点好几个品种也不乱；过场时你碰程序坞，新猫马上跟上") func hurried() {
        let r = rig(), b = r.brain; for id in ["cow", "black", "blue", "tabby", "calico"] { b.swap(to: .named(id)); r.run(0.7) }; r.run(7); #expect(b.breed.id == "calico" && b.mode == .hide && b.guest == nil && b.mat == nil)
        b.swap(to: .named("orange")); r.run(1.8); #expect(b.mode == .meet); #expect(r.settle(5) < 1.2); r.run(0.6); #expect(b.guest == nil && b.mat == nil)
    }
    @Test("不在程序坞的时候换，就在原地换，不搬家；选了同一只什么都不发生") func elsewhere() { let r = rig(), b = r.brain; carry(r, to: CGPoint(x: 1200, y: 372)); r.pointer = away; r.run(2); b.swap(to: .named("black")); r.run(1); #expect(b.seat == 2 && b.breed.id == "black" && b.guest == nil); let q = rig(), c = q.brain; c.swap(to: c.breed); q.run(1); #expect(c.mode == .hide && c.guest == nil) }
}

@Suite("新玩法一起乱来") struct LooseMonkey {
    @Test("随机拎、扔、逗、换猫、送礼物、关窗口：不卡死、不出界、不留东西", arguments: Side.allCases) func monkey(side: Side) {
        let r = rig(side), b = r.brain; b.swingPivot = CGPoint(x: 1050, y: 30); var seed: UInt64 = 5; func rand() -> CGFloat { seed = seed &* 16807 % 2147483647; return CGFloat(seed) / 2147483647 }; var goal = away
        for round in 0..<60 {
            b.size = 34 + rand() * 42
            for _ in 0..<420 {
                let e = rand(); if e < 0.006 { b.grab() } else if e < 0.012 { b.drop() } else if e < 0.015 { b.wand.toggle() } else if e < 0.017 { b.swap(to: Breed.all[Int(rand() * 8)]) } else if e < 0.019 { b.bring(Gift.allCases[Int(rand() * CGFloat(Gift.allCases.count))], from: "甲") } else if e < 0.023 { b.yard = yard(rand() < 0.3 ? [] : rand() < 0.5 ? Array(wins.dropFirst()) : wins) } else if e < 0.026 { b.free.toggle() } else if e < 0.03 { b.perform(Act.allCases[Int(rand() * 6)]) } else if e < 0.032 { b.playing(!b.headphones) } else if e < 0.036 { b.badges(rand() < 0.5 ? ["软件2": Int(rand() * 5)] : [:], front: nil) } else if e < 0.05 { goal = rand() < 0.3 ? r.sim.state().point(r.sim.rest(rand() * 19), 30) : CGPoint(x: rand() * 1920, y: rand() * 1080) } else if e < 0.053, let p = r.pointer, let s = b.spot(at: p) { b.tap(s) } else if e < 0.056 { b.typed(3) } else if e < 0.058 { b.hungry.toggle() } else if e < 0.06, let id = b.seat, let w = wins.first(where: { $0.id == id }) { b.ride(w.frame.offsetBy(dx: rand() * 300 - 150, dy: rand() * 100)) }
                let p = r.pointer ?? goal; r.pointer = CGPoint(x: p.x + (goal.x - p.x) * 0.06, y: p.y + (goal.y - p.y) * 0.06); r.tick()
                #expect(b.feet.x.isFinite && b.feet.y.isFinite && b.pose.v.allSatisfy(\.isFinite) && b.fade.isFinite && b.spin.isFinite && b.tilt.isFinite); if ![.swing, .hide].contains(b.mode) { #expect(screen.insetBy(dx: -90, dy: -90).union(CGRect(x: 0, y: 0, width: 1920, height: 1400)).contains(b.feet), "\(b.mode) \(String(describing: b.looseStep)) \(b.feet)") }
            }
            b.drop(); b.wand = false; b.move(to: nil); b.playing(false); b.hungry = false; b.need = nil; b.free = false; b.queue = []; b.yard = yard(wins); r.leave(); r.run(26); #expect(b.mode == .hide && b.mat == nil && b.life == nil && b.guest == nil && b.loose == nil && b.feather == nil, "\(round): \(b.mode) \(String(describing: b.looseStep))"); if round % 6 == 0 { r.stay(5, 3); #expect(b.mode == .perch && b.current == 5, "\(round) \(b.mode)"); r.leave(); r.run(2) }
        }
    }
}
