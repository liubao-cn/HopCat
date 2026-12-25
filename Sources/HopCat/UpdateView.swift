import SwiftUI

/// 设置窗口顶上的升级提示：有新版、正在下载、装好了、出了问题
struct UpdateCard: View {
    @ObservedObject private var up = Updater.shared
    let upgradedFrom: String?

    var body: some View {
        switch up.state {
        case .found, .loading, .installing: card(.accentColor) { news }
        case .failed(let why): card(.orange) { HStack { Text(why).fixedSize(horizontal: false, vertical: true); Spacer(); Button("再试一次") { up.note == nil ? up.check() : up.install() }; Button("去下载页") { NSWorkspace.shared.open(Updater.page) } } }
        default: if let from = upgradedFrom { card(.green) { HStack { Text("升级好了：\(from) → \(Updater.current)"); Spacer(); Button("看看改了什么") { NSWorkspace.shared.open(Updater.page) } } } }
        }
    }
    @ViewBuilder private var news: some View {
        if let n = up.note {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) { Text("有新版本 \(n.version)").font(.headline); Text(n.notes.replacingOccurrences(of: "- ", with: "· ")).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                Spacer()
                switch up.state {
                case .loading(let p): VStack(alignment: .trailing) { ProgressView(value: min(p, 1)).frame(width: 130); Text("正在下载 \(Int(min(p, 1) * 100))%").font(.callout).monospacedDigit().foregroundStyle(.secondary) }
                case .installing: VStack(alignment: .trailing) { ProgressView().controlSize(.small); Text("正在安装，马上重新打开").font(.callout).foregroundStyle(.secondary) }
                default: Button("升级") { up.install() }.keyboardShortcut(.defaultAction)
                }
            }
        }
    }
    private func card(_ c: Color, @ViewBuilder _ inside: () -> some View) -> some View { inside().padding(12).background(c.opacity(0.12), in: RoundedRectangle(cornerRadius: 10)) }
}

/// 设置窗口底下的一行：现在是哪个版本，手动查一次，要不要每天自己查
struct VersionRow: View {
    @ObservedObject private var up = Updater.shared
    @ObservedObject private var prefs = Prefs.shared

    var body: some View {
        HStack {
            Text("版本 \(Updater.current)").foregroundStyle(.secondary)
            switch up.state {
            case .checking: ProgressView().controlSize(.small); Text("正在看有没有新版").foregroundStyle(.secondary)
            case .latest: Text("已经是最新的").foregroundStyle(.secondary)
            default: EmptyView()
            }
            Spacer()
            Toggle("每天自动检查更新", isOn: $prefs.checks).toggleStyle(.checkbox)
            Button("现在检查") { up.check() }.disabled(up.state == .checking)
        }.font(.callout)
    }
}
