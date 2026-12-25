import CoreGraphics
import Testing
@testable import HopCatCore

private let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
private func box(_ id: Int, _ app: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> WindowBox { WindowBox(id: id, app: app, frame: CGRect(x: x, y: y, width: w, height: h)) }

@Suite("窗口边上哪里能站") struct LedgeTests {
    func find(_ w: [WindowBox]) -> [Ledge] { Ledges.find(w, screen: screen, menuBar: 30, keepOut: CGRect(x: 0, y: 0, width: 90, height: 1080)) }

    @Test("窗口上沿能站；被前面的窗口挡住的一段不能站") func covered() {
        #expect(find([box(1, "备忘录", 400, 300, 600, 400)]).map { [$0.y, $0.from, $0.to] } == [[300, 424, 976]])
        let both = find([box(2, "前", 600, 200, 200, 500), box(1, "后", 400, 300, 600, 400)]).filter { $0.app == "后" }
        #expect(both.count == 2 && both[0].to <= 600 && both[1].from >= 800)
        #expect(find([box(2, "前", 100, 40, 1800, 1000), box(1, "后", 400, 300, 600, 400)]).allSatisfy { $0.app == "前" })
    }
    @Test("顶着菜单栏的大窗口：站在标题栏里，不压正文，也不碰程序坞") func maximized() {
        let l = find([box(1, "终端", 57, 30, 1863, 1050)]); #expect(l.count == 1 && l[0].inside && l[0].y == 68 && l[0].from >= 90 && l[0].to <= 1920)
    }
    @Test("太小的窗口、跑到屏幕外面的窗口不算") func tiny() {
        #expect(find([box(1, "小", 400, 300, 120, 80), box(2, "外", 2000, 300, 600, 400), box(3, "底", 400, 1075, 600, 400)]).isEmpty)
    }
}

@Suite("溜出来探险") struct RoamTests {
    let places = Ledges.find([box(1, "备忘录", 300, 250, 500, 300), box(2, "微信", 1000, 420, 600, 400), box(3, "终端", 700, 700, 500, 300), box(4, "日历", 1300, 120, 400, 200)], screen: screen, menuBar: 30, keepOut: .zero)
    func rig(_ side: Side = .left, seed: UInt64 = 7) -> Rig { let r = Rig(side, seed: seed); r.brain.ledges = places; r.pointer = CGPoint(x: 900, y: 1000); r.run(0.5); return r }

    @Test("你没停手它不出来；停手后它自己溜出来，只走在窗口边上", arguments: Side.allCases) func sneaks(side: Side) {
        let r = rig(side), b = r.brain; r.run(20); #expect(b.mode == .hide)
        b.free = true; r.run(6); #expect(b.trip != nil); var walked = 0
        r.run(70) { _ in if b.walking { walked += 1; #expect(places.contains { abs($0.y - b.feet.y) < 1 && b.feet.x >= $0.from - 1 && b.feet.x <= $0.to + 1 }, "\(b.feet)") } }; #expect(walked > 200)
    }
    @Test("不管它正在干什么，你一动，它不到半秒就没影了，过一会儿才在程序坞探头") func flees() {
        for i in 0..<60 {
            let r = rig(seed: UInt64(i + 3)), b = r.brain; b.free = true; r.run(2 + CGFloat(i) * 0.9); let at = b.feet, out = b.mode != .hide
            b.free = false; var t: CGFloat = 0; while b.mode != .hide, t < 2 { r.tick(); t += r.dt; if b.mode != .hide, b.fade > 0.3 { #expect(hypot(b.feet.x - at.x, 0) < 60, "跑过了内容区") } }
            #expect(t < 0.5, "第 \(i) 次用了 \(t) 秒"); if out { #expect(b.peek == 0); r.run(0.8); #expect(b.peek < 0.05); r.run(2.5); #expect(b.peek > 0.8) }
        }
    }
    @Test("逛三个以上不同的软件，累了找个窗口趴着睡，之后不再动") func tour() {
        for s in 1...6 as ClosedRange<UInt64> {
            let r = rig(seed: s * 97), b = r.brain; b.free = true; r.run(150); #expect(Set(b.takeVisits()).count >= 3); #expect(b.mode == .roam && b.napping, "\(s): \(b.mode)")
            _ = b.takeEffects(); b.rest(80); r.run(1); var still = 0; r.run(20) { _ in if b.canRest { still += 1 } }; #expect(still > 2300); #expect(places.contains { abs($0.y - b.feet.y) < 1 })
        }
    }
    @Test("一次离开只逛一趟；回来再走开，才会有下一趟") func oncePerAbsence() {
        let r = rig(), b = r.brain; b.free = true; r.run(120); let first = b.takeVisits().count; r.run(120); #expect(first > 0 && b.takeVisits().isEmpty)
        b.free = false; r.run(3); b.free = true; r.run(40); #expect(!b.takeVisits().isEmpty)
    }
    @Test("来消息先回来报信；你碰程序坞它马上到") func priorities() {
        let r = rig(), b = r.brain; b.free = true; r.run(12); #expect(b.mode == .roam); b.badges(["软件2": 1], front: nil); r.run(4.5); #expect(b.mode == .report)
        r.run(9); let q = rig(), c = q.brain; c.free = true; q.run(12); c.free = false; #expect(q.settle(5) < 0.9)
    }
    @Test("脚下的窗口关了，不会悬在半空") func windowClosed() {
        for s in 1...20 as ClosedRange<UInt64> { let r = rig(seed: s * 31), b = r.brain; b.free = true; var t = 0; while !b.settledOnLedge, t < 12000 { r.tick(); t += 1 }; r.run(CGFloat(s) / 4); let on = b.outside; b.ledges = []; r.run(1); #expect(on && !b.outside, "\(s)") }
    }
    @Test("关掉了这个功能，就不出来") func off() { let r = rig(), b = r.brain; b.roamsOn = false; b.free = true; r.run(20); #expect(b.mode == .hide && b.trip == nil) }
    @Test("先逛程序坞里的软件，站在写着名字的气泡上；没有窗口可去就逛完回去，不再出来", arguments: Side.allCases) func browsesDock(side: Side) {
        let r = rig(side), b = r.brain; b.ledges = []; b.free = true; var stood = Set<String>()
        r.run(90) { _ in #expect(!b.outside); if b.browsing { let n = r.sim.names[b.current]; stood.insert(n); #expect(b.bubble?.text == n); #expect(abs(b.feet.y - b.bubble!.rect.minY) < 1.5) } }
        #expect(!stood.isEmpty && Set(b.takeVisits()) == stood); #expect(b.mode == .hide && b.trip == nil); r.run(60); #expect(b.takeVisits().isEmpty)
    }
    @Test("走在菜单栏下面时，会去够状态栏里的图标") func menuIcons() {
        let r = rig(), b = r.brain; b.ledges = Ledges.find([box(1, "终端", 57, 30, 1863, 1050)], screen: screen, menuBar: 30, keepOut: CGRect(x: 0, y: 0, width: 90, height: 1080))
        b.menuIcons = [MenuIcon(x: 1290, app: "Docker"), MenuIcon(x: 1450, app: "企业微信"), MenuIcon(x: 1510, app: "微信")]; b.free = true; var reached: [CGFloat] = []
        r.run(150) { _ in if b.reaching { reached.append(b.feet.x) } }; let v = Set(b.takeVisits())
        #expect(v.contains("终端") && !v.isDisjoint(with: ["Docker", "企业微信", "微信"])); #expect(reached.allSatisfy { x in b.menuIcons.contains { abs($0.x - x) < 30 } }); #expect(b.napping)
    }
    @Test("只有一个顶着菜单栏的大窗口时，压低身子走，不戳进菜单栏") func low() {
        let r = rig(), b = r.brain; b.ledges = Ledges.find([box(1, "终端", 57, 30, 1863, 1050)], screen: screen, menuBar: 30, keepOut: CGRect(x: 0, y: 0, width: 90, height: 1080)); b.free = true; var top: CGFloat = 999
        r.run(90) { _ in if b.mode == .roam, b.settledOnLedge { top = min(top, b.crown) } }; #expect(top >= 29, "头顶 \(top)"); #expect(b.takeVisits().contains("终端"))
    }
    @Test("你不在的时候报的信，等你回来再报一次") func missed() {
        let r = rig(), b = r.brain; b.roamsOn = false; b.away = true; b.badges(["软件2": 1], front: nil); r.run(3.2); #expect(b.mode == .report); r.run(8); #expect(b.mode == .hide); r.run(5); #expect(b.mode == .hide)
        b.away = false; r.run(3.5); #expect(b.mode == .report); r.run(8); b.away = true; r.run(1); b.away = false; r.run(3); #expect(b.mode == .hide)
    }
}
