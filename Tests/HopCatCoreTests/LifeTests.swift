import CoreGraphics
import Testing
@testable import HopCatCore

private let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
private func box(_ id: Int, _ app: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> WindowBox { WindowBox(id: id, app: app, frame: CGRect(x: x, y: y, width: w, height: h)) }
private let places = Ledges.find([box(1, "备忘录", 300, 250, 500, 300), box(2, "微信", 1000, 420, 600, 400), box(4, "日历", 1300, 120, 400, 200)], screen: screen, menuBar: 30, keepOut: .zero)
private let full = Ledges.find([box(1, "终端", 57, 30, 1863, 1050)], screen: screen, menuBar: 30, keepOut: CGRect(x: 0, y: 0, width: 90, height: 1080))

private func rig(_ side: Side = .left, seed: UInt64 = 7, ledges: [Ledge] = places) -> Rig { let r = Rig(side, seed: seed); r.brain.ledges = ledges; r.brain.temperLock = .calm; r.pointer = CGPoint(x: 900, y: 1000); r.run(1); return r }
/// 在它身上来回蹭
private func stroke(_ r: Rig, _ seconds: CGFloat) { r.run(seconds) { t in let c = r.brain.petSpot, w = sin(t * 9) * 10; r.pointer = r.sim.side == .bottom ? CGPoint(x: c.x + w, y: c.y - 6) : CGPoint(x: c.x + (r.sim.side == .left ? 6 : -6), y: c.y + w) } }

@Suite("吃饭和撒泼") struct MealTests {
    @Test("饿了叼着空碗探头，安静等着，不跑出来催；一直歇着不耗电", arguments: Side.allCases) func waits(side: Side) {
        let r = rig(side), b = r.brain; r.pointer = CGPoint(x: 900, y: 500); b.hungry = true; r.run(3); var still = 0; r.run(20) { _ in #expect(b.mode == .hide); if b.canRest { still += 1 } }; #expect(b.holdsBowl && b.peek > 1.3 && still > 2200); #expect(b.takeCues().allSatisfy { !$0.touched })
    }
    @Test("点一下碗就倒粮，吃完躲回去；这顿就不饿了", arguments: Side.allCases) func feeds(side: Side) {
        let r = rig(side), b = r.brain; b.hungry = true; r.run(3); let p = b.head; r.pointer = p; r.tick(); #expect(b.spot(at: p) == .bowl); b.tap(.bowl); var most: CGFloat = 0
        r.run(4) { _ in most = max(most, b.mat?.bowl ?? 0) }; #expect(b.mode == .life && most > 0.95 && (b.mat?.bowl ?? 1) < 0.6); r.pointer = CGPoint(x: 900, y: 1000); r.run(6)
        #expect(b.mode == .hide && !b.hungry && b.mat == nil); #expect(b.takeDeeds() == [.ate(fed: true)]); let c = b.takeCues(); #expect(c.contains { $0.cue == .eat && $0.touched } && c.contains { $0.cue == .happy })
    }
    @Test("空碗没人理，等你停手了才闹，只闹一次，闹完自己翻粮吃", arguments: Side.allCases) func tantrum(side: Side) {
        let r = rig(side), b = r.brain; b.hungry = true; b.rest(400); r.run(5); #expect(b.mode == .hide)   // 你还在忙，不闹
        b.free = true; var kicked = 0; r.run(20) { _ in if b.life?.act == .tantrum { kicked += 1 } }; #expect(kicked > 300); #expect(b.takeDeeds() == [.tantrum, .ate(fed: false)] && !b.hungry); #expect(b.takeCues().allSatisfy { !$0.touched })
        let q = rig(side), c = q.brain; c.hungry = true; c.free = true; q.run(20); #expect(c.takeDeeds().isEmpty)   // 刚饿，先等等
    }
    @Test("闹到一半你回来了，马上收；这一顿不会再闹第二次") func once() {
        let r = rig(), b = r.brain; b.hungry = true; b.rest(400); b.free = true; r.run(3); #expect(b.life?.act == .tantrum); b.free = false; r.run(0.6); #expect(b.mode == .hide && b.mat == nil); r.run(4); #expect(b.holdsBowl)
        b.free = true; var again = false; r.run(20) { _ in again = again || b.life?.act == .tantrum }; #expect(!again && b.takeDeeds().contains(.ate(fed: false)))
    }
}

@Suite("上厕所和跑酷") struct ToiletTests {
    @Test("你在忙的时候憋着；你停手了才去废纸篓边上，拉完埋好才走", arguments: Side.allCases) func buries(side: Side) {
        let r = rig(side), b = r.brain; b.need = .poop; r.run(15); #expect(b.mode == .hide && b.takeDeeds().isEmpty)
        b.free = true; var heap: CGFloat = 0, sand: CGFloat = 0, far: CGFloat = 0, digging = 0; let trash = r.sim.state().icons.last!
        r.run(18) { _ in if b.life?.act == .poop, let m = b.mat { heap = max(heap, m.heap); sand = m.sand; if sand > 0.05, sand < 0.95 { digging += 1 }; far = max(far, abs(r.sim.state().along(m.at) - trash.along)) } }
        #expect(heap > 0.95 && sand > 0.95 && digging > 120, "\(heap) \(sand) \(digging)"); #expect(far < 80, "离废纸篓 \(far)"); #expect(b.takeDeeds().prefix(2) == [.pooped, .raced]); #expect(b.need == nil)
    }
    @Test("逛累了正趴在窗口上睡，想上厕所会起来去；饿了会回程序坞叼上碗", arguments: Side.allCases) func getsUp(side: Side) {
        let r = rig(side), b = r.brain; b.free = true; r.run(150); #expect(b.napping && b.canRest); b.need = .poop; r.tick(); #expect(!b.canRest); r.run(22); #expect(b.takeDeeds().prefix(2) == [.pooped, .raced])
        r.run(150); #expect(b.napping); b.hungry = true; r.run(3); #expect(b.holdsBowl); b.rest(400); r.run(20); #expect(b.takeDeeds() == [.tantrum, .ate(fed: false)])
    }
    @Test("饿着的时候不出去闲逛，叼着碗等") func staysHungry() { let r = rig(), b = r.brain; b.hungry = true; b.free = true; r.run(60) { _ in #expect(b.mode == .hide) }; #expect(b.holdsBowl) }
    @Test("去厕所的路上废纸篓那格没了，事情作罢，不会把后面的报信当成上厕所") func detour() {
        let r = rig(), b = r.brain; b.perform(.poop); while b.mode != .dash { r.tick() }; r.sim.names.removeLast(); r.run(0.4); #expect(b.mode == .hide)
        b.badges(["软件2": 1], front: nil); r.run(3.2); #expect(b.mode == .report && b.life == nil)
    }
    @Test("嘘嘘也要埋，不跑酷") func pee() { let r = rig(), b = r.brain; b.need = .pee; b.free = true; var sand: CGFloat = 0; r.run(12) { _ in sand = max(sand, b.mat?.sand ?? 0) }; #expect(sand > 0.95 && b.takeDeeds() == [.peed]) }
    @Test("跑酷只踩程序坞、窗口边和屏幕边，跑完回家", arguments: Side.allCases, [true, false]) func race(side: Side, many: Bool) {
        let r = rig(side, ledges: many ? places : full), b = r.brain; b.perform(.race); var ran = 0, t: CGFloat = 0, end: CGFloat = 0
        r.run(16) { _ in
            t += r.dt; if b.mode == .life { end = t }; guard b.grounded else { return }; ran += 1; let f = b.feet
            #expect(f.y < screen.maxY + 1 && b.ledges.contains { abs($0.y - f.y) < 2 && f.x >= $0.from - 2 && f.x <= $0.to + 2 } || abs(r.sim.state().normal(f) - r.sim.state().edge) < 6 || f.x < 4 || f.x > 1916, "\(f)")
        }
        #expect(ran > 150 && end > 2.5 && end < 13, "\(ran) \(end)"); #expect(b.mode == .hide && b.takeDeeds() == [.raced])
    }
    @Test("不管在干什么，你一动，不到半秒就收得干干净净", arguments: [Act.tantrum, .pee, .poop, .race]) func flees(act: Act) {
        for i in 0..<24 {
            let r = rig(i % 2 == 0 ? .left : .bottom, seed: UInt64(i + 5)), b = r.brain; if act == .tantrum { b.hungry = true; b.rest(400) } else { b.need = act == .pee ? .pee : .poop }
            b.free = true; r.run(0.6 + CGFloat(i) * (act == .race ? 0.55 : 0.38) + (act == .race ? 3 : 0)); let out = b.mode != .hide; b.free = false; var t: CGFloat = 0; while b.mode != .hide, t < 2 { r.tick(); t += r.dt }
            #expect(t < 0.5, "\(act) 第 \(i) 次用了 \(t) 秒"); if out, !b.takeDeeds().contains(.raced) { r.run(0.25); #expect(b.mat == nil && b.peek < 0.05, "\(act) \(i)") }
        }
    }
    @Test("你点名让它表演时，不怕你动；去碰程序坞它还是先跟你", arguments: Act.allCases) func onDemand(act: Act) {
        let r = rig(), b = r.brain; b.perform(act); var saw = false; r.run(22) { t in r.pointer = CGPoint(x: 900 + sin(t * 3) * 200, y: 600); saw = saw || b.life?.act == act }
        switch act { case .blanket: #expect(saw && b.life?.act == .blanket); case .hello: #expect(saw && b.mode == .hide); default: #expect(saw && b.mode == .hide && !b.takeDeeds().isEmpty, "\(act) \(b.mode)") }   // 盖毯子要陪三分钟，迎接不用记
        b.perform(act); r.run(2); #expect(r.settle(5) < 1.6); r.run(1); #expect(b.mat == nil)
    }
}

@Suite("摸、戳、打滚") struct TouchTests {
    @Test("路过、随手点一下不接，让你点到后面的东西；停住片刻才算在逗它", arguments: Side.allCases) func lingers(side: Side) {
        let r = rig(side), b = r.brain, h = b.head; r.pointer = h; r.run(0.15); #expect(b.spot(at: h) == nil); r.run(0.4); #expect(b.spot(at: b.head) == .cat); r.pointer = CGPoint(x: 900, y: 500); r.tick(); #expect(b.spot(at: r.pointer!) == nil)
    }
    @Test("戳一下会应一声；连着戳会哈气躲起来") func pokes() {
        let r = rig(), b = r.brain; r.pointer = b.head; r.run(0.6); b.tap(.cat); #expect(b.takeCues().map(\.cue) == [.hi]); r.run(4); let m = b.mood
        for _ in 0..<5 { b.tap(.cat); r.run(0.3) }; #expect(b.takeCues().map(\.cue).last == .hiss && b.mood < m); r.run(1); #expect(b.peek < 0.1); r.pointer = CGPoint(x: 900, y: 1000); r.run(10); #expect(b.peek > 0.8)
    }
    @Test("摸舒服了翻肚皮打滚，一直摸一直滚，手拿开就起来回家", arguments: Side.allCases) func rolls(side: Side) {
        let r = rig(side), b = r.brain; stroke(r, 1.2); #expect(b.purring && b.mode == .hide); stroke(r, 4); #expect(b.life?.act == .roll && b.purring); stroke(r, 5); #expect(b.life?.act == .roll)
        r.pointer = CGPoint(x: 900, y: 1000); r.run(4); #expect(b.mode == .hide && !b.purring && b.takeDeeds() == [.rolled])
    }
    @Test("摸的时候手蹭进程序坞一点点，它不会跳走；真往程序坞里去才跟上来", arguments: Side.allCases) func sloppyHand(side: Side) {
        let r = rig(side), b = r.brain; stroke(r, 1); let c = b.head, s = r.sim.state(); var left = false
        r.run(2) { t in let q = s.along(c) + sin(t * 9) * 9, n = s.edge + 6 + sin(t * 14) * 14; r.pointer = s.point(q, n); left = left || ![.hide, .life].contains(b.mode) && b.life == nil }; #expect(!left)
        let k = rig(side), d = k.brain; stroke(k, 1); #expect(k.settle(9) < 0.8 && d.current == 9)
    }
    @Test("闹脾气的时候摸它，先哄好才打滚") func sulking() { let r = rig(), b = r.brain; b.temperLock = nil; b.mood = -0.8; r.run(1); stroke(r, 1); #expect(!b.purring && b.temperID == .sulk) }
}

@Suite("声音") struct SoundTests {
    @Test("八个品种的叫声、呼噜一条不少，要署名的作者都写上了") func complete() { #expect(SoundKit.missing.isEmpty, "缺 \(SoundKit.missing)"); #expect(SoundKit.credits.contains("Department64") && SoundKit.credits.contains("jerry.berumen")) }
}

@Suite("秋千遥控器") struct SwingTests {
    func up(_ auto: Bool) -> Rig { let r = rig(), b = r.brain; b.swingPivot = CGPoint(x: 1050, y: 30); b.playing(true); if !auto { r.run(17); #expect(b.mode == .hide); b.pointerOnMusic = true }; r.run(1.5); #expect(b.mode == .swing); return r }
    @Test("自己下来的时候，路过点一下不算；你叫下来的，点一下就算") func deliberate() {
        let r = up(true), b = r.brain; r.pointer = b.petSpot; r.tick(); #expect(b.spot(at: b.petSpot) == nil); r.run(0.6) { _ in r.pointer = b.petSpot }; #expect(b.spot(at: b.petSpot) == .swing)
        let q = up(false), c = q.brain; c.pointerOnMusic = false; q.run(0.3); #expect(c.spot(at: c.petSpot) == .swing && c.spot(at: CGPoint(x: 1050, y: 400)) == nil)
    }
    @Test("点了暂停，它停下来等你，不会立刻走；一直不理才走；之后还能叫下来接着放") func pause() {
        let r = up(false), b = r.brain; b.pointerOnMusic = false; b.remote("暂停", paused: true); r.run(2); b.playing(false); r.run(3); #expect(b.mode == .swing); r.run(8); #expect(b.mode == .hide)
        b.pointerOnMusic = true; r.run(1); #expect(b.mode == .swing); b.playing(true); b.pointerOnMusic = false; r.run(1); #expect(b.headphones)
    }
    @Test("操作完有字告诉你干了什么") func says() { let r = up(false), b = r.brain; b.remote("音量 45%"); r.run(0.3); #expect(b.bubble?.text == "音量 45%"); r.run(3); #expect(b.bubble == nil)
        b.swingPivot = CGPoint(x: 1900, y: 30); b.say("点我暂停 · 双击下一首 · 滚动调音量", 3); r.run(0.3); #expect(b.bubble!.rect.maxX <= 1920) }
    @Test("菜单打开时让开") func menu() { let r = up(false), b = r.brain; b.menuOpen = true; r.run(1); #expect(b.mode == .hide); b.menuOpen = false }
}

@Suite("乱来也不出事") struct LifeMonkey {
    @Test("随机点名、喂食、戳、停手、碰程序坞：不卡死、不出界、不留东西", arguments: Side.allCases) func monkey(side: Side) {
        let r = Rig(side), b = r.brain; b.ledges = places; b.swingPivot = CGPoint(x: 1050, y: 30); var seed: UInt64 = 11; func rand() -> CGFloat { seed = seed &* 16807 % 2147483647; return CGFloat(seed) / 2147483647 }
        for round in 0..<60 {
            b.breed = Breed.all[Int(rand() * 8)]; b.size = 34 + rand() * 42
            for _ in 0..<420 {
                let e = rand(); if e < 0.004 { b.perform(Act.allCases[Int(rand() * 6)]) } else if e < 0.007 { b.hungry.toggle() } else if e < 0.009 { b.need = rand() < 0.5 ? .poop : .pee } else if e < 0.013 { b.free.toggle() } else if e < 0.016 { b.playing(!b.headphones) } else if e < 0.02 { r.go(rand() * 19) } else if e < 0.03 { r.pointer = CGPoint(x: rand() * 1920, y: rand() * 1080) } else if e < 0.036 { r.pointer = b.petSpot } else if e < 0.042, let p = r.pointer, let s = b.spot(at: p) { b.tap(s) } else if e < 0.044 { b.menuOpen.toggle() } else if e < 0.046 { b.ledges = rand() < 0.4 ? [] : rand() < 0.5 ? full : places } else if e < 0.048 { b.badges(rand() < 0.5 ? ["软件2": Int(rand() * 5)] : [:], front: nil) }
                r.tick(); #expect(b.feet.x.isFinite && b.feet.y.isFinite && b.pose.v.allSatisfy(\.isFinite) && b.fade.isFinite && b.spin.isFinite); if ![.swing, .hide].contains(b.mode) { #expect(screen.insetBy(dx: -70, dy: -70).contains(b.feet), "\(b.mode) \(String(describing: b.life?.act)) \(b.feet)") }
            }
            b.menuOpen = false; b.playing(false); b.hungry = false; b.need = nil; b.free = false; b.queue = []; r.leave(); r.run(24); #expect(b.mode == .hide && b.mat == nil && b.life == nil, "\(round): \(b.mode) \(String(describing: b.life?.act))"); if round % 6 == 0 { r.stay(5, 3); #expect(b.mode == .perch && b.current == 5, "\(round) \(b.mode)"); r.leave(); r.run(2) }
        }
    }
    @Test("关掉动态效果时不跑酷、不撒泼，饭照吃") func reduced() {
        let r = rig(), b = r.brain; b.reducedMotion = true; b.need = .poop; b.hungry = true; b.rest(400); b.free = true; r.run(15); #expect(!b.takeDeeds().contains(.raced) && b.life?.act != .tantrum); b.free = false; b.hungry = true; r.run(1); b.feed(); r.run(12); #expect(b.takeDeeds().contains(.ate(fed: true)))
    }
}
