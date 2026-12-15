import SwiftUI
import MapKit

// MARK: - 路線カード（上の帯）

struct LineCard: View {
    @Environment(AppStore.self) private var store
    let places: [Place]

    var body: some View {
        @Bindable var store = store
        let counts = Dictionary(grouping: places, by: \.stationName).mapValues(\.count)
        let strip = store.stripStations
        let line = store.prefs.current == "all" ? nil : store.catalog.byId[store.prefs.current]
        VStack(spacing: 0) {
            Menu {
                Picker("路線", selection: $store.prefs.current) {
                    Text("すべてのマイ路線").tag("all")
                    ForEach(store.selectedLines) { l in Text(l.display).tag(l.id) }
                }
            } label: {
                HStack(spacing: 8) {
                    Circle().fill(line?.color ?? Theme.teal).frame(width: 9, height: 9)
                    Text(store.currentLineLabel).font(.system(size: 14, weight: .black)).lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 12).frame(height: 34)
            }
            Divider()
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(Array(strip.enumerated()), id: \.element.id) { i, s in
                            let color = line?.color ?? s.color
                            let focused = store.focus == s.name
                            Button { withAnimation { store.toggleFocus(s.name) } } label: {
                                VStack(spacing: 3) {
                                    ZStack {
                                        HStack(spacing: 0) {
                                            Rectangle().fill(i == 0 ? Color.clear : color)
                                            Rectangle().fill(i == strip.count - 1 ? Color.clear : color)
                                        }
                                        .frame(height: 3)
                                        Circle().fill(focused ? color : Color(.systemBackground))
                                            .frame(width: focused ? 15 : 12, height: focused ? 15 : 12)
                                            .overlay(Circle().stroke(color, lineWidth: 2.5))
                                    }
                                    .frame(height: 16)
                                    Text(s.name)
                                        .font(.system(size: 10, weight: focused ? .black : .bold))
                                        .foregroundStyle(focused ? Color.primary : Color.secondary)
                                        .lineLimit(1)
                                }
                                .frame(width: 50)
                                .overlay(alignment: .topTrailing) {
                                    if let c = counts[s.name], store.hasSearched {
                                        Text("\(c)").font(.system(size: 9, weight: .black)).foregroundStyle(.white)
                                            .padding(.horizontal, 4).frame(minWidth: 15, minHeight: 15)
                                            .background(Theme.orange, in: Capsule())
                                            .offset(x: -2, y: -5)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .id(s.name)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 8).padding(.bottom, 5)
                }
                .onChange(of: store.focus) { if let f = store.focus { withAnimation { proxy.scrollTo(f, anchor: .center) } } }
            }
        }
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(.separator).opacity(0.6), lineWidth: 1))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }
}

// MARK: - お店カード

struct PlaceCard: View {
    @Environment(AppStore.self) private var store
    let place: Place
    let selected: Bool
    let onCard: () -> Void
    let onDetail: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            CategoryIcon(category: place.category, size: 56)
            VStack(alignment: .leading, spacing: 3) {
                StationLine(place: place)
                Text(place.name).font(.system(size: 15, weight: .black)).lineLimit(1)
                PlaceTags(place: place)
                InfoLine(place: place)
                PlaceActions(place: place, compact: true, onCard: onCard, onDetail: onDetail)
                    .padding(.top, 3)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(selected ? Theme.teal : .clear, lineWidth: 2))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .padding(.vertical, 4)
    }
}

struct PlaceActions: View {
    @Environment(AppStore.self) private var store
    let place: Place
    var compact = false
    let onCard: () -> Void
    let onDetail: () -> Void
    var body: some View {
        HStack(spacing: 6) {
            SmallButton(title: "写真・営業時間", icon: "photo.on.rectangle", on: true, action: onCard)
            if !compact {
                SmallButton(title: "ルート", icon: "figure.walk") {
                    store.mapItem(for: place).openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
                }
            }
            SmallButton(title: "Google", icon: "arrow.up.right.square", action: onDetail)
            SmallButton(title: store.isSaved(place) ? "保存済み" : "保存",
                        icon: store.isSaved(place) ? "bookmark.fill" : "bookmark",
                        on: store.isSaved(place)) { store.toggleSave(place) }
        }
    }
}

struct StationLine: View {
    let place: Place
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "mappin.circle.fill").foregroundStyle(place.stationColor).font(.system(size: 12))
            Text(place.stationName + "駅").font(.system(size: 12, weight: .black))
            Text("徒歩約\(place.walkMin)分・\(Geo.direction(place.bearing))へ\(Geo.format(place.stationDistance))")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .lineLimit(1)
    }
}

struct PlaceTags: View {
    let place: Place
    var body: some View {
        HStack(spacing: 4) {
            if let c = place.category { Tag(text: c, style: .price) }
            if place.phone != nil { Tag(text: "電話あり", style: .plain) }
            if place.website != nil { Tag(text: "Webあり", style: .plain) }
        }
        .lineLimit(1)
    }
}

struct InfoLine: View {
    @Environment(AppStore.self) private var store
    @Environment(LocationProvider.self) private var location
    let place: Place
    var body: some View {
        HStack(spacing: 4) {
            if let o = store.origin(user: location.location) {
                Text(o.label + Geo.format(Geo.distance(o.coord, place.coord)))
            }
            if !place.address.isEmpty {
                Text("・" + place.address)
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}

struct Tag: View {
    enum Style { case price, plain }
    let text: String
    let style: Style
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .padding(.horizontal, 6).padding(.vertical, 1.5)
            .foregroundStyle(style == .price ? Theme.teal : Color.secondary)
            .background(style == .price ? Theme.tealSoft : Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 6))
            .fixedSize()
    }
}

struct SmallButton: View {
    let title: String
    let icon: String
    var on = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 10, weight: .bold))
                Text(title).font(.system(size: 12, weight: .bold))
            }
            .padding(.horizontal, 9).frame(height: 28)
            .foregroundStyle(on ? Theme.teal : Color.primary)
            .background(on ? Theme.tealSoft : Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(on ? Theme.teal : Color(.separator), lineWidth: 1))
            .fixedSize()
        }
        .buttonStyle(.plain)
    }
}

/// カテゴリに合わせたアイコン
struct CategoryIcon: View {
    let category: String?
    let size: CGFloat

    private var symbol: String {
        switch category {
        case "カフェ": return "cup.and.saucer.fill"
        case "飲食店": return "fork.knife"
        case "パン屋": return "birthday.cake.fill"
        case "バー・ナイトライフ", "ブルワリー", "ワイナリー": return "wineglass.fill"
        case "スーパー・食料品": return "cart.fill"
        case "薬局": return "cross.case.fill"
        case "ジム": return "dumbbell.fill"
        case "病院": return "stethoscope"
        case "ランドリー": return "washer.fill"
        case "図書館": return "books.vertical.fill"
        case "銀行", "ATM": return "yensign.circle.fill"
        case "映画館": return "film.fill"
        case "公園": return "leaf.fill"
        case "ホテル": return "bed.double.fill"
        default: return "storefront.fill"
        }
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Theme.tealSoft)
            .frame(width: size, height: size)
            .overlay(Image(systemName: symbol).font(.system(size: size * 0.38, weight: .semibold)).foregroundStyle(Theme.teal))
    }
}

// MARK: - リスト

struct PlaceListView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let places: [Place]
    let onCard: (Place) -> Void
    let onDetail: (Place) -> Void

    var body: some View {
        NavigationStack {
            List(places) { p in
                HStack(alignment: .top, spacing: 12) {
                    CategoryIcon(category: p.category, size: 48)
                    VStack(alignment: .leading, spacing: 4) {
                        StationLine(place: p)
                        Text(p.name).font(.system(size: 16, weight: .black))
                        PlaceTags(place: p)
                        InfoLine(place: p)
                        PlaceActions(place: p, onCard: { dismiss(); onCard(p) }, onDetail: { onDetail(p) })
                    }
                }
                .padding(.vertical, 4)
            }
            .listStyle(.plain)
            .navigationTitle("\(store.prefs.queryLabel)・\(places.count)件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("地図") { dismiss() } } }
        }
    }
}

// MARK: - 検索

struct SearchSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool
    let onSearch: (String, String?) -> Void

    var body: some View {
        let f = text.trimmingCharacters(in: .whitespaces)
        let hist = store.prefs.history.filter { f.isEmpty || $0.contains(f) }.prefix(8)
        let presets = Catalog.presets.filter { !store.prefs.history.contains($0) && (f.isEmpty || $0.contains(f)) }
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("ランチ、ジム、マクド…", text: $text)
                        .focused($focused)
                        .submitLabel(.search)
                        .onSubmit { if !f.isEmpty { onSearch(f, nil) } }
                }
                .padding(.horizontal, 10).frame(height: 38)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                Button("キャンセル") { dismiss() }.font(.system(size: 15))
            }
            .padding(14)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !f.isEmpty && !hist.contains(f) && !presets.contains(f) {
                        SectionLabel("この言葉で探す")
                        Button { onSearch(f, nil) } label: {
                            Label("「\(f)」を\(store.scopeStations.count)駅のまわりで検索", systemImage: "magnifyingglass")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .padding(.vertical, 6)
                    }
                    if !hist.isEmpty {
                        HStack {
                            SectionLabel("最近の検索")
                            Spacer()
                            Button("すべて消す") { store.prefs.history = [] }.font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                        ForEach(Array(hist), id: \.self) { h in
                            HStack {
                                Button {
                                    if let t = Catalog.tags.first(where: { $0.label == h }) { onSearch(t.query, t.label) } else { onSearch(h, nil) }
                                } label: {
                                    Label(h, systemImage: "clock.arrow.circlepath").font(.system(size: 15, weight: .semibold))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .foregroundStyle(.primary)
                                Button { store.prefs.history.removeAll { $0 == h } } label: {
                                    Image(systemName: "xmark").font(.system(size: 12)).foregroundStyle(.secondary).frame(width: 32, height: 32)
                                }
                            }
                            .padding(.vertical, 4)
                            Divider()
                        }
                    }
                    if !presets.isEmpty {
                        SectionLabel("よく探されるもの")
                        FlowLayout(spacing: 6) {
                            ForEach(presets, id: \.self) { p in
                                Chip(text: p) { onSearch(p, nil) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
            }
        }
        .onAppear { focused = true }
    }
}

struct SectionLabel: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View {
        Text(text).font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).padding(.top, 14).padding(.bottom, 6)
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, w: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > maxW && x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            x += sz.width + spacing; rowH = max(rowH, sz.height); w = max(w, x)
        }
        return CGSize(width: proposal.width ?? w, height: y + rowH)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > b.maxX && x > b.minX { x = b.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing; rowH = max(rowH, sz.height)
        }
    }
}

// MARK: - 条件

struct FilterSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Form {
                Section {
                    Picker("徒歩", selection: $store.prefs.walk) {
                        ForEach([3, 5, 10, 15], id: \.self) { Text("\($0)分").tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("駅から徒歩")
                } footer: {
                    Text("徒歩分数は直線距離からの目安です。")
                }
                Section("並び順") {
                    Picker("並び順", selection: $store.prefs.sort) {
                        Text("現在地に近い順").tag("near")
                        Text("駅に近い順").tag("station")
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Button("条件をリセット") { store.prefs.walk = 5; store.prefs.sort = "near" }
                }
            }
            .navigationTitle("条件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完了") { dismiss() } } }
        }
    }
}
