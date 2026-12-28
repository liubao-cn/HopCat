import CoreGraphics
import Testing
@testable import HopCatCore

@Suite("带礼物回来") struct GiftTests {
    @Test("什么软件带什么：先认名字，再看软件自己报的类别，都不认识就固定给一样小玩意") func kinds() {
        for (app, g) in [("微信", Gift.letter), ("企业微信", .letter), ("网易云音乐", .note), ("终端", .bug), ("ApexTerm", .bug), ("废纸篓", .paper), ("访达", .key), ("Google Chrome", .globe), ("WPS Office", .pencil), ("系统设置", .gear), ("App Store", .box), ("豆包工作", .bulb), ("照片", .photo)] { #expect(Gift.of(app, kind: nil) == g, "\(app)") }
        #expect(Gift.of("某某", kind: "public.app-category.finance") == .coin && Gift.of("某某", kind: "public.app-category.puzzle-games") == .dice && Gift.of("某某", kind: "public.app-category.music") == .note)
        for n in ["甲", "乙", "丙软件", "UU远程", "Whatever"] { let g = Gift.of(n, kind: nil); #expect(Gift.trinkets.contains(g) && g == Gift.of(n, kind: nil)) }; #expect(Set((0..<60).map { Gift.of("软件\($0)", kind: nil) }).count == Gift.trinkets.count)
    }
    @Test("收藏柜：同一样只占一格，记着来自哪些软件、第几件；一小时内不带第二件") func shelf() {
        var s = Shelf(); #expect(s.ready(Clock.at(9))); s.add(.letter, from: "微信", Clock.at(9), opened: true); #expect(!s.ready(Clock.at(9, 50)) && s.ready(Clock.at(10, 1)))
        s.add(.letter, from: "企业微信", Clock.at(11), opened: true); s.add(.letter, from: "微信", Clock.at(13), opened: false); s.add(.bug, from: "终端", Clock.at(15), opened: true)
        #expect(s.items.count == 2 && s.total == 4 && s.fresh == 1); #expect(s.items.first { $0.gift == .letter }?.apps == ["微信", "企业微信"] && s.items.first { $0.gift == .letter }?.count == 3); s.seen(); #expect(s.fresh == 0)
        let back = Clock.reopened(s); #expect(back.total == 4 && !back.ready(Clock.at(15, 30)))
    }
    @Test("挑礼物：优先柜子里没有的；过节当天第一件是应景的") func pick() {
        var s = Shelf(); let apps = ["微信", "企业微信", "终端"].map { (name: $0, kind: String?.none) }; s.add(.letter, from: "微信", Clock.at(9), opened: true)
        for seed in 1...20 as ClosedRange<UInt64> { #expect(s.pick(apps, Clock.at(12), seed: seed, outfit: nil)?.gift == .bug) }; #expect(s.pick([], Clock.at(12), seed: 1, outfit: .scarf) == nil)
        let red = s.pick(apps, Clock.at(12), seed: 3, outfit: .scarf); #expect(red?.gift == .envelope); s.add(.envelope, from: "微信", Clock.at(12), opened: true); #expect(s.pick(apps, Clock.at(14), seed: 3, outfit: .scarf)?.gift == .bug); #expect(s.pick(apps, Clock.at(9, day: 26), seed: 3, outfit: .scarf)?.gift == .envelope)
    }

    private func home(_ side: Side) -> Rig { let r = Rig(side); r.brain.temperLock = .calm; r.pointer = CGPoint(x: 900, y: 500); r.run(1.5); return r }
    @Test("叼着礼物探头，点一下就收下，还告诉你从哪来的", arguments: Side.allCases) func give(side: Side) {
        let r = home(side), b = r.brain; b.bring(.letter, from: "微信"); r.run(3); #expect(b.mode == .hide && b.holding == .letter && b.peek > 1.3); let p = b.head; r.pointer = p; r.tick(); #expect(b.spot(at: p) == .gift)
        b.tap(.gift); r.run(0.4); #expect(b.holding == nil && b.takeFinds() == [Find(gift: .letter, app: "微信", opened: true)]); #expect(b.bubble?.text.contains("微信") == true); #expect(b.takeCues().contains { $0.cue == .happy && $0.touched }); r.pointer = CGPoint(x: 900, y: 500); r.run(6); #expect(b.bubble == nil && b.peek < 1.2)
        if let q = b.bubble { #expect(r.sim.screen.contains(q.rect)) }
    }
    @Test("不理它也不催：一分多钟后自己放进柜子，不出声，也不会再来一次") func ignored() {
        let r = home(.left), b = r.brain; b.bring(.bug, from: "终端"); r.run(20); #expect(b.holding == .bug); b.rest(80); r.run(1.5); #expect(b.holding == nil && b.takeFinds() == [Find(gift: .bug, app: "终端", opened: false)]); #expect(b.takeCues().allSatisfy { !$0.touched }); r.run(20); #expect(b.holding == nil && b.takeFinds().isEmpty)
    }
    @Test("叼着礼物等你的时候不白耗电") func rests() { let r = home(.left), b = r.brain; b.bring(.bug, from: "终端"); r.run(4); var still = 0; r.run(10) { _ in if b.canRest { still += 1 } }; #expect(still > 1050, "\(still)") }
    @Test("先送礼物，再说饿；你去碰程序坞它先跟你，礼物不会丢") func order() {
        let r = home(.left), b = r.brain; b.hungry = true; b.bring(.note, from: "网易云音乐"); r.run(3); #expect(b.holding == .note && !b.holdsBowl); r.stay(5, 1); #expect(b.mode == .perch && b.holding == nil); r.leave(); r.run(3); #expect(b.holding == .note)
        b.tap(.gift); r.run(3); #expect(b.holdsBowl)
    }
}

@Suite("节日换装") struct OutfitTests {
    @Test("元旦戴尖角帽，春节从除夕系到元宵，中秋、万圣、圣诞各有各的，平常不穿") func days() {
        for (y, m, d, o) in [(2026, 12, 31, Outfit.party), (2027, 1, 1, .party), (2027, 1, 3, .party), (2027, 2, 5, .scarf), (2027, 2, 6, .scarf), (2027, 2, 20, .scarf), (2026, 9, 25, .rabbit), (1995, 9, 9, .rabbit), (2026, 10, 31, .witch), (2026, 12, 24, .santa), (2026, 12, 25, .santa)] { #expect(Outfit.on(Clock.day(y, m, d), calendar: Clock.zone) == o, "\(y)-\(m)-\(d)") }
        for (y, m, d) in [(1995, 10, 9), (2026, 12, 28), (2027, 1, 5), (2027, 2, 4), (2027, 2, 21), (2025, 8, 8), (2026, 7, 1), (2026, 9, 20)] { #expect(Outfit.on(Clock.day(y, m, d), calendar: Clock.zone) == nil, "\(y)-\(m)-\(d)") }
    }
}

@Suite("陪你打字") struct TypingTests {
    /// 按这个速度敲几秒，返回换了几次手、两只爪子高低分明的时间占多少、抬得最高时有几个爪子高
    private func type(_ r: Rig, _ perSecond: CGFloat, _ seconds: CGFloat = 5) -> (swaps: Int, clear: CGFloat, high: CGFloat) {
        let b = r.brain; var due: CGFloat = 0, swaps = 0, side = 0, clear = 0, all = 0, high: CGFloat = 0
        r.run(seconds) { t in
            if t >= due { b.typed(1); due += 1 / perSecond }; guard t > 0.6 else { return }
            let (x, y) = b.pawHeights; all += 1; high = max(high, x, y); if abs(x - y) > 17 { clear += 1; let now = x > y ? 1 : 2; if side != 0, now != side { swaps += 1 }; side = now }
        }
        return (swaps, CGFloat(clear) / CGFloat(all), high / 16.8)
    }
    @Test("看得清：抬起来比爪子本身高得多，敲多快都有一只举着、一只落下，敲一下换一次手", arguments: Side.allCases) func visible(side: Side) {
        for speed in [2, 4, 7, 10] as [CGFloat] {
            let r = Rig(side), b = r.brain; r.pointer = CGPoint(x: 900, y: 500); r.run(3); let q = type(r, speed); #expect(q.high > 1.5, "\(speed)：只抬了 \(q.high) 个爪子高"); #expect(q.clear > 0.62, "\(speed)：看得清的时间只占 \(q.clear)"); #expect(abs(CGFloat(q.swaps) - 4.4 * speed) < max(3, speed * 0.6), "\(speed)：换手 \(q.swaps) 次"); #expect(b.mode == .hide && b.desk > 0.95)
        }
    }
    @Test("一下不落：忽快忽慢地敲，每敲一下都在 60 毫秒内换手") func follows() {
        for side in Side.allCases {
            let r = Rig(side), b = r.brain; r.pointer = CGPoint(x: 900, y: 500); r.run(3); b.typed(1); r.run(0.6); let gaps: [CGFloat] = [0.09, 0.11, 0.07, 0.14, 0.08, 0.1, 0.24, 0.06, 0.09, 0.12, 0.07, 0.31, 0.08, 0.1, 0.06, 0.13, 0.09, 0.2]; var missed = 0
            for k in 0..<72 { let was = b.tapSide; b.typed(1); var late: CGFloat = 0; let gap = gaps[k % gaps.count]; r.run(gap) { t in if b.tapSide != was, late == 0 { late = max(t, 0.001) } }; if late == 0 || late > 0.06 { missed += 1 } }; #expect(missed == 0, "\(side)：漏了 \(missed) 下")
        }
    }
    @Test("手和身体的比例和平时一样：胳膊不比坐着时的前腿长，爪子一样大") func proportions() {
        let leg = hypot(Pose.sit[.ffx] - Pose.sit[.chx] - 1, Pose.sit[.ffy] - Pose.sit[.chy] - 4)
        for s in [-1, 1] as [CGFloat] { for i in 0...10 { let up = CGFloat(i) / 10, a = TypeArt.shoulder(s), p = TypeArt.paw(s, up); #expect(hypot(a.x - p.x, a.y - p.y) <= leg + 0.5, "\(up)") } }; #expect(TypeArt.pawScale == 1)
    }
    @Test("趴在标题栏里打字也不戳进菜单栏") func low() {
        let r = Rig(.left), b = r.brain, s = CGRect(x: 0, y: 0, width: 1920, height: 1080); b.size = 60; b.yard = Yard(id: "主", screen: s, menuBar: 30, windows: [WindowBox(id: 3, app: "终端", frame: CGRect(x: 59, y: 30, width: 1861, height: 1050))], keepOut: .zero); b.move(to: .window(app: "终端", at: 0.3)); r.pointer = CGPoint(x: 900, y: 800); r.run(3); #expect(b.seat == 3)
        let q = type(r, 6); #expect(q.high > 1.4 && q.clear > 0.5, "\(q)"); #expect(b.head.y - 30.5 * b.scale >= 29, "头顶 \(b.head.y - 30.5 * b.scale)")
    }
    @Test("停下来先放下爪子，过几秒收起键盘，歇下来不耗电", arguments: Side.allCases) func stops(side: Side) {
        let r = Rig(side), b = r.brain; r.pointer = CGPoint(x: 900, y: 500); r.run(3); _ = type(r, 5, 2); r.run(1.2); let h = b.pawHeights; #expect(max(h.0, h.1) < 3 && b.desk > 0.9); r.run(6); #expect(b.desk == 0); var still = 0; r.run(4) { _ in if b.canRest { still += 1 } }; #expect(still > 380, "\(still)")
    }
    @Test("两下之间画面不动就歇着，不是一直在画；歇过以后接着敲还跟得上", arguments: Side.allCases) func thrifty(side: Side) {
        let r = Rig(side), b = r.brain; r.pointer = CGPoint(x: 900, y: 500); r.run(3); _ = type(r, 2, 2); var due: CGFloat = 0, still = 0, all = 0; r.run(6) { t in if t >= due { b.typed(1); due += 0.5 }; all += 1; if b.canRest { still += 1 } }; #expect(CGFloat(still) / CGFloat(all) > 0.55, "\(still)/\(all)")
        b.typed(1); r.tick(); while !b.canRest { r.tick() }; let up = b.pawHeights.0 > b.pawHeights.1; #expect(b.napTime < 0.55); b.rest(0.3); b.typed(1); r.run(0.15); #expect((b.pawHeights.0 > b.pawHeights.1) != up); r.tick(); while !b.canRest { r.tick() }; b.rest(b.napTime); r.run(0.3); #expect(max(b.pawHeights.0, b.pawHeights.1) < 3); b.rest(5); r.run(1.5); #expect(b.desk == 0)
    }
    @Test("住在窗口上也一样看得清") func onWindow() {
        let r = Rig(.left), b = r.brain, s = CGRect(x: 0, y: 0, width: 1920, height: 1080); b.yard = Yard(id: "主", screen: s, menuBar: 30, windows: [WindowBox(id: 2, app: "微信", frame: CGRect(x: 1000, y: 420, width: 600, height: 400))], keepOut: .zero); b.move(to: .window(app: "微信", at: 0.5)); r.pointer = CGPoint(x: 900, y: 1000); r.run(3); #expect(b.seat == 2)
        for speed in [3, 8] as [CGFloat] { let q = type(r, speed); #expect(q.high > 1.4 && q.clear > 0.5 && b.seat == 2, "\(speed) \(q)") }; r.run(9); var still = 0; r.run(4) { _ in if b.canRest { still += 1 } }; #expect(still > 380)
    }
    @Test("在忙别的时候不理会打字") func busy() { let r = Rig(.left), b = r.brain; r.stay(5, 1); b.typed(5); r.stay(5, 0.3); #expect(b.mode == .perch && b.desk == 0) }
}
