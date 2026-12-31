import CoreGraphics

public enum Mode: String, Sendable { case hide, hop, perch, dash, skid, pat, report, dizzy, swing, roam, life, loose, meet, visit }

public enum Grain: Sendable { case kibble, sand }

/// 一次性的小特效，由界面层画出来就不管了
public enum Effect: Sendable {
    case dust(CGPoint, CGVector)
    case heart(CGPoint)
    case note(CGPoint, CGVector)
    case snore(CGPoint, CGFloat)
    case alert(CGPoint)
    case pawPrint(CGPoint, size: CGFloat, angle: CGFloat)
    /// 溜达时留下的小脚印，朝左或朝右
    case step(CGPoint, CGFloat)
    /// 猫粮渣、猫砂；眼泪；臭味
    case grain(CGPoint, CGVector, Grain)
    case tear(CGPoint, CGVector)
    case whiff(CGPoint)
    /// 羽毛碎屑；收下的礼物
    case fluff(CGPoint, CGVector)
    case gift(CGPoint, Gift)
}

/// 小猫的脑子：每帧看一眼鼠标和程序坞，决定跑、跳、报信还是歇着。
/// 不碰系统接口，所以能用模拟的程序坞完整检查。
public final class Brain {
    // MARK: 设置
    public var breed = Breed.all[0] { didSet { if breed.id != oldValue.id { energy = breed.energy; mood = breed.mood; feeling = .calm } } }
    /// 不为空时锁定一种脾气，不再自己变
    public var temperLock: TemperID?
    /// 坐着多高
    public var size: CGFloat = 46
    /// 慢半拍的程度、跳多高，1 是默认
    public var lag: CGFloat = 1, bounce: CGFloat = 1
    public var reportsOn = true { didSet { if !reportsOn { queue = [] } } }
    public var swingsOn = true
    /// 你不在的时候可以溜出来逛逛
    public var roamsOn = true
    public var reducedMotion = false
    public var night = false
    /// 脾气变化的快慢。1 适合演示，常驻时要慢得多
    public var pace: CGFloat = 1
    public var measure: (String) -> CGFloat = { CGFloat($0.count) * 13 }
    var seed: UInt64 = 88172645463325252

    // MARK: 从外面看到的
    public private(set) var dock = DockState()
    public var pointer: CGPoint?
    /// 正在启动、还没打开的软件
    public var launching: Set<String> = []
    /// 秋千挂在哪（菜单栏上小猫头图标的正下方）；没有就不荡
    public var swingPivot: CGPoint?
    /// 鼠标停在那个图标上：放歌时能把它叫下来
    public var pointerOnMusic = false
    /// 图标的菜单正开着，别挡住
    public var menuOpen = false
    /// 到饭点了，还没吃
    public var hungry = false { didSet { if hungry, !oldValue { hungryFor = 0; fussed = false; calling = 8 } } }
    /// 该上厕所了：嘘嘘还是拉臭臭
    public var need: Act?
    /// 过节穿什么
    public var outfit: Outfit?
    /// 离开程序坞时活动的那块屏幕
    public var yard = Yard()
    /// 你把它放在哪儿住；空就是程序坞
    public internal(set) var nest: Nest?
    /// 你正拿着逗猫棒，鼠标就是棒子尖
    public var wand = false { didSet { if !wand { feather = nil } } }
    /// 你切换软件、搜索、叫 Siri 时过来陪着；下次叫 Siri 时它会不会吃醋；迎接你时说什么
    public var visitsOn = true, envious = false, greeting = "你回来啦"
    /// 有全屏软件挡着时先别出来，等退出全屏再报信、再荡秋千
    public var holdOn = false
    /// 你停手够久、也没在开会看视频：现在可以溜出来。变成否的那一刻，它立刻躲好
    public var free = false { didSet { if !free { tours = 0 } } }
    /// 你不在电脑前。这时候报的信你看不到，等你回来再报一次
    public var away = false { didSet { if oldValue, !away { for id in missed.sorted() where known?[id] != nil && !queue.contains(id) { told.remove(id); queue.append(id) }; missed = [] } } }
    /// 窗口边上能站的地方
    public var ledges: [Ledge] = []
    public var menuIcons: [MenuIcon] = []
    public private(set) var headphones = false
    public internal(set) var effects: [Effect] = []

    // MARK: 状态
    public internal(set) var mode = Mode.hide
    public internal(set) var current = 0 { didSet { currentID = icon(current).id } }
    private var currentID = ""
    public private(set) var hovered: Int?
    public internal(set) var feet = CGPoint.zero
    /// 沿程序坞方向的位置
    public internal(set) var along: CGFloat = 0
    /// 躲着的时候探出来多少，0 完全藏住
    public internal(set) var peek: CGFloat = 0
    public var energy: CGFloat = 0.5, mood: CGFloat = 0.25
    public internal(set) var queue: [String] = []
    var pose = Pose.sit
    private(set) var eyes = Eyes.normal, gaze = CGPoint.zero, turnedAway = false, armInFront = false
    var tilt: CGFloat = 0, facing: CGFloat = 1, turn: CGFloat = 1, pitch: CGFloat = 0, speed: CGFloat = 0, fade: CGFloat = 1
    var spin: CGFloat = 0
    private(set) var squash: CGFloat = 0, nod: CGFloat = 0
    var life: Life?, mat: Mat?, wanted: Act?, errand: (act: Act, asked: Bool)?, deeds: [Deed] = [], cues: [Sound] = []
    var hungryFor: CGFloat = 0, fussed = false, bliss: CGFloat = 0, linger: CGFloat = 0, pokes: [CGFloat] = []
    var loose: Loose?, settled: CGFloat = 0, wallRight = false, feather: Feather?, worn = false, swat: CGFloat = 0, catches = 0
    var visit: Visit?, lens: CGFloat = 0, shrink: CGFloat = 1, skidding = false, comfortLeft: CGFloat = 0, blanket: CGFloat = 0
    /// 盖着毯子陪你时中途走开了，还剩多久没陪完
    var tuckLeft: CGFloat = 0
    /// 程序坞自动隐藏时：你正往边上推，还等多久；刚饿，叼着碗探头还剩多久；程序坞还在滑，或者随时会滑
    var waiting: CGFloat = 0, calling: CGFloat = 0, sliding: CGFloat = 0
    var guest: Guest?, duet: Duet?, plot: Plot?, lastPlot: Plot?, leaving: Breed?
    var present: (gift: Gift, app: String)?, presentLeft: CGFloat = 0, finds: [Find] = []
    /// 陪你打字：小键盘架出来多少，两只爪子各举多高（0 是落在键盘上），刚砸下去的那一下，敲得多快
    var desk: CGFloat = 0, paws: (CGFloat, CGFloat) = (0, 0), hit: CGFloat = 0, tempo: CGFloat = 0
    var dueTaps = 0, tapGap: CGFloat = 0, tapLeft: CGFloat = 0, tapSide = false
    var swingHold: CGFloat = 0, summoned = false, paused = false, said = "", saidLeft: CGFloat = 0
    var trip: Trip?, tours = 0, visits: [String] = [], shy: CGFloat = 0, stepSide = false, turnFrom: CGFloat = 1, cornerY: CGFloat = 0
    private(set) var time: CGFloat = 0
    var swingOut: CGFloat = 0, swingAngle: CGFloat = 0
    var clipped: Bool { mode == .hop && hopping.clip }

    private var feeling = TemperID.calm
    private var known: [String: Int]?, told: Set<String> = [], missed: Set<String> = []
    private var ownText = "", ownIndex = 0, ownID = "", ownOn = false, ownShown: CGFloat = 0
    private var t: CGFloat = 0, idle: CGFloat = 0, left: CGFloat = 0, wait: CGFloat = 0
    var act: CGFloat = 0, gait: CGFloat = 0, squashV: CGFloat = 0, quiet: CGFloat = 0
    private var normal: CGFloat = 0, peak: CGFloat = 0, brake: CGFloat = 0
    private var blink: CGFloat = 2, stroke: CGFloat = 0
    var happy: CGFloat = 0, pet: CGFloat = 0
    private var pointerAlong: CGFloat = 0, pointerV: CGFloat = 0, lastPointer: CGPoint?
    private(set) var pointerStill: CGFloat = 0
    private(set) var pointerSpeed: CGFloat = 0
    private var shakeDir: CGFloat = 0, shakeEdge: CGFloat = 0, turns: [CGFloat] = [], dizzySoon = false
    private var pendingPat: String?, dashTo: String?
    private var beatFrom: CGFloat = 0, lastBeat = -1, swingLeft: CGFloat = 0, swingSize: CGFloat = 0, swingKick: CGFloat = 0
    var nodLeft: CGFloat = 0
    private var hopping = Hop(), peekWant: CGFloat = 1

    private struct Hop {
        var t: CGFloat = 0, T: CGFloat = 1, from = CGPoint.zero, tilt: CGFloat = 0, out: CGFloat = 0, up: CGFloat = 0, dy: CGFloat = 0
        var to: () -> CGPoint = { .zero }, end: () -> Void = {}
        var clip = false, keepAlong = false, long = false, flip = false
    }

    public init() {}

    // MARK: 小工具
    public var scale: CGFloat { size / 100 }
    public var temperID: TemperID { temperLock ?? feeling }
    public var temper: Temper { Temper.of(temperID) }
    private var side: Side { dock.side }
    var hovering: Bool { hovered != nil }
    func random() -> CGFloat { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return CGFloat(seed % 1_000_003) / 1_000_003 }
    func random(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + random() * (b - a) }
    func icon(_ i: Int) -> DockIcon { dock.icons.indices.contains(i) ? dock.icons[i] : DockIcon(id: "", name: "", along: along, size: dock.cell, outer: dock.edge) }
    private func index(_ id: String) -> Int? { dock.icons.firstIndex { $0.id == id } }
    func setMode(_ m: Mode) { mode = m; t = 0; idle = 0; act = 0; left = 0; wait = 0 }
    public func takeEffects() -> [Effect] { defer { effects.removeAll() }; return effects }

    /// 头顶不够高（最上面那个图标），趴着，别戳进菜单栏
    var lowRoof: Bool { side.sideways && feet.y - 100 * scale < dock.menuBar }
    var innerStart: CGFloat { min(dock.start + 16, (dock.start + dock.end) / 2) }
    var innerEnd: CGFloat { max(dock.end - 16, (dock.start + dock.end) / 2) }
    private var peekFacing: CGFloat { side.sideways ? -side.sideFace : facing }

    // MARK: 站在哪
    /// 系统画的图标名字气泡。系统不告诉我们它在哪，按图标位置推算；间距和留白是在 macOS 27 上量出来的
    public func systemLabel(_ i: Int) -> CGRect { dock.bubble(i, width: max(40, measure(icon(i).name) + 28), gap: 1) }
    private func ownBubble(_ i: Int) -> CGRect { dock.bubble(i, width: max(40, measure(ownText) + 22), gap: 9) }
    /// 小猫自己的气泡：没有系统气泡可踩时拿来垫脚，也用来写报信内容
    public var bubble: (text: String, rect: CGRect, shown: CGFloat)? {
        if let remark { return remark }; if mode == .swing { return nil }
        guard ownShown > 0.02, dock.icons.indices.contains(ownIndex) else { return nil }
        return (ownText, ownBubble(ownIndex), ownShown)
    }
    func perch(_ i: Int) -> CGPoint {
        guard dock.icons.indices.contains(i) else { return feet }
        let mine = ownOn && ownIndex == i && hovered != i, r = mine ? ownBubble(i) : systemLabel(i), off = min(r.width / 2, 60 * scale) - (mine && side.sideways ? 14 * scale : 0)
        let x = side == .bottom ? r.midX : side == .left ? r.minX + off : r.maxX - off
        return CGPoint(x: x, y: r.minY + 0.5)
    }
    /// 躲在哪：平时在程序坞后面，逛到墙角时在屏幕的另一边
    var hideout: (side: Side, edge: CGFloat, along: CGFloat, screen: CGRect) { if let v = visitHideout { return v }; return walled ? (wallRight ? .right : .left, 0, cornerY, yard.screen) : inCorner ? (side == .right ? .left : .right, 0, cornerY, dock.screen) : (side, dock.edge, along, dock.screen) }
    func peekPlace(_ r: CGFloat) -> CGPoint { let h = hideout; return h.side.point(in: h.screen, h.along, h.edge + (h.side == .bottom ? r * 46 - 36 : r * 48 - 41) * scale) }
    var peekTilt: CGFloat { hideout.side.sideways ? hideout.side.out * 0.2 : 0 }
    var peekTurn: CGFloat { inCorner ? -hideout.side.sideFace : peekFacing }
    /// 躲着的时候，身子在程序坞后面的位置，头正好对上探出来的头
    func hiddenBody(_ r: CGFloat = 1) -> CGPoint { let p = peekPlace(r), f = side.sideways ? side.sideFace : facing; return CGPoint(x: p.x - f * 8 * scale, y: p.y + 67 * scale) }
    public var head: CGPoint {
        if desk > 0, mode == .hide || parked { return deskHead }
        if mode == .hide || inCorner { return peekPlace(peek) }
        if blanket > 0.5 { return CGPoint(x: feet.x, y: feet.y + NapArt.head.y * scale) }
        let x = pose[.hdx] * scale * turn, y = pose[.hdy] * scale; return CGPoint(x: feet.x + x * cos(tilt) - y * sin(tilt), y: feet.y + x * sin(tilt) + y * cos(tilt))
    }
    var swingRope: CGFloat { let u = clamp(swingOut, 0, 1); return ((18 + 86 * (1 - pow(1 - u, 3))) * size / 46) - 34 * (1 - u) }
    private var swingSeat: CGPoint { let p = swingPivot ?? .zero; return CGPoint(x: p.x + sin(swingAngle) * swingRope, y: p.y + cos(swingAngle) * swingRope) }

    // MARK: 外面告诉它的事
    public func update(_ s: DockState) {
        let moved = s.side != dock.side || s.screen != dock.screen, changed = s.icons.map(\.id) != dock.icons.map(\.id), slid = moved || !s.autohide ? 0 : s.edge - dock.edge
        dock = s; if abs(slid) > 0.01 { sliding = max(sliding, 0.5); shift(slid) }
        if moved { along = (s.start + s.end) / 2; peek = 0; tilt = 0; pitch = 0; quiet = 0; facing = 1; turn = 1; ownOn = false; hovered = nil; trip = nil; tidy(); mat = nil; feet = hiddenBody(0); setMode(.hide) }
        guard changed else { return }
        current = index(currentID) ?? s.nearest(along) ?? 0
        if let i = index(ownID) { ownIndex = i } else { ownOn = false }
        hovered = hovered.flatMap { _ in s.nearest(pointerAlong) }
    }

    /// 程序坞上现有的红点数字。第一次只记住现状，之后变多了才报。
    public func badges(_ now: [String: Int], front: String?) {
        defer { known = now }
        guard let known else { return }
        for (id, n) in now.sorted(by: { $0.key < $1.key }) {
            let old = known[id] ?? 0
            if n < old { told.remove(id) }
            if n > old, reportsOn, id != front, !told.contains(id), !queue.contains(id) { queue.append(id) }
        }
        for id in known.keys where now[id] == nil { told.remove(id); missed.remove(id); queue.removeAll { $0 == id } }
    }
    private func reportText(_ i: Int) -> String {
        let app = icon(i), n = known?[app.id] ?? 0
        return "\(app.name) \(n) \(app.id.contains("App Store") ? "个更新" : app.id.contains("System Settings") ? "条提醒" : "条新消息")"
    }

    public func playing(_ on: Bool) {
        guard on != headphones else { return }
        headphones = on; if on { paused = false; beatFrom = time; lastBeat = -1; swingLeft = 13; nodLeft = 20 }
    }
    public func songChanged() { guard headphones else { return }; swingLeft = 9; swingKick = 0.5; nodLeft = 20 }

    /// 你点了程序坞
    public func click() {
        guard let j = hovered else { return }
        told.remove(icon(j).id); missed.remove(icon(j).id); queue.removeAll { $0 == icon(j).id }
        if mode == .perch, current == j { pat() } else { pendingPat = icon(j).id }
    }
    /// 软件打开了
    public func opened(_ id: String) {
        launching.remove(id); guard mode == .perch, currentID == id else { return }
        happy = 1.3; feel(0.05); let h = head; for _ in 0..<3 { effects.append(.heart(CGPoint(x: h.x + random(-14, 14), y: h.y - 18 * scale))) }
    }
    private func pat() { pendingPat = nil; setMode(.pat) }
    func feel(_ m: CGFloat, _ e: CGFloat = 0) { mood = clamp(mood + m * breed.moody, -1, 1); energy = clamp(energy + e, 0, 1) }

    // MARK: 走一帧
    public func step(_ dt: CGFloat) {
        guard dt > 0 else { return }
        let n = max(1, Int((dt / 0.0084).rounded(.up))); for _ in 0..<n { tick(dt / CGFloat(n)) }
    }
    private func tick(_ dt: CGFloat) {
        time += dt; readPointer(dt); mind(dt); think(dt); tend(dt); dangle(dt); animate(dt)
        ownShown = clamp(ownShown + (ownOn && hovered != ownIndex ? dt : -dt) / 0.1, 0, 1)
    }
    /// 画面静止时可以停掉刷新，`napTime` 秒后再叫醒
    public private(set) var canRest = false
    public var napTime: CGFloat { dock.autohide && mode == .hide && peek == 0 && desk == 0 ? 60 : desk > 0 ? max(0.03, min(blink, tapLeft, tapGap > -0.5 ? tapGap + 0.5 : 9)) : max(0.05, asleep ? (snoring ? 6.5 - act : 60) : blink) }
    private var asleep: Bool { tucked && quiet > 25 || (mode == .hide || napping) && quiet > 9 || (parked || walled) && quiet > 30 }
    /// 刚睡着时打一阵呼噜，之后就安静睡，不在你眼前一直冒泡
    private var snoring: Bool { asleep && quiet < 60 && (dock.visible || napping || mode == .loose) }
    /// 停掉刷新期间过去的时间，一次补上
    public func rest(_ seconds: CGFloat) {
        time += seconds; mind(seconds); quiet += headphones ? 0 : seconds; comfortLeft = max(0, comfortLeft - seconds); visit?.age += seconds; if tucked { life!.t += seconds }; blink -= seconds; act += seconds; nodLeft -= seconds; if hungry { hungryFor += seconds }; swingHold = max(0, swingHold - seconds); shy = max(0, shy - seconds); tapLeft = max(0, tapLeft - seconds); tapGap -= seconds; tempo *= exp(-seconds / 0.6); saidLeft = max(0, saidLeft - seconds); waiting = max(0, waiting - seconds); calling = max(0, calling - seconds); sliding = max(0, sliding - seconds); if mode == .hide { presentLeft -= seconds; settled += seconds }; snore()
    }

    private func mind(_ dt: CGFloat) {
        let base = clamp(breed.energy * (night ? (breed.nightOwl ? 1.7 : 0.42) : 1), 0, 1), idling = mode == .hide || mode == .perch
        energy += (base - energy) * ease(dt, (idling ? 16 : 60) / pace); mood += (breed.mood + (headphones ? 0.25 : 0) - mood) * ease(dt, 26 / pace)
        feeling = Temper.judge(energy: energy, mood: mood, now: feeling)
    }

    private func readPointer(_ dt: CGFloat) {
        let was = hovered; var now: Int?
        if let p = pointer, dock.visible, was != nil || dock.shown > 0.7, !dock.icons.isEmpty, mode != .loose, !wand {   // 住在别处、正拎着、正逗着的时候，程序坞上的事不管
            let n = dock.normal(p), a = dock.along(p), deep = dock.reach(a)
            let petting = mode == .hide && pet > 0.15 && n > dock.edge - 14 && hypot(p.x - head.x, p.y - head.y) < 40 * scale + 10   // 正摸着它，手蹭进来一点不算
            if n >= -2, n <= deep, a >= dock.start - 8, a <= dock.end + 8, !petting {
                let c = clamp(a, dock.start + 1, max(dock.start + 1, dock.end - 1))
                pointerV = lerp(pointerV, was == nil ? 0 : (c - pointerAlong) / dt, ease(dt, 0.04)); pointerAlong = c; now = dock.nearest(c)
            }
        }
        if now == nil { pointerV *= exp(-dt / 0.03) } else if now != was, let id = now.map({ icon($0).id }) { queue.removeAll { $0 == id } }
        hovered = now; if dock.autohide, was != nil, now == nil { sliding = 6 } else if dock.shown == 0 { sliding = min(sliding, 0.4) }   // 你刚离开，程序坞过一会儿就要收了
        if let p = pointer { pointerSpeed = lerp(pointerSpeed, lastPointer.map { hypot(p.x - $0.x, p.y - $0.y) / dt } ?? 0, ease(dt, 0.05)) }
        pointerStill = pointer == lastPointer ? pointerStill + dt : 0; lastPointer = pointer; trackShake()
    }

    /// 短时间内快速掉头太多次就晕
    private func trackShake() {
        guard hovering else { shakeDir = 0; return }
        if shakeDir == 0 { shakeDir = 1; shakeEdge = pointerAlong }
        if (pointerAlong - shakeEdge) * shakeDir > 0 { shakeEdge = pointerAlong }
        else if abs(pointerAlong - shakeEdge) > dock.cell * 1.6 { shakeDir *= -1; shakeEdge = pointerAlong; turns.append(time); turns.removeAll { time - $0 > 1.7 } }
        if turns.count >= 5, ![.dizzy, .hide, .swing, .visit].contains(mode), !dizzySoon { turns = []; dizzySoon = true }
    }
}

// MARK: - 跑和跳
extension Brain {
    func jump(_ T: CGFloat, height: CGFloat = 1, clip: Bool = false, keepAlong: Bool = false, to: @escaping () -> CGPoint, end: @escaping () -> Void) {
        let p = to(), dx = p.x - feet.x, dy = p.y - feet.y, power = bounce * temper.hop * size / 46
        var h = Hop(); h.T = T; h.from = feet; h.tilt = tilt; h.to = to; h.end = end; h.clip = clip; h.keepAlong = keepAlong; h.dy = dy; h.long = hypot(dx, dy) > dock.cell * 1.75
        if side.sideways { h.up = (9 + max(0, -dy) * 0.34) * height * min(power, 1.5); h.out = side.out * (7 + abs(dy) * 0.1) * power; facing = side.sideFace }
        else { h.up = min(13 + abs(dx) * 0.24, 64) * power * height; if abs(dx) > 5 { facing = dx < 0 ? -1 : 1 } }
        if reducedMotion { h.T = 0.1; h.from = p; h.up = 0; h.out = 0; feet = p; fade = 0 }
        hopping = h; setMode(.hop)
    }

    func hop(to j: Int, atLeast: CGFloat = 0, clip: Bool = false) {
        let gap = abs(icon(j).along - along) / dock.cell, v = abs(pointerV) / dock.cell, id = icon(j).id
        let T = clamp(0.25 - v * 0.012, 0.115, 0.25) * (1 + 0.1 * max(0, gap - 1)) * temper.time * (breed.id == "tabby" ? 0.9 : breed.id == "blue" ? 1.14 : 1) * lerp(0.8, 1, lag)
        energy = clamp(energy - 0.006 * drain, 0, 1)
        jump(max(T, atLeast), clip: clip, to: { [unowned self] in perch(index(id) ?? j) }, end: { [unowned self] in
            current = index(id) ?? dock.nearest(along) ?? 0; along = icon(current).along; squashV += (breed.id == "orange" ? 9 : 6.2) * temper.hop; setMode(.perch); wait = 0.5; if pendingPat == currentID { pat() }
        })
        if !clip, !reducedMotion, hopping.T > 0.15 { hopping.flip = random() < (breed.id == "cow" ? 0.3 : temperID == .hyper ? 0.16 : 0) }
    }
    private var drain: CGFloat { pace < 1 ? 0.6 : 1 }

    private func dash(_ target: String?) {
        if mode != .dash { along = dock.along(feet); normal = dock.normal(feet); speed = 0; peak = 0 }
        dashTo = target; setMode(.dash)
    }

    func goHide() {
        ownOn = false; errand = nil; along = clamp(dock.along(feet) + (side.sideways ? -30 * scale : 0), innerStart, innerEnd)
        jump(dock.autohide ? 0.16 : 0.24, height: 0.8, clip: true, keepAlong: true, to: { [unowned self] in hiddenBody(sunk) }, end: { [unowned self] in peek = sunk; setMode(.hide); quiet = 0; nodLeft = 20 })
    }

    /// 躲着的时候程序坞变短了、变小了：挪回它后面，别露在外面
    private func stayBehind(_ dt: CGFloat) { let safe = clamp(along, innerStart, innerEnd); guard along != safe else { return }; along += (safe - along) * ease(dt, 0.09); if abs(safe - along) < 0.4 { along = safe } }
    /// 从程序坞后面钻出来，朝 `target` 跑
    func comeOut(toward target: String) {
        let a = index(target).map { icon($0).along } ?? along, next = along + (a < along ? -1 : 1) * dock.cell * 0.7
        feet = hiddenBody(peek); tilt = 0; peek = 1; quiet = 0
        jump(0.17, clip: true, to: { [unowned self] in dock.point(next, dock.contour(next)) }, end: { [unowned self] in dash(target) })
    }

    /// 到了要报信的图标旁边，跳上自己的气泡
    private func arrive(_ id: String) {
        if let e = errand { errand = nil; return settle(e.act, asked: e.asked) }
        guard let j = index(id) else { queue.removeAll { $0 == id }; return goHide() }
        ownText = reportText(j); own(j); current = j
        jump(0.22, to: { [unowned self] in perch(current) }, end: { [unowned self] in setMode(.report); squashV += 6; cue(.hi, false) })
    }
    private func own(_ j: Int) { ownIndex = j; ownID = icon(j).id; ownOn = true }
    /// 站到某个图标旁边，脚下的气泡写着它的名字
    func label(_ j: Int) { ownText = icon(j).name; own(j); current = j }
    func dropBubble() { ownOn = false }

    private func goDizzy() {
        dizzySoon = false; ownText = "晕…"; current = hovered ?? dock.nearest(along) ?? 0; own(current)
        jump(0.2, to: { [unowned self] in perch(current) }, end: { [unowned self] in setMode(.dizzy); squashV += 8 }); feel(-0.3, -0.06)
    }

    /// 鼠标下的图标换了，决定跳过去还是冲过去
    private func chase(_ dt: CGFloat) {
        guard let j = hovered else { return }
        if dizzySoon { return goDizzy() }
        wait += dt; if wait < 0.045 * lag * temper.react { return }
        let gap = abs(icon(j).along - along) / dock.cell, v = abs(pointerV) / dock.cell
        if !reducedMotion, gap > 4.4 || (v > 9 && gap > 1.4) { dash(nil) } else { hop(to: j) }
    }

    var wantSwing: Bool {
        guard swingsOn, swingPivot != nil, wanted == nil, !wand, !menuOpen, !hovering, !holdOn, queue.isEmpty else { return false }
        return swingHold > 0 || (headphones || paused) && (swingLeft > 0 || pointerOnMusic)
    }
    /// 鼠标离躲着的小猫够不够近，近了它会抬头看你
    var near: Bool { guard let p = pointer else { return false }; if mode == .loose { return hypot(p.x - head.x, p.y - head.y) < 170 }; let n = dock.normal(p); return n > 0 && n < dock.edge + 150 && abs(dock.along(p) - along) < 260 }

    // MARK: 每种状态下做什么。先后顺序：你在用程序坞 > 报信 > 听歌 > 歇着
    private func think(_ dt: CGFloat) {
        let c = dock.cell, tm = temper; t += dt; if wand, feather != nil, !playing, !holdOn, mode != .loose { return startPlay() }
        switch mode {
        case .hide:
            if let j = hovered {   // 藏在后面时可以悄悄挪窝：从你鼠标进来的地方钻出来
                if abs(pointerAlong - along) > c * 1.3 { peek -= dt / 0.06; if peek > 0 { return }; peek = 0; along = clamp(pointerAlong, innerStart, innerEnd) }
                else if t < 0.03 + 0.03 * tm.react * lag { return }
                feet = hiddenBody(peek); tilt = 0; peek = 1; quiet = 0; return hop(to: j, atLeast: 0.2, clip: true)
            }
            if let w = wanted { wanted = nil; return begin(w, asked: true) }   // 你点名要看的
            if tuckLeft > 0, quiet > 1.5, shy <= 0, present == nil, !hungry, !holdOn, queue.isEmpty { return begin(.blanket, asked: true) }
            if let old = leaving { if dock.handy, !holdOn { return meet(old) }; leaving = nil }
            if !holdOn, let id = queue.first { if index(id) == nil { queue.removeFirst() } else if reducedMotion { arrive(id) } else { ownOn = false; comeOut(toward: id) }; return }
            if wantSwing { peek = max(0, peek - dt / 0.12); if peek == 0 { setMode(.swing); swingOut = 0; swingSize = 0 }; return }
            if mayRoam, let a = urge { return begin(a) }   // 没人的时候才办的事
            if wantTrip { return sneakOut(dt) }
            stayBehind(dt); trip = nil; if shy > 0 { shy -= dt; peek = max(0, peek - dt / 0.1); return }   // 刚躲回来，先别急着探头
            if homing(dt) { return }
            if present != nil { presentLeft -= dt; if presentLeft <= 0 { put(opened: false) } }
            if purring { bliss += dt; if bliss > 2.6, !hungry { return begin(.roll, asked: true) } }   // 摸舒服了
            quiet = near || headphones || happy > 0 || hungry || present != nil || tapLeft > 0 ? 0 : quiet + dt * (temperID == .lazy ? 2.2 : temperID == .cling ? 0.5 : 1)
            let h = head, close = pointer.map { hypot($0.x - h.x, $0.y - h.y) < 62 } ?? false   // 凑近想摸它时，多探出来一点
            peekWant = wish(hungry || present != nil ? 1.5 : close ? 1.42 : near || temperID == .cling ? 1.1 : temperID == .sulk ? 0.85 : 1)
            peek += (peekWant - peek) * ease(dt, dock.autohide ? 0.05 : 0.12); if abs(peekWant - peek) < 0.004 { peek = peekWant }
            act += dt; snore()

        case .roam: roam(dt)
        case .life: live(dt)
        case .loose: loosen(dt)
        case .meet: meeting(dt)
        case .visit: visiting(dt)

        case .hop:
            if trip?.onDock == true || life?.asked == false || errand?.asked == false, !mayRoam, !hopping.keepAlong { return bolt() }
            hopping.t += dt; let u = clamp(hopping.t / hopping.T, 0, 1), p = hopping.to(), arc = 4 * u * (1 - u)
            let q = CGPoint(x: lerp(hopping.from.x, p.x, u) + hopping.out * arc, y: lerp(hopping.from.y, p.y, u) - hopping.up * arc), v = CGVector(dx: (q.x - feet.x) / dt, dy: (q.y - feet.y) / dt)
            feet = q; tilt = hopping.tilt * max(0, 1 - u * 3); spin = hopping.flip ? -tau * u * u * (3 - 2 * u) : 0
            pitch += ((hopping.clip ? 0 : clamp(atan2(v.dy, max(abs(v.dx), 170)) * (hopping.long ? 0.8 : 0.42), -0.95, 0.75)) - pitch) * ease(dt, 0.03)
            if !hopping.keepAlong { along = dock.along(q) }
            if reducedMotion { fade = u }
            if u >= 1 { pitch *= 0.3; spin = 0; fade = 1; hopping.end() }

        case .perch:
            feet = perch(current); along = icon(current).along
            guard hovering else { left += dt; if left > 0.07 { goHide() }; return }
            if dizzySoon { return goDizzy() }
            if hovered != current { return chase(dt) }
            wait = 0
            if launching.contains(currentID) { act += dt; if act > 0.3 { jump(0.3, height: 1.5, to: { [unowned self] in perch(current) }, end: { [unowned self] in setMode(.perch); squashV += 4 }) } }

        case .dash:
            if errand?.asked == false, !mayRoam { return bolt() }
            let follow = dashTo == nil, goal = dashTo.flatMap { index($0) }
            if !follow, goal == nil { queue.removeAll { $0 == dashTo }; return goHide() }
            let target = follow ? clamp(pointerAlong, icon(0).along, icon(dock.icons.count - 1).along) : icon(goal!).along
            let top: CGFloat = follow ? 2500 * (breed.id == "tabby" ? 1.2 : 1) * lerp(1.15, 1, lag) : 640, A = 15000 * tm.accel / lag, way: CGFloat = speed < 0 ? -1 : 1
            var want = clamp((target - along) * 9 / sqrt(lag) + (follow ? pointerV * 0.8 : 0), -top, top)
            peak = max(peak, abs(speed)); let fast = follow && peak > 20 * c
            if fast, (target - along) * way > 0, abs(want) < peak * 0.78 { want = way * peak * 0.78 }   // 冲起来就收不住，到跟前才刹
            speed += clamp(want - speed, -A * dt, A * dt); run(dt)
            facing = (side == .right ? -1 : 1) * ((abs(speed) > 30 ? speed : target - along) < 0 ? -1 : 1)
            gait += dt * clamp(abs(speed) / (size * 1.7), 2.4, 10.5); energy = clamp(energy - dt * 0.09 * drain, 0, 1)
            if abs(speed) > 700, random() < dt * 40 { dust() }
            let gap = abs(target - along) / c, v = abs(pointerV) / c, mine = abs(speed) / c
            if !follow { if hovering { dashTo = nil; errand = nil } else if gap < 0.55 { arrive(dashTo!) }; return }
            if dizzySoon { goDizzy() }
            else if !hovering { if mine < 9 || gap < 0.5 { goHide() } }
            else if fast, v < 5, mine > 11, (target - along) * way < c * 0.8 {
                let over = 1.2 * c * tm.slide * (breed.id == "tabby" ? 0.25 : 1); brake = speed * speed / (2 * clamp(speed * speed / 14000, c * 0.3, max(0, (target - along) * way) + over)); setMode(.skid); for _ in 0..<6 { dust() }
            } else if gap < 0.9, v < 8, mine < 16, t > 0.05, let j = hovered { hop(to: j) }

        case .skid:
            if speed != 0 { let s: CGFloat = speed < 0 ? -1 : 1; speed -= s * brake * dt; if speed * s < 20 { speed = 0; act = 0 } else if random() < dt * 60 { dust(); dust() } } else { act += dt }
            run(dt); if dizzySoon { return goDizzy() }
            if speed == 0, act > 0.13 * tm.time { if let j = hovered { if abs(icon(j).along - along) > c * 4 { dash(nil) } else { hop(to: j) } } else { goHide() } }

        case .pat:
            feet = perch(current)
            if act == 0, t > 0.1 { act = 1; squashV += 3; let i = icon(current); effects.append(.pawPrint(dock.point(i.along, max(i.outer - i.size * 0.45, i.size * 0.4)), size: i.size * 0.3, angle: random(-0.4, 0.4))) }
            if t > 0.34 { setMode(.perch); if !launching.contains(currentID) { happy = 1 }; feel(0.05) }

        case .report:
            feet = perch(current); let taps = breed.id == "siamese" ? 5 : 3; ownText = reportText(current)
            if Int(act) < taps, t > 0.35 + act * 0.36 { act += 1; squashV += 2; if act == 1 { let h = head; effects.append(.alert(CGPoint(x: h.x + (side == .right ? -1 : 1) * 36 * scale, y: h.y - 34 * scale))) } }
            guard hovering || t > 6.5 || known?[currentID] == nil else { return }
            told.insert(currentID); if away, known?[currentID] != nil { missed.insert(currentID) }; queue.removeAll { $0 == currentID }; ownOn = false
            if hovered == current { setMode(.perch) } else if hovering { chase(1) } else { goHide() }

        case .dizzy:
            feet = perch(current); guard t > 1.75 else { return }
            ownOn = false; turns = []; if hovered == current { setMode(.perch) } else if hovering { chase(1) } else { goHide() }

        case .swing:
            swingLeft -= dt
            if wantSwing { swingOut = min(1, swingOut + dt / 0.34) } else { swingOut -= dt / 0.16; if swingOut <= 0 { swingOut = 0; setMode(.hide); peek = 0; quiet = 0; nodLeft = 20; if hovering { along = clamp(pointerAlong, innerStart, innerEnd) }; return } }
            swingSize += ((headphones && !reducedMotion ? 0.28 : 0) - swingSize) * ease(dt, 0.5); swingKick *= exp(-dt / 0.4); swingAngle = sin(beat * .pi) * (swingSize + swingKick * 0.4)
            feet = swingSeat; tilt = -swingAngle; pitch = 0; facing = side == .right ? 1 : -1
            let b = Int(beat); if b != lastBeat { lastBeat = b; let s: CGFloat = b % 2 == 0 ? -1 : 1; if swingOut > 0.9 { effects.append(.note(CGPoint(x: feet.x + s * random(62, 74) * scale, y: feet.y - random(50, 100) * scale), CGVector(dx: s * random(6, 18), dy: random(2, 14)))) } }
        }
    }
    private var beat: CGFloat { (time - beatFrom) * 96 / 60 }

    private func run(_ dt: CGFloat) {
        along = clamp(along + speed * dt, dock.start + 4, max(dock.start + 4, dock.end - 4)); normal += (dock.contour(along) - normal) * ease(dt, 0.03)
        feet = dock.point(along, normal); tilt += (side.wallAngle - tilt) * ease(dt, 0.035); pitch *= exp(-dt / 0.04)
    }
    private func dust() {
        let s: CGFloat = speed < 0 ? -1 : 1, d = side.sideways ? CGVector(dx: 0, dy: s) : CGVector(dx: s, dy: 0), k = random(30, 110)
        effects.append(.dust(CGPoint(x: feet.x + random(-4, 4), y: feet.y + random(-3, 3)), CGVector(dx: d.dx * k + random(-20, 20), dy: d.dy * k + random(-30, 8))))
    }
    func snore() {
        guard snoring, act > 6.5 else { return }
        act = 0; let p = head, s: CGFloat = mode == .hide && side == .right ? -1 : 1; effects.append(.snore(CGPoint(x: p.x + s * 28 * scale, y: p.y - 20 * scale), s))
    }

    // MARK: 姿势、眼神、尾巴
    private func animate(_ dt: CGFloat) {
        var to = Pose.sit, slow: CGFloat = 0.07, look = Eyes.normal, lx: CGFloat?, ly: CGFloat?, arm = false
        let id = temperID, tm = temper, home = mode == .hide || walled || peeping, still = home || parked && quiet > 7 || mode == .visit && quiet > 2.5 || tucked
        blink = asleep ? 3 : blink - dt; if blink < -0.11 { blink = still && !near ? random(5, 9) : random(1.8, 4.6) }
        happy = max(0, happy - dt)
        switch mode {
        case .hop:
            let u = hopping.t / hopping.T; slow = 0.02
            to = hopping.clip && u < 0.5 && hopping.dy < 0 ? .tuck : u < 0.1 ? .crouch : hopping.long ? (u < 0.52 ? .air : u < 0.74 ? .tuck : .reach) : (u < 0.64 ? .tuck : .reach)
        case .dash: to = .run(gait, clamp(abs(speed) / 1500, 0.1, 1)); slow = 0.014
        case .skid: to = .skid; slow = 0.03; look = .wide
        case .dizzy: look = .dizzy
        case .pat: to = t < 0.09 ? .swatUp : .swatDown; slow = 0.022
        case .report:
            let taps: CGFloat = breed.id == "siamese" ? 5 : 3, q = (t - 0.35) / 0.36, u = q - floor(q)
            if t > 0.12, q < taps { to = u > 0.5 || q < 0 ? .swatUp : .swatDown; slow = 0.03 } else if lowRoof { to = .loaf }
            if breed.id == "siamese", q < taps + 2 { to[.mouth] = u < 0.5 ? 0.9 : 0 }
        case .perch:
            idle += dt
            if idle > 2.2, idle < 5 { to = .groom; arm = true; look = .closed; slow = 0.09 } else if idle > 8.5 { to = .loaf; look = .closed; slow = 0.16 } else if idle > 7.4 { to = Pose.sit.with([.mouth: 1, .hdr: -0.12]); look = .closed }
            if lowRoof { to = .loaf; arm = false; if idle < 8.5 { look = .normal } }
            if hovering, hovered != current { to = .crouch; slow = 0.03; arm = false; look = .normal }
        case .roam: roamPose(&to, &look, &slow, &lx, &ly, &arm)
        case .life: lifePose(&to, &look, &slow, &lx, &ly, &arm)
        case .loose: loosePose(&to, &look, &slow, &lx, &ly, &arm)
        case .meet: meetPose(&to, &look, &slow, &lx, &ly)
        case .visit: visitPose(&to, &look, &slow, &lx, &ly)
        case .hide, .swing: break
        }
        if dizzySoon { look = .dizzy }
        let settled = [.perch, .hide, .swing].contains(mode) || walled || parked
        if look == .normal { if happy > 0 { look = .happy } else if id == .sulk, mode != .report { look = .angry } }
        if asleep { look = .closed } else if mode == .swing, Int(beat / 4) % 2 == 1 { look = .happy }
        turnedAway = sulkingAtSiri || id == .sulk && settled && mode != .swing && look != .happy && pet < 0.1

        /* 看向鼠标。躲着的时候只有鼠标靠近才看，免得你在别处动鼠标它也一直刷新 */
        let h = head, d = pointer.map { hypot($0.x - h.x, $0.y - h.y) } ?? 9999, sees = d < 700 && (still || parked ? near : ![.roam, .life, .loose, .meet, .visit].contains(mode)), f = home ? peekTurn : facing
        let gx = sees ? clamp((pointer!.x - h.x) / 130, -1, 1) * f : 0, gy = sees ? clamp((pointer!.y - h.y) / 130, -1, 1) : 0, e = ease(dt, 0.09)
        gaze.x += (gx - gaze.x) * e; gaze.y += (gy - gaze.y) * e
        if settled, !arm, hovered == current || mode != .perch { lx = 0.12 + gaze.x * 0.55; ly = gaze.y * 0.7 }
        if desk > 0, mode == .hide || parked { lx = 0; ly = 0.75; if tempo > 7, look != .dizzy { look = .wide } }   // 盯着自己的爪子，敲得飞快时瞪大眼
        if mode == .hide, trip != nil { lx = sin(trip!.t * 5) * 0.8; ly = 0 }   // 溜出来之前左右看看
        if mode == .report { lx = -0.15; ly = 0 }
        var moving: CGFloat = 0
        for k in Pose.Key.allCases {
            var v = to[k], s = slow
            if k == .lookX, let lx { v = lx } else if k == .lookY, let ly { v = ly }
            if let i = k.tailIndex { if !still, !napping { v += sin(time * tm.wagSpeed - CGFloat(i) * 0.75) * tm.wagSize * CGFloat(i + 1) / 3 }; s *= 1 + 0.5 * CGFloat(i) }
            if k == .ear, id == .sulk || id == .lazy { v = max(v, id == .sulk ? 0.85 : 0.35) }
            if k == .eyeOpen { v = blink < 0 ? 0.05 : id == .lazy ? 0.5 : v; s = 0.025 }
            let gap = v - pose[k]; moving = max(moving, abs(gap) * (k.rawValue < Pose.Key.t0.rawValue ? 0.05 : 1)); pose[k] += gap * ease(dt, s)
        }
        if mode == .dizzy { pose[.hdx] = to[.hdx] + cos(time * 7) * 3.2; pose[.hdy] = to[.hdy] + sin(time * 7) * 2 }

        nodLeft -= dt; if nodLeft < -40 { nodLeft = 5 }   // 躲着听歌时，点一阵头歇一阵
        let nodding = headphones && !reducedMotion && (mode == .perch || ((home || parked) && nodLeft > 0)); nod = nodding ? abs(sin(beat * .pi)) * 3 : agreeing ? abs(sin(visit!.age * 4)) * 3.4 : 0
        eyes = look; armInFront = arm; turn += (facing - turn) * ease(dt, mode == .dash ? 0.02 : 0.035)
        var left = dt; while left > 0 { let q = min(1.0 / 240, left); squashV += (-760 * squash - 30 * squashV) * q; squash += squashV * q; left -= q }; squash = clamp(squash, -0.22, 0.3)
        petting(dt, h, d)
        let calm = (queue.isEmpty || holdOn) && wanted == nil && (mat == nil || tucked && mat!.shown == 1) && leaving == nil && !wand && saidLeft == 0 && deskStill && !(mode == .hide && homeward), awake = trip == nil && !wantTrip && dockStill && shy <= 0 && tuckLeft == 0 && along == clamp(along, innerStart, innerEnd) && peek == peekWant && (!near || pointerStill > 1.2)
        let staying = (parked && loose!.t > 0.8 || walled && abs(peek - (near ? 1.15 : 0.95)) < 0.01) && (!near || pointerStill > 1.2)
        let unseen = dock.autohide && mode == .hide && peek == 0 && peekWant == 0 && desk == 0 && trip == nil && !wantTrip && shy <= 0 && tuckLeft == 0 && dockStill   // 跟程序坞一起藏好了：眨不眨眼都看不见
        canRest = unseen && !hovering && calm && !wantSwing || (napping && free || mode == .hide && awake || staying || visitStill || tucked && life!.t > 3) && !hovering && calm && !wantSwing && !nodding && !agreeing && moving < 0.004 && blink > 0 && happy == 0 && pet == 0 && ownShown == 0
    }

    private func petting(_ dt: CGFloat, _ h: CGPoint, _ d: CGFloat) {
        pet = max(0, pet - dt * 0.55)
        let rolling = mode == .life && life?.act == .roll, c = rolling ? petSpot : h, far = rolling ? pointer.map { hypot($0.x - c.x, $0.y - c.y) } ?? 9999 : d
        guard far < (rolling ? 48 : 34) * scale + 4, 14...900 ~= pointerSpeed, rolling || parked || walled || atSiri || [.hide, .perch, .report].contains(mode), shy <= 0 else { return }
        pet = min(1, pet + dt * 1.7); stroke += pointerSpeed * dt; guard pet > 0.22 else { return }
        happy = 0.7; quiet = 0
        if stroke > 55 { stroke = 0; feel(0.085); effects.append(.heart(CGPoint(x: c.x + random(-12, 12), y: c.y - 22 * scale))) }
    }
}
