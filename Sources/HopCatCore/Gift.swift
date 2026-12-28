import Foundation

/// 它趁你不在，从逛过的软件那儿叼回来的小东西
public enum Gift: String, CaseIterable, Codable, Sendable {
    case letter, note, bug, pencil, globe, photo, popcorn, paper, key, gear, box, bulb, dice, coin, book
    case yarn, fish, feather, button, clover, shell
    case firework, envelope, mooncake, candy, sock
    /// 认不出是什么软件时，从这几样里固定给一样
    static let trinkets: [Gift] = [.yarn, .fish, .feather, .button, .clover, .shell]

    public var name: String {
        switch self {
        case .letter: "小信封"; case .note: "音符"; case .bug: "小虫子"; case .pencil: "铅笔头"; case .globe: "小地球"; case .photo: "小相片"; case .popcorn: "爆米花"; case .paper: "纸团"; case .key: "小钥匙"; case .gear: "小齿轮"; case .box: "小礼盒"; case .bulb: "小灯泡"; case .dice: "骰子"; case .coin: "硬币"; case .book: "小书"
        case .yarn: "毛线球"; case .fish: "小鱼干"; case .feather: "羽毛"; case .button: "纽扣"; case .clover: "四叶草"; case .shell: "贝壳"
        case .firework: "彩炮"; case .envelope: "红包"; case .mooncake: "月饼"; case .candy: "糖果"; case .sock: "圣诞袜"
        }
    }

    /// 前面带等号的要整个词都对上，免得短名字撞到别的软件
    private static let names: [(Gift, [String])] = [
        (.paper, ["废纸篓", "=trash"]), (.key, ["访达", "=finder"]), (.box, ["app store"]), (.gear, ["系统设置", "system settings", "活动监视器", "activity monitor"]),
        (.note, ["音乐", "music", "spotify"]),
        (.letter, ["微信", "wechat", "=qq", "钉钉", "dingtalk", "飞书", "=lark", "slack", "telegram", "discord", "whatsapp", "=信息", "messages", "teams", "邮件", "=mail", "outlook", "foxmail"]),
        (.globe, ["chrome", "safari", "=edge", "firefox", "浏览器", "browser", "=comet", "=arc"]),
        (.bulb, ["豆包", "chatgpt", "claude", "gemini", "kimi", "deepseek", "元宝", "copilot"]),
        (.bug, ["终端", "terminal", "iterm", "apexterm", "=code", "xcode", "antigravity", "windsurf", "cursor", "dbeaver", "docker", "=devin", "magpie", "=idea", "pycharm", "webstorm"]),
        (.pencil, ["wps", "=word", "excel", "powerpoint", "pages", "numbers", "keynote", "备忘录", "=notes", "笔记", "notion", "文本编辑", "textedit", "obsidian", "typora"]),
        (.photo, ["照片", "photos", "=预览", "=preview", "figma", "sketch", "photoshop"]), (.popcorn, ["视频", "iina", "=vlc", "quicktime", "哔哩", "bilibili", "爱奇艺", "优酷", "=tv"]),
    ]
    private static let kinds: [String: Gift] = ["music": .note, "social-networking": .letter, "developer-tools": .bug, "productivity": .pencil, "business": .pencil, "education": .book, "reference": .book, "books": .book, "news": .book, "finance": .coin, "photography": .photo, "graphics-design": .photo, "video": .popcorn, "entertainment": .popcorn, "utilities": .gear, "games": .dice]

    /// `kind` 是软件自己在安装包里写的类别，比如 public.app-category.music
    public static func of(_ app: String, kind: String?) -> Gift {
        let low = app.lowercased(), words = low.split(separator: " ").map(String.init)
        for (g, list) in names where list.contains(where: { $0.hasPrefix("=") ? words.contains(String($0.dropFirst())) : low.contains($0) }) { return g }
        if let k = kind?.split(separator: ".").last.map(String.init) { if let g = kinds[k] { return g }; if k.hasSuffix("-games") { return .dice } }
        let h = low.utf8.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }; return trinkets[Int(h % UInt64(trinkets.count))]
    }
}

/// 收到了一件：哪来的，是你点了收下的，还是它自己放进柜子的
public struct Find: Equatable, Sendable { public let gift: Gift, app: String, opened: Bool }

/// 收藏柜。没有任务也没有期限，不看也不会少
public struct Shelf {
    public struct Item: Codable, Identifiable {
        public let gift: Gift
        public var count = 0, apps: [String] = [], first: Date, last: Date
        public var id: String { gift.rawValue }
    }
    private struct State: Codable { var items: [Item] = [], last: Date?, fresh = 0 }
    private var state = State()
    private let calendar: Calendar

    public init(calendar: Calendar = .current) { self.calendar = calendar }
    public init(saved: Data?, calendar: Calendar = .current) { self.init(calendar: calendar); if let saved, let s = try? JSONDecoder().decode(State.self, from: saved) { state = s } }
    public var saved: Data { (try? JSONEncoder().encode(state)) ?? Data() }

    public var items: [Item] { state.items }
    public var total: Int { state.items.reduce(0) { $0 + $1.count } }
    /// 它自己放进来、你还没看过的
    public var fresh: Int { state.fresh }
    public mutating func seen() { state.fresh = 0 }

    /// 一小时最多带一件，多了就不稀罕了
    public func ready(_ now: Date) -> Bool { state.last.map { now < $0 || now.timeIntervalSince($0) >= 3600 } ?? true }
    public mutating func add(_ g: Gift, from app: String, _ now: Date, opened: Bool) {
        let i = state.items.firstIndex { $0.gift == g } ?? { state.items.append(Item(gift: g, first: now, last: now)); return state.items.count - 1 }()
        state.items[i].count += 1; state.items[i].last = now; if !state.items[i].apps.contains(app) { state.items[i].apps.append(app) }
        state.last = now; if !opened { state.fresh += 1 }
    }
    /// 从这趟逛过的软件里挑一件：过节当天先送应景的，其次是柜子里还没有的
    public func pick(_ apps: [(name: String, kind: String?)], _ now: Date, seed: UInt64, outfit: Outfit?) -> (gift: Gift, app: String)? {
        guard !apps.isEmpty else { return nil }; let any = Int(seed % UInt64(apps.count))
        if let g = outfit?.gift, !state.items.contains(where: { $0.gift == g && calendar.isDate($0.last, inSameDayAs: now) }) { return (g, apps[any].name) }
        let all = apps.map { (gift: Gift.of($0.name, kind: $0.kind), app: $0.name) }, new = all.filter { a in !state.items.contains { $0.gift == a.gift } }, from = new.isEmpty ? all : new
        return from[Int(seed % UInt64(from.count))]
    }
}
