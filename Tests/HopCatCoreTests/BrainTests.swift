import CoreGraphics
import Testing
@testable import HopCatCore

@Suite("跟着你挑软件") struct FollowTests {
    @Test("每个图标都落在名字气泡顶上，不挡图标、不挡名字、不戳进菜单栏", arguments: Side.allCases)
    func landing(side: Side) {
        let r = Rig(side), b = r.brain; b.temperLock = .calm
        for i in r.sim.names.indices {
            r.stay(CGFloat(i), 0.9)
            let s = r.sim.state(), label = b.systemLabel(i), icon = s.icons[i], c = s.point(icon.along, r.sim.margin + r.sim.pad + icon.size / 2)
            let tall: CGFloat = b.lowRoof ? 68 : 98, k = b.scale, body = CGRect(x: b.feet.x - 26 * k, y: b.feet.y - tall * k, width: 52 * k, height: tall * k)
            #expect(b.mode == .perch && b.current == i, "\(side) 第 \(i) 个：\(b.mode)/\(b.current)")
            #expect(abs(b.feet.y - label.minY) < 2 && label.minX...label.maxX ~= b.feet.x)
            #expect(!body.intersects(CGRect(x: c.x - icon.size * 0.43, y: c.y - icon.size * 0.43, width: icon.size * 0.86, height: icon.size * 0.86)), "挡住图标 \(i)")
            #expect(!body.intersects(label.insetBy(dx: 0, dy: 3).offsetBy(dx: 0, dy: 3)), "挡住名字 \(i)")
            #expect(body.minY >= s.menuBar, "戳进菜单栏 \(i)")
        }
    }

    @Test("图标多到快顶住菜单栏时，在最上面那个图标上趴着", arguments: [Side.left, .right]) func lowRoof(side: Side) {
        let r = Rig(side, icons: 26), b = r.brain; b.temperLock = .calm; r.stay(0, 1); #expect(b.lowRoof && b.feet.y - 68 * b.scale >= 30 && b.pose[.hdy] > -35); r.stay(4, 1); #expect(!b.lowRoof && b.pose[.hdy] < -60)
    }

    @Test("鼠标离开后就近躲回去", arguments: Side.allCases) func hides(side: Side) {
        let r = Rig(side)
        for k in [1, 6, 12, 19] as [CGFloat] {
            r.stay(k, 0.9); r.leave(); r.run(1.2)
            #expect(r.brain.mode == .hide)
            #expect(abs(r.brain.along - r.sim.rest(k)) < r.sim.cell * 1.3, "\(side) \(k)")
        }
    }

    @Test("鼠标从远处进来，半秒内到位", arguments: Side.allCases) func quickEntry(side: Side) {
        let r = Rig(side); r.brain.temperLock = .calm
        for k in [0, 5, 14, 19] as [CGFloat] { r.leave(); r.run(1.2); #expect(r.settle(k) < 0.5) }
    }

    @Test("猛划急停后很快站稳", arguments: TemperID.allCases) func settles(t: TemperID) {
        let r = Rig(.left), b = r.brain; b.temperLock = t
        r.stay(2, 1); r.run(0.3) { r.go(2 + 14 * smooth($0 / 0.3)) }; #expect(r.settle(16) < 1.4)
        r.stay(8, 1); r.run(0.12) { r.go(8 + smooth($0 / 0.12)) }; #expect(r.settle(9) < 1)
    }

    @Test("划得快会冲刺，急停会打滑，慢慢挑只跳不冲") func gaits() {
        let r = Rig(.left), b = r.brain; b.temperLock = .calm; r.stay(2, 1)
        var seen = Set<Mode>(); r.run(4) { r.go(2 + $0 * 1.8); seen.insert(b.mode) }
        #expect(seen.contains(.hop) && !seen.contains(.dash))
        r.stay(2, 1.5); seen = []; r.run(1.2) { r.go(2 + 14 * smooth($0 / 0.3)); seen.insert(b.mode) }
        #expect(seen.contains(.dash) && seen.contains(.skid))
    }

    @Test("来回晃会晕，缓过来继续跟；慢慢来回挑不会误判") func dizzy() {
        let r = Rig(.bottom), b = r.brain; r.stay(6, 1)
        var saw = false; r.run(3) { r.go($0 < 1.6 ? 6 + 3.6 * sin($0 * 2 * .pi * 2.6) : 6); saw = saw || b.mode == .dizzy }; r.stay(6, 2)
        #expect(saw && r.sitting)
        saw = false; r.run(8) { r.go(6 + 3 * sin($0 * 2 * .pi * 0.35)); saw = saw || b.mode == .dizzy }; #expect(!saw)
    }

    @Test("点图标会拍一爪；没开的软件陪它蹦到打开") func click() {
        let r = Rig(.left), b = r.brain; r.stay(5, 1); b.click(); r.tick(); #expect(b.mode == .pat); r.stay(5, 1); #expect(r.sitting)
        b.launching = ["软件5"]; var hops = 0, last = Mode.perch; r.run(2) { _ in r.go(5); if b.mode == .hop, last != .hop { hops += 1 }; last = b.mode }; #expect(hops >= 2)
        b.launching = []; b.opened("软件5"); r.stay(5, 1); #expect(r.sitting)
    }

    @Test("用着的时候程序坞里多了、少了图标，不会站错") func iconsChange() {
        let r = Rig(.bottom), b = r.brain; r.stay(8, 1); r.sim.names.insert("新软件", at: 3); r.stay(9, 1); #expect(r.sitting && r.sim.names[b.current] == "软件8")
        r.sim.names.removeAll { $0 == "软件8" }; r.stay(4, 1.5); #expect(r.sitting)
        r.sim.names = []; r.run(1); r.sim.names = ["甲"]; r.run(1); #expect(b.feet.x.isFinite)
    }
}

@Suite("报信") struct MailTests {
    @Test("有新红点就跑过去；没点开前不跑第二趟；点开后再来会再报", arguments: Side.allCases) func reports(side: Side) {
        let r = Rig(side), b = r.brain
        b.badges(["软件2": 1], front: nil); r.run(3.2); #expect(b.mode == .report && b.current == 2 && b.bubble?.text == "软件2 1 条新消息")
        r.run(7); #expect(b.mode == .hide); b.badges(["软件2": 2], front: nil); r.run(3); #expect(b.mode == .hide)
        b.badges([:], front: nil); b.badges(["软件2": 1], front: nil); r.run(3.2); #expect(b.mode == .report)
    }
    @Test("开机时就有的红点不报，正在看的软件不报，关掉报信就不报") func quiet() {
        let r = Rig(.left), b = Brain(); b.update(r.sim.state()); b.badges(["软件2": 5], front: nil); #expect(b.queue.isEmpty)
        b.badges(["软件2": 5, "软件4": 1], front: "软件4"); #expect(b.queue.isEmpty)
        b.reportsOn = false; b.badges(["软件6": 1], front: nil); #expect(b.queue.isEmpty)
    }
    @Test("你正用着程序坞时不打断，离开后才去报") func waits() {
        let r = Rig(.left), b = r.brain; r.stay(9, 1); b.badges(["软件4": 1], front: nil); r.stay(9, 1); #expect(r.sitting && b.current == 9); r.leave(); r.run(3); #expect(b.mode == .report && b.current == 4)
    }
    @Test("两个软件同时来消息，挨个报") func twoApps() {
        let r = Rig(.bottom), b = r.brain; b.badges(["软件1": 1, "软件15": 3], front: nil); var told = Set<Int>(); r.run(20) { _ in if b.mode == .report { told.insert(b.current) } }; #expect(told == [1, 15] && b.mode == .hide)
    }
    @Test("程序坞自动隐藏时小猫也藏好，来消息仍会出来报") func autohide() {
        let r = Rig(.bottom), b = r.brain; r.sim.hidden = true; r.run(1.5); #expect(b.peek < 0.05); b.badges(["软件3": 1], front: nil); r.run(3.2); #expect(b.mode == .report)
    }
}

@Suite("听歌和脾气") struct MoodTests {
    @Test("放歌荡秋千，十几秒后回去；你一碰程序坞它马上回来") func swing() {
        let r = Rig(.left), b = r.brain; b.swingPivot = CGPoint(x: 1400, y: 30); b.playing(true); r.run(3); #expect(b.mode == .swing)
        #expect(r.settle(12) < 1.2); r.leave(); r.run(1.5); #expect(b.mode == .swing); r.run(14); #expect(b.mode == .hide && b.headphones)
        b.playing(false); r.run(1); #expect(!b.headphones)
    }
    @Test("状态栏里找不到地方挂秋千，就只戴耳机") func noPivot() { let r = Rig(.left), b = r.brain; b.playing(true); r.run(3); #expect(b.mode == .hide && b.headphones) }
    @Test("老被晃晕会闹脾气，摸摸头能哄好", arguments: Side.allCases) func petting(side: Side) {
        let r = Rig(side), b = r.brain; b.mood = -0.6; r.run(1); #expect(b.temperID == .sulk); let before = b.mood
        r.run(4) { t in let h = b.head, w = sin(t * 9) * 11; r.pointer = side == .bottom ? CGPoint(x: h.x + w, y: h.y - 8) : CGPoint(x: h.x + (side == .left ? 8 : -8), y: h.y + w) }
        #expect(b.mood > before + 0.3 && b.temperID != .sulk && b.mode == .hide)
    }
    @Test("跑累了会犯懒，歇一阵缓过来") func tired() {
        let r = Rig(.left), b = r.brain; var n = 0; while b.temperID != .lazy, n < 40 { let a: CGFloat = n % 2 == 0 ? 2 : 17; r.run(0.9) { r.go(a + (19 - 2 * a) * smooth($0 / 0.3)) }; n += 1 }; #expect(n < 40); r.leave(); r.run(40); #expect(b.temperID != .lazy)
    }
    @Test("深夜犯困，黑猫反而精神") func night() {
        let r = Rig(.left), b = r.brain; b.night = true; r.run(60); #expect(b.temperID == .lazy); let k = Rig(.left); k.brain.breed = .named("black"); k.brain.night = true; k.run(60); #expect(k.brain.temperID != .lazy)
    }
}

@Suite("常驻的规矩") struct ManneredTests {
    @Test("没事干的时候彻底歇下来，不白耗电", arguments: Side.allCases) func rests(side: Side) {
        let r = Rig(side), b = r.brain; r.stay(5, 1); r.leave(); r.run(3); var still = 0, all = 0; r.run(12) { _ in all += 1; if b.canRest { still += 1 } }; #expect(CGFloat(still) / CGFloat(all) > 0.93, "静止占比 \(CGFloat(still) / CGFloat(all))")
    }
    @Test("鼠标停在旁边不动，也能歇下来") func pointerParked() { let r = Rig(.left), b = r.brain; r.pointer = CGPoint(x: b.feet.x + 60, y: b.along); r.run(3); var still = 0; r.run(6) { _ in if b.canRest { still += 1 } }; #expect(still > 600) }
    @Test("有全屏软件时不出来，退出全屏后补上") func fullscreen() {
        let r = Rig(.bottom), b = r.brain; b.holdOn = true; b.badges(["软件3": 1], front: nil); r.run(3); #expect(b.mode == .hide && b.canRest); b.holdOn = false; r.run(3.2); #expect(b.mode == .report)
    }
    @Test("睡熟以后一点动静都没有") func deepSleep() {
        let r = Rig(.left), b = r.brain; r.stay(5, 1); r.leave(); r.run(12); for _ in 0..<40 { b.rest(b.napTime); r.run(0.2) }; _ = b.takeEffects()
        for _ in 0..<20 { #expect(b.canRest && b.napTime >= 59); b.rest(b.napTime); r.run(0.2) }; #expect(b.takeEffects().isEmpty)
        #expect(r.settle(5) < 0.5)   // 叫得醒
    }
    @Test("睡一觉醒来，时间照走") func nap() { let r = Rig(.left), b = r.brain; b.energy = 0.1; b.rest(600); #expect(b.energy > 0.3) }
    @Test("随机乱操作：不卡死、不出界、能归位", arguments: Side.allCases) func monkey(side: Side) {
        let r = Rig(side), b = r.brain; var seed: UInt64 = 7; func rand() -> CGFloat { seed = seed &* 16807 % 2147483647; return CGFloat(seed) / 2147483647 }; b.swingPivot = CGPoint(x: 1400, y: 30)
        var count = ["软件2": 0, "软件4": 0]
        for round in 0..<40 {
            b.breed = Breed.all[Int(rand() * 8)]; var k = rand() * 19, v: CGFloat = 0, inside = true
            for _ in 0..<360 {
                if rand() < 0.02 { v = (rand() - 0.5) * 90 * rand() }; if rand() < 0.008 { inside.toggle() }; k = min(max(k + v / 120, 0), 19); if inside { r.go(k) } else { r.leave() }
                let e = rand(); if e < 0.004 { count[e < 0.002 ? "软件2" : "软件4"]! += 1; b.badges(count.filter { $0.value > 0 }, front: nil) } else if e < 0.006 { b.playing(!b.headphones) } else if e < 0.011 { b.click() } else if e < 0.012 { count = ["软件2": 0, "软件4": 0]; b.badges([:], front: nil) }
                r.tick(); #expect(b.feet.x.isFinite && b.feet.y.isFinite && b.pose.v.allSatisfy(\.isFinite) && b.energy.isFinite && b.mood.isFinite)
                if b.mode != .swing, b.mode != .hide { #expect(r.sim.screen.insetBy(dx: -20, dy: -60).contains(b.feet), "\(b.mode) \(b.feet)") }
            }
            if rand() < 0.5 { let j = [1, 5, 11, 17][round % 4]; r.stay(CGFloat(j), 3.2); #expect(b.mode == .perch && b.current == j, "\(round): \(b.mode)/\(b.current)") }
            else { b.playing(false); b.queue = []; r.leave(); r.run(9.5); #expect(b.mode == .hide, "\(round): \(b.mode)") }
        }
    }
}
