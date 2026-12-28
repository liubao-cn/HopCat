import HopCatCore
import SwiftUI

/// 收藏柜：小猫带回来的东西都在这儿。没有进度，也不催你集齐
struct CabinetView: View {
    let director: Director
    @State private var shelf = Shelf()
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private static let day: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = "M 月 d 日"; return f }()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(shelf.items.isEmpty ? "还没有东西" : "\(shelf.items.count) 样，一共 \(shelf.total) 件").font(.title3.bold())
            if shelf.items.isEmpty {
                VStack(spacing: 10) { GiftIcon(gift: .box).frame(width: 72, height: 72).opacity(0.45); Text("你走开一会儿，它会溜出去逛。回来时，有时会叼着一件小东西等你，点一下就收进这里。").foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 300) }.frame(maxWidth: .infinity, minHeight: 220)
            } else {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                        ForEach(shelf.items.sorted { $0.last > $1.last }) { i in
                            VStack(spacing: 3) {
                                GiftIcon(gift: i.gift).frame(width: 58, height: 58)
                                HStack(spacing: 4) { Text(i.gift.name).font(.callout.weight(.medium)); if i.count > 1 { Text("×\(i.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary) } }
                                Text(i.apps.suffix(2).joined(separator: "、") + (i.apps.count > 2 ? " 等" : "")).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                                Text(Self.day.string(from: i.first)).font(.caption2).foregroundStyle(.tertiary)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 10).padding(.horizontal, 6).background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
                            .help("从 \(i.apps.joined(separator: "、")) 叼来的，最近一次 \(Self.day.string(from: i.last))").accessibilityElement(children: .combine)
                        }
                    }
                }.frame(minHeight: 260)
            }
            Text("它只看逛过的是哪个软件，不看里面的内容。一小时最多带一件，都存在你的电脑上。").font(.caption).foregroundStyle(.secondary)
        }
        .padding(20).frame(width: 520, height: 420).onAppear { shelf = director.gifts; director.seenGifts() }.onReceive(tick) { _ in if director.gifts.total != shelf.total { shelf = director.gifts } }
    }
}

struct GiftIcon: View {
    let gift: Gift
    var body: some View { Canvas { c, s in c.withCGContext { g in g.translateBy(x: s.width / 2, y: s.height / 2); g.scaleBy(x: s.width / 42, y: s.width / 42); GiftArt.draw(g, gift) } }.accessibilityHidden(true) }
}
