import CoreGraphics
import Testing
@testable import HopCatCore

private let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
/// 切换软件的那一排，尺寸照着真机量的：每格 106，图标 100，上沿离图标 24
private func row(_ n: Int, _ chosen: Int, gone: Set<Int> = []) -> Panel {
    let ids = (0..<n).filter { !gone.contains($0) }, wide = CGFloat(ids.count) * 106 + 42, left = 960 - wide / 2; return .switcher(box: CGRect(x: left, y: 466, width: wide, height: 148), slots: ids.enumerated().map { Slot(id: $1, x: left + 74 + CGFloat($0) * 106) }, chosen: chosen)
}
private func slot(_ p: Panel, _ i: Int) -> CGFloat { if case .switcher(_, let s, _) = p { return s[i].x }; return 0 }
private let bar = CGRect(x: 640, y: 252, width: 640, height: 57), orb = CGRect(x: 1828, y: 58, width: 60, height: 60)
private func rig(_ side: Side = .left, seed: UInt64 = 7) -> Rig { let r = Rig(side, seed: seed), b = r.brain; b.temperLock = .calm; b.yard = Yard(id: "主", screen: screen, menuBar: 30, windows: [WindowBox(id: 2, app: "微信", frame: CGRect(x: 1000, y: 620, width: 600, height: 400))], keepOut: .zero); r.pointer = CGPoint(x: 900, y: 1000); r.run(1); return r }
private extension Brain { func see(_ p: Panel?, picked: Bool = false) { show(p, screen: screen, menuBar: 30, picked: picked) } }

@Suite("⌘Tab 切换软件") struct SwitcherTests {
    @Test("0.2 秒内站到选中的图标正上方，不挡图标，也不接点击", arguments: Side.allCases) func arrives(side: Side) {
        for n in [3, 9, 17] { let r = rig(side), b = r.brain, p = row(n, 1); b.see(p); r.run(0.2); #expect(b.mode == .visit && abs(b.feet.x - slot(p, 1)) < 4 && abs(b.feet.y - 467) < 1.5, "\(n) \(b.feet)"); #expect(b.spot(at: b.head) == nil) }
    }
    @Test("按 Tab 一格一跳，跳完正好站在新的那格上；一直按住也跟得上") func steps() {
        let r = rig(), b = r.brain; b.see(row(12, 1)); r.run(0.5)
        for i in 2..<8 { b.see(row(12, i)); var top: CGFloat = 999; r.run(0.24) { _ in top = min(top, b.feet.y) }; #expect(abs(b.feet.x - slot(row(12, i), i)) < 4 && top < 460, "\(i) \(b.feet) \(top)") }
        for i in 0..<12 { b.see(row(12, i)); r.run(0.08) }; r.run(0.35); #expect(abs(b.feet.x - slot(row(12, 11), 11)) < 5)
    }
    @Test("用鼠标快速滑过去会冲刺、刹不住再跑回来，半秒内站稳") func slides() {
        let r = rig(), b = r.brain; b.see(row(17, 1)); r.run(0.5); var fastest: CGFloat = 0, furthest: CGFloat = 0; for i in [3, 6, 9, 12, 14] { b.see(row(17, i)); r.run(0.03) { _ in fastest = max(fastest, abs(b.speed)) } }; let goal = slot(row(17, 14), 14); r.run(0.55) { _ in fastest = max(fastest, abs(b.speed)); furthest = max(furthest, b.feet.x) }; #expect(fastest > 1500 && furthest > goal + 8, "\(fastest) \(furthest - goal)"); #expect(abs(b.feet.x - goal) < 5)
    }
    @Test("松手一头扎进选中的图标，0.35 秒内收场；按取消就悄悄退下") func leaves() {
        let r = rig(), b = r.brain; b.see(row(9, 4)); r.run(0.6); b.see(nil, picked: true); var last = CGPoint.zero, t: CGFloat = 0; while b.mode == .visit, t < 1 { last = b.feet; r.tick(); t += r.dt }; #expect(t < 0.35 && abs(last.x - slot(row(9, 4), 4)) < 12 && last.y > 500, "\(t) \(last)")
        r.run(1); b.see(row(9, 2)); r.run(0.6); b.see(nil); t = 0; var dived = false; while b.mode == .visit, t < 1 { r.tick(); t += r.dt; dived = dived || b.visit?.step == .dive }; #expect(t < 0.25 && !dived); r.run(2); #expect(b.mode == .hide && b.peek > 0.8)
    }
    @Test("在切换栏里退出一个软件，它朝那边挥挥手，再回来跟着你") func goodbye() {
        let r = rig(), b = r.brain; b.see(row(9, 3)); r.run(0.6); b.see(row(9, 3, gone: [3])); var waved = 0; r.run(1.1) { _ in if b.visit?.step == .bye { waved += 1 } }; #expect(waved > 60); r.run(0.6); #expect(abs(b.feet.x - slot(row(9, 3, gone: [3]), 3)) < 5 && b.visit?.step == .sit)
        b.see(row(9, 5, gone: [3])); r.run(0.4); #expect(abs(b.feet.x - slot(row(9, 5, gone: [3]), 5)) < 5)
    }
    @Test("住在窗口上的，陪你切完软件会回去；正拎着它、正玩逗猫棒时不过来") func manners() {
        let r = rig(), b = r.brain; b.move(to: .window(app: "微信", at: 0.5)); r.run(3); #expect(b.seat == 2); b.see(row(9, 2)); r.run(0.5); #expect(b.mode == .visit); b.see(nil, picked: true); r.run(3.5); #expect(b.seat == 2)
        r.pointer = b.head; r.tick(); b.grab(); b.see(row(9, 2)); r.run(0.3); #expect(b.isHeld); b.see(nil); b.drop(); r.run(2); b.wand = true; r.run(1); b.see(row(9, 2)); r.run(0.5); #expect(b.playing); b.see(nil); b.wand = false
    }
    @Test("你喂了它、点名让它做的事，切软件时也先做完，不白喂；它自己没做完的先放下") func finishesFirst() {
        let r = rig(), b = r.brain; b.hungry = true; r.run(2); b.feed(); r.run(1); b.see(row(9, 2)); r.run(0.5); #expect(b.life?.act == .eat); b.see(nil); r.run(9); #expect(!b.hungry && b.takeDeeds().contains(.ate(fed: true)))
        b.perform(.poop); r.run(0.6); b.see(row(9, 2)); r.run(0.3); #expect(!b.visiting); b.see(nil); r.run(22); #expect(b.takeDeeds().contains(.pooped))
        b.badges(["软件2": 3], front: nil); r.run(1.2); b.see(row(9, 2)); r.run(0.4); #expect(b.visiting); b.see(nil); var told = false; r.run(12) { _ in told = told || b.mode == .report }; #expect(told)   // 报信报到一半：先陪你切，回头接着报
    }
    @Test("切换栏开着、你在想选哪个的时候，它不白耗电；关掉这个功能就不来") func quiet() { let r = rig(), b = r.brain; b.see(row(9, 2)); r.run(5); var still = 0; r.run(4) { _ in if b.canRest { still += 1 } }; #expect(still > 380, "\(still)"); b.see(nil); r.run(1); b.visitsOn = false; b.see(row(9, 2)); r.run(1); #expect(b.mode == .hide) }
}

@Suite("聚焦搜索和 Siri") struct PanelTests {
    @Test("扒在搜索框上沿看，不挡搜索框；你输字时框变大了，它还在原地") func search() {
        let r = rig(), b = r.brain; b.see(.search(bar: bar)); r.run(0.5); #expect(b.mode == .visit && b.head.y < 252 && b.head.y > 200 && b.head.x > 960 && b.head.x < 1270 && b.lens > 0.9, "\(b.head) \(b.lens)"); let x = b.head.x; b.see(.search(bar: bar.offsetBy(dx: 0, dy: -8))); r.run(0.5); #expect(abs(b.head.x - x) < 2 && b.head.y < 244); #expect(b.spot(at: b.head) == nil)
    }
    @Test("打开了东西它高兴一下；认真找过却没打开，才拍拍你；随手开了又关，什么都不演；十分钟里最多安慰一次") func endings() {
        func open(_ r: Rig, _ long: CGFloat, picked: Bool) -> Set<Visit.Step> { let b = r.brain; b.see(.search(bar: bar)); r.run(long); b.see(nil, picked: picked); var s = Set<Visit.Step>(); r.run(2.6) { _ in if let v = b.visit { s.insert(v.step) } }; #expect(b.mode == .hide && b.mat == nil); return s }
        let r = rig(); #expect(open(r, 1.5, picked: true).contains(.cheer)); #expect(!open(r, 0.8, picked: false).contains(.comfort)); #expect(open(r, 4, picked: false).contains(.comfort)); #expect(!open(r, 4, picked: false).contains(.comfort)); r.brain.rest(700); #expect(open(r, 4, picked: false).contains(.comfort))
    }
    @Test("Siri 开着时，它躲在屏幕边探头看光球，从头到尾一声不出") func siri() {
        let r = rig(), b = r.brain; _ = b.takeCues(); b.see(.siri(orb: orb, below: 118, speaking: false)); r.run(1); #expect(b.mode == .visit && b.inCorner && b.head.x > 1870 && b.head.y > 118 && b.head.y < 260, "\(b.head)"); b.see(.siri(orb: orb, below: 118, speaking: true)); var nods: CGFloat = 0; r.run(2) { _ in nods = max(nods, b.nod) }; #expect(nods > 1); b.hungry = true; r.run(3); #expect(!b.purring && b.takeCues().isEmpty); b.hungry = false; b.see(nil); r.run(1); #expect(b.mode == .hide && b.takeCues().isEmpty)
    }
    @Test("盯着搜索框歇过一阵再醒来，该说的话、该冒的爱心一样不少") func afterRest() {
        for picked in [false, true] { let r = rig(), b = r.brain; b.see(.search(bar: bar)); r.run(6); #expect(b.canRest); b.rest(4); _ = b.takeEffects(); b.see(nil, picked: picked); var said = false, hearts = 0; r.run(2.6) { _ in said = said || b.bubble?.text.isEmpty == false; hearts += b.takeEffects().filter { if case .heart = $0 { true } else { false } }.count }; #expect(picked ? hearts > 0 : said, "\(picked)") }
    }
    @Test("Siri 弹出回答时，它往下让开，不挡卡片") func card() {
        let r = rig(), b = r.brain; b.see(.siri(orb: orb, below: 147, speaking: false)); r.run(1); #expect(b.head.y - 32 * b.scale > 147); b.see(.siri(orb: orb, below: 480, speaking: false)); var jump: CGFloat = 0, was = b.head.y; r.run(0.8) { _ in jump = max(jump, abs(b.head.y - was)); was = b.head.y }; #expect(b.head.y - 32 * b.scale > 478 && jump < 40, "\(b.head) \(jump)")
    }
    @Test("吃醋时背过身去，摸一下就好") func envy() {
        let r = rig(), b = r.brain; b.envious = true; b.see(.siri(orb: orb, below: 118, speaking: false)); r.run(1); #expect(b.sulkingAtSiri && b.bubble?.text.isEmpty == false && b.bubble!.rect.maxX <= 1920); #expect(!b.envious); r.run(1.6) { t in let h = b.head; r.pointer = CGPoint(x: h.x - 4 + sin(t * 9) * 9, y: h.y) }; #expect(!b.sulkingAtSiri && b.happy > 0); b.see(nil); r.run(1); b.see(.siri(orb: orb, below: 118, speaking: false)); r.run(1); #expect(!b.sulkingAtSiri)
    }
}

@Suite("迎接和陪伴") struct CompanyTests {
    @Test("每天第一次见到你才迎接；走开很久再回来说一声；一直在用就不打扰") func hello() {
        var c = Clock.company(); #expect(c.tick(Clock.at(8, 30), idle: 1) == .morning); #expect(c.tick(Clock.at(8, 31), idle: 1) == nil); for m in stride(from: 32, to: 58, by: 2) { #expect(c.tick(Clock.at(8, m), idle: 3) == nil) }
        #expect(c.tick(Clock.at(9, 30), idle: 1900) == nil && c.tick(Clock.at(9, 31), idle: 0) == nil); #expect(c.tick(Clock.at(12), idle: 8900) == nil && c.tick(Clock.at(12, 1), idle: 0) == .back); #expect(c.tick(Clock.at(8, day: 26), idle: 0) == .morning)
        var late = Clock.company(); _ = late.tick(Clock.at(23, 30), idle: 0); #expect(late.tick(Clock.at(0, 5, day: 26), idle: 0) != .morning)   // 熬过零点不算新的一天
    }
    @Test("夜里忙了一阵才来陪，一晚一次；白天连着忙很久也来一次；中间歇过就重新算") func night() {
        func work(_ c: inout Company, _ from: (Int, Int), _ minutes: Int, day: Int = 25) -> [Company.Moment] { (0...minutes).compactMap { let m = from.0 * 60 + from.1 + $0; return c.tick(Clock.at(m / 60 % 24, m % 60, day: day + m / 1440), idle: 2) } }
        var c = Clock.company(); _ = c.tick(Clock.at(20), idle: 0); #expect(!work(&c, (22, 50), 15).contains(.night)); #expect(work(&c, (23, 6), 40).filter { $0 == .night }.count == 1); #expect(!work(&c, (23, 47), 120).contains(.night))
        var d = Clock.company(); _ = d.tick(Clock.at(9), idle: 0); #expect(work(&d, (9, 1), 170).filter { $0 == .night }.count == 1); var e = Clock.company(); _ = e.tick(Clock.at(9), idle: 0); #expect(!work(&e, (9, 1), 100).contains(.night)); _ = e.tick(Clock.at(10, 50), idle: 400); #expect(!work(&e, (10, 51), 100).contains(.night))
        let back = Clock.reopened(c); var q = back; #expect(q.tick(Clock.at(3, day: 26), idle: 2) != .night)
    }
    @Test("迎接时伸懒腰、打招呼；盖上毯子以后安安静静不耗电，你碰程序坞它还是先跟你", arguments: Side.allCases) func acts(side: Side) {
        let r = rig(side), b = r.brain; b.greeting = "早呀"; b.perform(.hello); var said = false; r.run(5) { _ in said = said || b.bubble?.text == "早呀" }; #expect(said && b.mode == .hide && b.mat == nil)
        b.perform(.blanket); r.run(6); #expect(b.life?.act == .blanket && b.blanket > 0.95); var still = 0; r.run(10) { _ in if b.canRest { still += 1 } }; #expect(still > 1050, "\(still)"); #expect(r.settle(5) < 1.6); r.run(1); #expect(b.mat == nil); r.leave(); r.run(2); b.perform(.blanket); r.run(3); b.rest(200); r.run(3); #expect(b.mode == .hide)
    }
    @Test("盖着毯子时你切软件，它不跟去；来消息先去报信，用完程序坞再回来接着陪；你点到它底下，它就让开不再来") func staysWithYou() {
        let r = rig(), b = r.brain; b.perform(.blanket); r.run(4); b.see(row(9, 2)); r.run(0.5); #expect(b.life?.act == .blanket); b.see(nil)
        b.badges(["软件2": 3], front: nil); var told = false; r.run(12) { _ in told = told || b.mode == .report }; #expect(told && b.life?.act == .blanket, "\(told) \(b.mode)")
        #expect(r.settle(5) < 1.6); r.leave(); var words = 0; r.run(6) { _ in if b.bubble?.text == "我陪你" { words += 1 } }; #expect(b.life?.act == .blanket && words == 0); b.rest(200); r.run(4); #expect(b.mode == .hide && b.life == nil)
        b.perform(.blanket); r.run(4); b.makeWay(for: CGPoint(x: b.feet.x + 10, y: b.feet.y - 10)); r.run(8); #expect(b.mode == .hide)
        b.perform(.blanket); r.run(4); b.perform(.blanket); b.rest(200); r.run(4); #expect(b.mode == .hide)   // 已经在陪了，再点一次不会重来
    }
}

@Suite("系统面板一起乱来") struct VisitMonkey {
    @Test("随机开关切换栏、搜索、Siri，夹着别的事：不卡死、不出界、不留东西", arguments: Side.allCases) func monkey(side: Side) {
        let r = rig(side), b = r.brain; var seed: UInt64 = 9; func rand() -> CGFloat { seed = seed &* 16807 % 2147483647; return CGFloat(seed) / 2147483647 }; b.swingPivot = CGPoint(x: 1050, y: 30)
        for round in 0..<60 {
            b.size = 34 + rand() * 42; b.breed = Breed.all[Int(rand() * 8)]
            for _ in 0..<420 {
                let e = rand(); if e < 0.012 { b.see(row(3 + Int(rand() * 14), Int(rand() * 3))) } else if e < 0.018 { b.see(.search(bar: bar)) } else if e < 0.024 { b.envious = rand() < 0.5; b.see(.siri(orb: orb, below: 118, speaking: rand() < 0.5)) } else if e < 0.036 { b.see(nil, picked: rand() < 0.5) } else if e < 0.039 { b.perform(Act.allCases[Int(rand() * CGFloat(Act.allCases.count))]) } else if e < 0.042 { b.grab() } else if e < 0.047 { b.drop() } else if e < 0.049 { b.wand.toggle() } else if e < 0.051 { b.playing(!b.headphones) } else if e < 0.054 { b.badges(rand() < 0.5 ? ["软件2": Int(rand() * 5)] : [:], front: nil) } else if e < 0.056 { b.hungry.toggle() } else if e < 0.058 { b.move(to: rand() < 0.5 ? nil : .window(app: "微信", at: 0.5)) } else if e < 0.07 { r.pointer = CGPoint(x: rand() * 1920, y: rand() * 1080) } else if e < 0.074 { r.go(rand() * 19) }
                r.tick(); #expect(b.feet.x.isFinite && b.feet.y.isFinite && b.pose.v.allSatisfy(\.isFinite) && b.fade.isFinite && b.speed.isFinite); if ![.swing, .hide].contains(b.mode) { #expect(screen.insetBy(dx: -90, dy: -90).union(CGRect(x: 0, y: 0, width: 1920, height: 1400)).contains(b.feet), "\(b.mode) \(b.feet)") }
            }
            b.see(nil); b.drop(); b.wand = false; b.move(to: nil); b.playing(false); b.hungry = false; b.queue = []; r.leave(); r.run(26); if b.life?.act == .blanket { b.rest(300); r.run(4) }; #expect(b.mode == .hide && b.mat == nil && b.visit == nil && b.life == nil, "\(round): \(b.mode) \(String(describing: b.visit?.step)) \(String(describing: b.life?.act))")
        }
    }
}
