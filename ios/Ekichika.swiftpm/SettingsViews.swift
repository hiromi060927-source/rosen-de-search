import SwiftUI
import MapKit

// MARK: - 定期券区間

struct LineSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""

    var body: some View {
        let lines = store.catalog.lines.filter { query.isEmpty || ($0.display + $0.name).contains(query) }
        let grouped = Dictionary(grouping: lines.filter { !store.prefs.lines.contains($0.id) || !query.isEmpty }, by: \.company)
        List {
            if query.isEmpty {
                Section {
                    if store.selectedLines.isEmpty {
                        Text("下のリストから、ふだん使う路線を選んでください").foregroundStyle(.secondary)
                    }
                    ForEach(store.selectedLines) { l in
                        MyLineRow(line: l)
                    }
                } header: {
                    Text("マイ路線")
                } footer: {
                    Text("定期券の区間に合わせて、始点と終点を選んでください。この区間の駅だけを検索します。")
                }
            }
            ForEach(LineCatalog.companyOrder, id: \.self) { co in
                if let ls = grouped[co], !ls.isEmpty {
                    Section(co) {
                        ForEach(ls) { l in
                            Button { withAnimation { store.toggleLine(l.id) } } label: {
                                HStack(spacing: 10) {
                                    RoundedRectangle(cornerRadius: 2).fill(l.color).frame(width: 5, height: 24)
                                    Text(l.display).foregroundStyle(.primary)
                                    Text("\(l.stations.count)駅").font(.caption).foregroundStyle(.secondary)
                                    Spacer()
                                    Image(systemName: store.prefs.lines.contains(l.id) ? "checkmark.circle.fill" : "plus.circle")
                                        .foregroundStyle(store.prefs.lines.contains(l.id) ? Theme.teal : Color.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "路線名・会社名（例：阪急、地下鉄）")
        .navigationTitle("定期券区間")
    }
}

struct MyLineRow: View {
    @Environment(AppStore.self) private var store
    let line: RailLine

    var body: some View {
        let r = store.range(of: line)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2).fill(line.color).frame(width: 5, height: 24)
                Text(line.display).font(.system(size: 16, weight: .bold))
                Spacer()
                Text("\(r.count)駅").font(.caption).foregroundStyle(.secondary)
                Button { withAnimation { store.toggleLine(line.id) } } label: {
                    Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
            }
            HStack {
                Picker("始点", selection: Binding(get: { r.lowerBound }, set: { store.setRange(line, start: $0) })) {
                    ForEach(line.stations.indices, id: \.self) { i in Text(line.stations[i].name).tag(i) }
                }
                .labelsHidden()
                Text("〜").foregroundStyle(.secondary)
                Picker("終点", selection: Binding(get: { r.upperBound }, set: { store.setRange(line, end: $0) })) {
                    ForEach(line.stations.indices, id: \.self) { i in Text(line.stations[i].name).tag(i) }
                }
                .labelsHidden()
            }
            .pickerStyle(.menu)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 保存

struct SavedView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            if store.prefs.saved.isEmpty {
                ContentUnavailableView("保存した場所はありません", systemImage: "bookmark",
                                       description: Text("お店カードの「保存」で、気になった場所をここに残せます。"))
            }
            ForEach(store.prefs.saved) { s in
                Button {
                    if let u = URL(string: s.url), !s.url.isEmpty {
                        UIApplication.shared.open(u)
                    } else {
                        let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: s.lat, longitude: s.lon)))
                        item.name = s.name
                        item.openInMaps()
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(s.name).font(.system(size: 16, weight: .bold)).foregroundStyle(.primary)
                        Text("\(s.station)駅 徒歩約\(s.walk)分").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.teal)
                        if !s.address.isEmpty { Text(s.address).font(.caption).foregroundStyle(.secondary) }
                    }
                }
            }
            .onDelete { idx in store.prefs.saved.remove(atOffsets: idx) }
        }
        .navigationTitle("保存")
    }
}

// MARK: - 設定

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(LocationProvider.self) private var location

    var body: some View {
        @Bindable var store = store
        Form {
            Section {
                HStack {
                    Text("現在地")
                    Spacer()
                    Text(location.location != nil ? "取得済み" : location.denied ? "許可されていません" : "取得中…")
                        .foregroundStyle(.secondary)
                }
                Picker("現在地が使えないときの基準駅", selection: $store.prefs.baseStation) {
                    Text("最初の駅").tag("")
                    ForEach(store.scopeStations) { s in Text(s.name).tag(s.name) }
                }
            } header: {
                Text("並べ替えの基準")
            } footer: {
                Text("ふだんは現在地から近い順に並べます。")
            }
            Section("このアプリについて") {
                Text("駅から店までの徒歩分数は、直線距離をもとにした目安（道のりを直線の1.25倍、80m/分として計算）です。")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("お店の情報：Apple Maps。「写真・営業時間」で Apple のプレイスカードを表示し、「Google」は Google マップのアプリまたはサイトで開きます。")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("駅データ：駅データ.jp（open-data-jp-railway-stations）")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("設定")
    }
}
