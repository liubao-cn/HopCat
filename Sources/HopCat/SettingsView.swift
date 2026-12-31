import HopCatCore
import SwiftUI

/// 设置窗口上显示的、会自己变的东西
private final class Live: ObservableObject {
    @Published var temper = TemperID.calm
    @Published var energy = 0.5
    @Published var mood = 0.5
    @Published var allowed = Permission.ok
    @Published var login = LoginItem.on
    @Published var music = false
    @Published var diary = Diary.line
    func pull(_ d: Director) {
        let b = d.brain; if temper != b.temperID { temper = b.temperID }; let e = Double(b.energy), m = Double(b.mood + 1) / 2; if abs(e - energy) > 0.005 { energy = e }; if abs(m - mood) > 0.005 { mood = m }
        if allowed != Permission.ok { allowed = Permission.ok }; if login != LoginItem.on { login = LoginItem.on }; if music != b.headphones { music = b.headphones }; if diary != Diary.line { diary = Diary.line }
    }
}

struct SettingsView: View {
    let director: Director
    var upgradedFrom: String?
    @ObservedObject private var prefs = Prefs.shared
    @StateObject private var live = Live()
    @State private var problem = ""
    @State private var credits = false
    private let voice = Voice()
    private let tick = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Head(breed: .named(prefs.breed), temper: live.temper, phones: live.music).frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text(Breed.named(prefs.breed).name).font(.title3.bold()); Text(Temper.of(live.temper).name).font(.callout.weight(.semibold)).padding(.horizontal, 9).padding(.vertical, 1).background(Color.accentColor.opacity(0.16), in: Capsule()) }
                    Text(Temper.of(live.temper).why).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            UpdateCard(upgradedFrom: upgradedFrom)
            if !live.allowed {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) { Text("还差一个权限").font(.headline); Text("现在它能跟着鼠标跳，但看不清图标在哪，也看不到红点。在「辅助功能」里打开跳坞猫，它就能准确落在图标上，还能报信。只看图标的位置、名字和红点，什么都不上传。").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                    Spacer(); Button("去开启") { Permission.ask() }.keyboardShortcut(.defaultAction)
                }.padding(12).background(Color.orange.opacity(0.13), in: RoundedRectangle(cornerRadius: 10))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(Breed.all) { b in
                    Button { prefs.breed = b.id } label: {
                        VStack(spacing: 2) { Head(breed: b, temper: .calm, phones: false).frame(width: 48, height: 48); Text(b.name).font(.callout.weight(.medium)); Text(b.trait).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true) }
                            .frame(maxWidth: .infinity).padding(8).background(prefs.breed == b.id ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).stroke(prefs.breed == b.id ? Color.accentColor : .clear, lineWidth: 1.5)).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(prefs.breed == b.id ? .isSelected : [])
                }
            }
            Picker("脾气", selection: $prefs.temper) { Text("自动变化").tag(""); ForEach(TemperID.allCases, id: \.rawValue) { Text(Temper.of($0).name).tag($0.rawValue) } }.pickerStyle(.segmented)
            HStack(spacing: 18) { Gauge("精力", live.energy, .orange); Gauge("心情", live.mood, .pink) }
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) { Row("个头", $prefs.size, 34...76); Row("慢半拍", $prefs.lag, 0.3...2.5); Row("跳多高", $prefs.bounce, 0.4...2) }
            HStack { Spacer(); Button("还原手感") { prefs.size = 46; prefs.lag = 1; prefs.bounce = 1 }.controlSize(.small) }.padding(.top, -8)
            HStack { Picker("没人时溜出来逛逛", selection: $prefs.roamAfter) { Text("不出来").tag(0.0); ForEach([1.0, 2, 5, 10], id: \.self) { Text("停手 \(Int($0)) 分钟后").tag($0) } }.fixedSize(); Text(live.diary).font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.tail) }
            HStack { Picker("声音", selection: $prefs.voice) { ForEach(Voice.When.allCases, id: \.rawValue) { Text($0.name).tag($0.rawValue) } }.fixedSize(); Slider(value: $prefs.volume, in: 0.1...1).frame(width: 130).accessibilityLabel("音量").disabled(prefs.voice == "never"); Button("听一声") { voice.play(Sound(cue: .hi, touched: true), breed: prefs.breed) }.disabled(prefs.voice == "never"); Spacer(); Button("声音来自") { credits = true }.popover(isPresented: $credits) { ScrollView { Text(Voice.credits).font(.caption).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding() }.frame(width: 520, height: 340) } }
            HStack { Picker("换装", selection: $prefs.outfit) { Text("过节才穿").tag("auto"); Text("不穿").tag("none"); Divider(); ForEach(Outfit.allCases, id: \.rawValue) { Text("\($0.name)（\($0.festival)）").tag($0.rawValue) } }.fixedSize(); Spacer(); Button("收藏柜") { (NSApp.delegate as? AppDelegate)?.openCabinet() } }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .leading), count: 3), alignment: .leading, spacing: 8) {
                Toggle("来消息时报信", isOn: $prefs.reports); Toggle("放歌时荡秋千", isOn: $prefs.swings); Toggle("按点吃饭、上厕所", isOn: $prefs.daily)
                Toggle("带小东西回来", isOn: $prefs.gifts); Toggle("陪我打字", isOn: $prefs.typing).help("你敲键盘，它架起小键盘跟着敲。它只要知道你敲了一下，不看是哪个键，也不记")
                Toggle("切软件时来陪我", isOn: $prefs.visits).help("按 ⌘Tab 切换软件、打开聚焦搜索、叫 Siri 时，它会过来。只看这些面板在哪，不看你搜了什么，也不听你说了什么"); Toggle("迎接我、陪我熬夜", isOn: $prefs.company).help("每天第一次见到你、你走开很久再回来时打个招呼；忙到很晚时盖着毯子陪一会儿，一晚一次")
                Toggle("开机自动启动", isOn: Binding(get: { live.login }, set: { on in problem = LoginItem.set(on).map { LoginItem.placed ? $0 : "请先把跳坞猫拖到「应用程序」文件夹，再打开这一项。" } ?? (LoginItem.needsApproval ? "还要在「系统设置 → 通用 → 登录项」里允许一下。" : ""); live.login = LoginItem.on }))
            }.toggleStyle(.checkbox)
            if !problem.isEmpty { Text(problem).font(.callout).foregroundStyle(.orange) }
            Divider(); VersionRow()
        }
        .padding(20).frame(width: 600).onAppear { live.pull(director) }.onReceive(tick) { _ in live.pull(director) }
    }

    private struct Gauge: View {
        let name: String, value: Double, color: Color; init(_ n: String, _ v: Double, _ c: Color) { name = n; value = v; color = c }
        var body: some View { HStack { Text(name).foregroundStyle(.secondary); ProgressView(value: min(max(value, 0), 1)).tint(color).accessibilityLabel(name) } }
    }
    private struct Row: View {
        let name: String, value: Binding<Double>, range: ClosedRange<Double>; init(_ n: String, _ v: Binding<Double>, _ r: ClosedRange<Double>) { name = n; value = v; range = r }
        var body: some View { GridRow { Text(name); Slider(value: value, in: range).accessibilityLabel(name); Text(range.upperBound > 10 ? "\(Int(value.wrappedValue))" : String(format: "%.2f", value.wrappedValue)).monospacedDigit().foregroundStyle(.secondary).frame(width: 40, alignment: .trailing) } }
    }
}

/// 小猫的头像
private struct Head: View {
    let breed: Breed, temper: TemperID, phones: Bool
    var body: some View {
        Canvas { c, s in
            c.withCGContext { g in
                var l = Look(); l.headphones = phones; l.eyes = temper == .sulk ? .angry : temper == .cling ? .happy : .normal
                g.translateBy(x: s.width / 2, y: s.height * 0.58); g.scaleBy(x: s.width / 80, y: s.width / 80); CatArt.portrait(g, breed, l, drowsy: temper == .lazy, flatEars: temper == .sulk)
            }
        }.accessibilityHidden(true)
    }
}
