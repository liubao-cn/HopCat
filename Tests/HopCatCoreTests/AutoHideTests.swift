import CoreGraphics
import Testing
@testable import HopCatCore

@Suite("程序坞自动隐藏") struct AutoHideTests {
    private func rig(_ side: Side, seed: UInt64 = 7) -> Rig { let r = Rig(side, seed: seed); r.sim.auto = true; r.sim.slide = 0; r.brain.temperLock = .calm; r.brain.yard = Yard(id: "主", screen: r.sim.screen, menuBar: 30, windows: [], keepOut: .zero); r.leave(); r.run(2); return r }
    /// 把鼠标推到第 k 个图标那儿的屏幕边上
    private func shove(_ r: Rig, _ k: CGFloat) { r.pointer = r.sim.state().point(r.sim.rest(k), 0) }
    /// 头离屏幕边多远
    private func high(_ r: Rig) -> CGFloat { r.brain.dock.normal(r.brain.head) }

    @Test("程序坞藏着时屏幕干干净净，鼠标在附近干活也不冒头，也不耗电", arguments: Side.allCases) func clean(side: Side) {
        let r = rig(side), b = r.brain; var most: CGFloat = 0, still = 0; r.run(6) { t in r.pointer = r.sim.state().point(r.sim.rest(8) + sin(t * 1.3) * 200, 60 + 40 * sin(t * 2)); most = max(most, b.peek) }; r.run(6) { _ in if b.canRest { still += 1 } }; #expect(most == 0 && still > 700, "\(most) \(still)")
    }
    @Test("滑出来时它扒着程序坞一起升上来，不提前跳、不闪；全出来以后很快站到图标名字上", arguments: Side.allCases) func rises(side: Side) {
        for k in [0, 7, 19] as [CGFloat] {
            let r = rig(side), b = r.brain; shove(r, k); b.expect(r.pointer!); var early = false, slept = false, jump: CGFloat = 0, was: CGFloat?, off: CGFloat = 0, t: CGFloat = 0
            while r.sim.slide < 1, t < 3 { r.tick(); t += r.dt; slept = slept || b.canRest; if b.mode == .hide, b.peek > 0.02 { if let w = was { jump = max(jump, abs(high(r) - w)) }; was = high(r); off = max(off, abs(b.hideout.edge - r.sim.state().edge)) } else { was = nil }; if b.mode != .hide, r.sim.slide < 0.6 { early = true } }
            #expect(!early && !slept && off < 0.01 && jump < 6, "\(side) \(k) 提前 \(early) 错开 \(off) 一帧跳 \(jump)"); #expect(r.settle(k) < 0.7)
        }
    }
    @Test("鼠标离开，它躲到程序坞后面跟着一起沉下去，收完就没影了；程序坞收到一半你又回来，它接着跟", arguments: Side.allCases) func sinks(side: Side) {
        for linger in [0, 0.25, 1.8] as [CGFloat] {   // 有时会多留一会儿才收，比如你在里面开着菜单
            let r = rig(side), b = r.brain; r.sim.linger = linger; shove(r, 6); b.expect(r.pointer!); r.run(0.7); _ = r.settle(6); r.leave(); var worst: CGFloat = 0, t: CGFloat = 0, slept = false
            while r.sim.slide > 0, t < 3 { r.tick(); t += r.dt; slept = slept || b.canRest; if b.mode == .hide { worst = max(worst, abs(b.hideout.edge - r.sim.state().edge)) } }; #expect(worst < 0.01 && !slept); t = 0; while b.mode != .hide || b.peek > 0.02, t < 2 { r.tick(); t += r.dt }; #expect(t < 0.16, "多留一会儿 \(linger)：程序坞收完后它还赖了 \(t) 秒"); r.run(0.5); #expect(b.canRest)
        }
        let r = rig(side), b = r.brain; r.sim.linger = 0.25; shove(r, 3); r.run(0.6); _ = r.settle(3); r.leave(); while r.sim.slide > 0.5 { r.tick() }; shove(r, 12); r.run(0.5); #expect(r.settle(12) < 1.2)
        for i in 0..<30 { if i % 2 == 0 { shove(r, CGFloat(i % 19)); b.expect(r.pointer!) } else { r.leave() }; r.run(0.05 + CGFloat(i % 7) * 0.09) }; r.leave(); r.run(2.5); #expect(b.mode == .hide && b.peek < 0.02 && b.canRest)
    }
    @Test("鼠标往边上推时，它先在旁边冒两只耳朵等着，不挡在鼠标底下；程序坞没出来就缩回去", arguments: Side.allCases) func listens(side: Side) {
        let r = rig(side), b = r.brain, p = r.sim.state().point(r.sim.rest(9), 20); r.pointer = p; b.expect(p); r.run(0.35); #expect(b.peek > 0.5 && b.peek < 1 && abs(b.along - r.sim.rest(9)) > 26 && abs(b.along - r.sim.rest(9)) < 90, "\(b.peek) \(b.along - r.sim.rest(9))"); #expect(b.spot(at: p) == nil); r.leave(); r.run(1.6); #expect(b.peek < 0.02 && b.canRest)
        b.expect(r.sim.state().point(r.sim.first - 200, 5)); r.run(0.3); #expect(b.peek == 0)   // 推的地方没有程序坞
    }
    @Test("鼠标一直停在边上，程序坞又没出来：等一会儿就缩回去，不会一直探着", arguments: Side.allCases) func parked(side: Side) {
        let r = rig(side), b = r.brain; r.sim.auto = false; r.sim.hidden = true; func see() { var s = r.sim.state(); s.autohide = true; b.update(s) }; let p = r.sim.state().point(r.sim.rest(9), 0); r.pointer = p; for _ in 0..<720 { see(); b.pointer = p; b.expect(p); b.step(r.dt) }; #expect(b.peek < 0.02, "\(b.peek)")
    }
    @Test("怎么算「往边上推」：冲着边去才算，在附近慢慢动、往外走都不算") func approach() {
        func feed(_ path: [(CGFloat, Double)]) -> Bool { var a = Approach(), hit = false; for (n, t) in path { hit = a.feed(n, at: t) || hit }; return hit }
        #expect(feed((0..<20).map { (400 - CGFloat($0) * 20, Double($0) * 0.012) })); #expect(!feed((0..<60).map { (60 - CGFloat($0) * 0.7, Double($0) * 0.016) })); #expect(!feed((0..<20).map { (10 + CGFloat($0) * 20, Double($0) * 0.012) })); #expect(!feed((0..<80).map { (50 + 25 * sin(CGFloat($0) * 0.2), Double($0) * 0.016) })); #expect(feed([(1, 5)]))
    }
    @Test("程序坞藏着也照样报信：站在屏幕边自己的气泡上；这时程序坞滑出来，气泡跟着升，不挡图标", arguments: Side.allCases) func reports(side: Side) {
        let r = rig(side), b = r.brain; b.badges(["软件4": 2], front: nil); var saw = false, t: CGFloat = 0; while b.mode != .report, t < 6 { r.tick(); t += r.dt }; r.run(0.4); saw = b.mode == .report; let low = b.dock.normal(b.feet); #expect(saw && low < 60 + (side.sideways ? 60 : 0) && b.bubble?.text.contains("软件4") == true, "\(b.mode) \(low)")
        r.sim.held = true; r.run(0.7); #expect(b.mode == .report && r.sim.slide == 1); if let q = b.bubble?.rect { let s = r.sim.state(), i = s.icons[4]; #expect(side == .bottom ? s.screen.maxY - q.maxY >= i.outer : side == .left ? q.minX >= i.outer : s.screen.maxX - q.maxX >= i.outer) }; r.sim.held = false; r.run(9); #expect(b.mode == .hide && b.peek < 0.02)
    }
    @Test("饿了先叼着碗探头几秒就收回去，你去用程序坞时再叼出来；点一下照样能喂", arguments: Side.allCases) func hungry(side: Side) {
        let r = rig(side), b = r.brain; b.hungry = true; r.run(2); #expect(b.peek > 1.3 && b.holdsBowl && b.spot(at: b.head) == .bowl); r.run(9); #expect(b.peek < 0.02 && b.canRest)
        b.expect(r.sim.state().point(r.sim.rest(10), 0)); r.run(0.5); #expect(b.peek > 1 && b.holdsBowl); r.sim.held = true; r.run(1); #expect(b.peek > 1.3 && b.spot(at: b.head) == .bowl); r.sim.held = false; r.run(3); b.feed(); r.run(9); #expect(!b.hungry && b.mode == .hide)
    }
    @Test("藏着时也会送礼物、溜出去逛、上厕所、换猫过场", arguments: Side.allCases) func habits(side: Side) {
        let r = rig(side), b = r.brain; b.bring(.letter, from: "微信"); r.run(3); #expect(b.peek > 1.3 && b.spot(at: b.head) == .gift); b.tap(.gift); #expect(b.takeFinds().count == 1); r.run(6)
        b.need = .poop; b.free = true; var acts = Set<Mode>(); r.run(24) { _ in acts.insert(b.mode) }; #expect(acts.contains(.life) && b.takeDeeds().contains(.pooped)); b.free = false; r.run(3)
        b.ledges = [Ledge(id: 9, app: "备忘录", y: 400, from: 700, to: 1200, inside: false, box: CGRect(x: 700, y: 400, width: 500, height: 300))]; b.need = nil; b.free = true; acts = []; r.run(20) { _ in acts.insert(b.mode) }; #expect(acts.contains(.roam)); b.free = false; r.run(3); #expect(b.mode == .hide)
        b.breed = .named("orange"); b.swap(to: .named("blue")); acts = []; r.run(9) { _ in acts.insert(b.mode) }; #expect(acts.contains(.meet) && b.mode == .hide && b.guest == nil && b.peek < 0.02)
    }
    @Test("它正吃饭、正迎接你时程序坞滑出来，垫子跟着让开，不盖住程序坞", arguments: Side.allCases) func makesRoom(side: Side) {
        let r = rig(side), b = r.brain; b.perform(.blanket); r.run(5); #expect(b.life?.act == .blanket); let was = b.dock.normal((b.mat?.at ?? .zero)); r.sim.held = true; r.run(1)
        #expect(r.sim.slide == 1 && abs(b.dock.normal((b.mat?.at ?? .zero)) - was - r.sim.full) < 0.5 && abs(b.feet.y - (b.mat?.at ?? .zero).y) < 1, "\(b.dock.normal((b.mat?.at ?? .zero)) - was)"); r.sim.held = false; r.run(2); #expect(abs(b.dock.normal((b.mat?.at ?? .zero)) - was) < 0.5)
    }
    @Test("程序坞藏着时陪你打字：小键盘从屏幕边架出来，停手几秒就收走，不会赖在那儿", arguments: Side.allCases) func typing(side: Side) {
        let r = rig(side), b = r.brain; for _ in 0..<12 { b.typed(1); r.run(0.15) }; #expect(b.desk > 0.95 && b.mode == .hide); var t: CGFloat = 0; while b.desk > 0, t < 20 { if b.canRest { let n = min(b.napTime, 60); b.rest(n); t += n }; r.tick(); t += r.dt }; #expect(t < 6, "\(t)"); r.run(1); #expect(b.peek == 0 && b.canRest)
    }
    @Test("程序坞藏着时，把它拎回那条边上也算放回家", arguments: Side.allCases) func dropped(side: Side) {
        let r = rig(side), b = r.brain; b.bring(.letter, from: "微信"); r.run(3); r.pointer = b.head; r.tick(); b.grab(); r.pointer = CGPoint(x: 960, y: 500); r.run(0.8); r.pointer = r.sim.state().point(r.sim.rest(10), 8); r.run(0.6); b.drop(); r.leave(); r.run(3); #expect(b.nest == nil && b.mode == .hide)
    }
    @Test("自动隐藏时一起乱来：不卡死、不出界、收场后屏幕干净", arguments: Side.allCases) func monkey(side: Side) {
        let r = rig(side), b = r.brain; var seed: UInt64 = 5; func rand() -> CGFloat { seed = seed &* 16807 % 2147483647; return CGFloat(seed) / 2147483647 }
        for round in 0..<50 {
            for _ in 0..<400 {
                let e = rand(); if e < 0.02 { shove(r, rand() * 19); b.expect(r.pointer!) } else if e < 0.04 { r.go(rand() * 19) } else if e < 0.06 { r.leave() } else if e < 0.063 { b.perform(Act.allCases[Int(rand() * CGFloat(Act.allCases.count))]) } else if e < 0.067 { b.badges(rand() < 0.5 ? ["软件3": Int(rand() * 4)] : [:], front: nil) } else if e < 0.069 { b.hungry.toggle() } else if e < 0.072 { b.grab() } else if e < 0.078 { b.drop() } else if e < 0.08 { b.free.toggle() } else if e < 0.081 { b.swap(to: Breed.all[Int(rand() * 8)]) } else if e < 0.083 { b.bring(.note, from: "网易云") }
                r.tick(); #expect(b.feet.x.isFinite && b.feet.y.isFinite && b.peek.isFinite && b.along.isFinite)
            }
            b.drop(); b.move(to: nil); b.hungry = false; b.free = false; b.queue = []; r.leave(); r.run(26); for _ in 0..<3 { b.rest(300); r.run(6) }   // 毯子要陪三分钟，没人收的礼物要等一分多钟
            #expect(b.mode == .hide && b.peek < 0.02 && b.mat == nil && b.life == nil, "\(round) \(b.mode) \(b.peek) \(String(describing: b.life?.act))")
        }
    }
}
