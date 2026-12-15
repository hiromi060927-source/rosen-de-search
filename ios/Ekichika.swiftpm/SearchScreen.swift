import SwiftUI
import MapKit

struct SearchScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(LocationProvider.self) private var location

    @State private var camera: MapCameraPosition = .automatic
    @State private var region: MKCoordinateRegion?
    @State private var selection: String?
    @State private var showSearch = false
    @State private var showFilter = false
    @State private var showList = false
    @State private var detailItem: MKMapItem?

    var body: some View {
        let places = store.filtered(user: location.location)
        VStack(spacing: 0) {
            header
            LineCard(places: places)
                .padding(.horizontal, 12)
            chipRow
                .padding(.vertical, 6)
            Divider()
            ZStack(alignment: .bottom) {
                map(places)
                bottom(places)
            }
        }
        .sheet(isPresented: $showSearch) {
            SearchSheet { q, label in
                showSearch = false
                Task { await store.search(q, label: label) }
            }
            .presentationDetents([.large])
        }
        .sheet(isPresented: $showFilter) {
            FilterSheet().presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showList) {
            PlaceListView(places: places, onCard: openCard, onDetail: openDetail)
                .presentationDetents([.medium, .large])
        }
        .modifier(DetailSheet(item: $detailItem))
        .onChange(of: store.searchSerial) { selection = nil; fit(places: store.filtered(user: location.location)) }
        .onChange(of: store.prefs.walk) { rerun() }
        .onChange(of: store.prefs.lines) { store.focus = nil; rerun(); fitStations() }
        .onChange(of: store.prefs.ranges) { rerun(); fitStations() }
        .onChange(of: store.prefs.current) { store.focus = nil; fitStations() }
        .onChange(of: store.focus) { selection = nil; if store.focus != nil { fitStations() } }
        .onChange(of: selection) {
            guard let id = selection, let p = places.first(where: { $0.id == id }) else { return }
            let span = region?.span ?? MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
            let center = CLLocationCoordinate2D(latitude: p.lat - span.latitudeDelta * 0.2, longitude: p.lon)
            withAnimation(.easeInOut(duration: 0.35)) { camera = .region(MKCoordinateRegion(center: center, span: span)) }
        }
        .onAppear { fitStations() }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 9)
                .fill(Theme.teal)
                .frame(width: 30, height: 30)
                .overlay(Image(systemName: "tram.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 0) {
                Text("えきちか").font(.system(size: 17, weight: .black))
                Text("沿線駅近ナビ").font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Spacer()
            Button { showSearch = true } label: {
                Image(systemName: "magnifyingglass").font(.system(size: 19, weight: .semibold))
                    .frame(width: 40, height: 40)
            }
            .foregroundStyle(.primary)
            .accessibilityLabel("検索")
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    // MARK: Chips

    private var chipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Button { showFilter = true } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.3").font(.system(size: 11, weight: .bold))
                        Text(store.conditionText)
                    }
                    .font(.system(size: 12, weight: .heavy))
                    .padding(.horizontal, 10).frame(height: 30)
                    .foregroundStyle(Theme.teal)
                    .background(Theme.tealSoft, in: Capsule())
                    .overlay(Capsule().stroke(Theme.teal, lineWidth: 1.5))
                }
                Rectangle().fill(Color(.separator)).frame(width: 1, height: 18)
                if !store.prefs.queryLabel.isEmpty && !Catalog.tags.contains(where: { $0.label == store.prefs.queryLabel }) {
                    Chip(text: store.prefs.queryLabel + "  ✕", on: true, dark: true) { store.clearSearch() }
                }
                ForEach(Catalog.tags, id: \.label) { t in
                    Chip(text: t.label, on: store.prefs.queryLabel == t.label) {
                        if store.prefs.queryLabel == t.label { store.clearSearch() }
                        else { Task { await store.search(t.query, label: t.label) } }
                    }
                }
            }
            .padding(.horizontal, 12)
        }
    }

    // MARK: Map

    private func map(_ places: [Place]) -> some View {
        let strip = store.stripStations
        let lines = store.selectedLines
        return Map(position: $camera, selection: $selection) {
            UserAnnotation()
            ForEach(lines) { l in
                let on = store.prefs.current == "all" || store.prefs.current == l.id
                MapPolyline(coordinates: l.stations[store.range(of: l)].map(\.coord))
                    .stroke(on ? Theme.teal : Color.gray.opacity(0.45), style: StrokeStyle(lineWidth: on ? 5 : 3, lineCap: .round, lineJoin: .round))
            }
            ForEach(strip) { s in
                MapCircle(center: s.coord, radius: store.radiusMeters)
                    .foregroundStyle(Theme.teal.opacity(store.focus == s.name ? 0.24 : 0.10))
                    .stroke(Theme.teal.opacity(0.35), lineWidth: 1)
            }
            ForEach(strip) { s in
                Annotation(s.name, coordinate: s.coord, anchor: .center) {
                    StationMarker(focused: store.focus == s.name)
                        .onTapGesture { store.toggleFocus(s.name) }
                }
            }
            ForEach(places) { p in
                Annotation(p.name, coordinate: p.coord, anchor: .bottom) {
                    PlacePin(walk: p.walkMin, selected: selection == p.id)
                }
                .tag(p.id)
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        .onMapCameraChange(frequency: .onEnd) { ctx in region = ctx.region }
    }

    // MARK: Bottom

    @ViewBuilder
    private func bottom(_ places: [Place]) -> some View {
        VStack(spacing: 6) {
            if store.prefs.lines.isEmpty {
                Notice(text: "「定期券区間」タブで、使う路線と区間を設定してください")
            } else if store.searching {
                VStack(alignment: .leading, spacing: 8) {
                    Text("「\(store.prefs.queryLabel)」を\(store.scopeStations.count)駅のまわりで検索中…")
                        .font(.system(size: 13, weight: .bold))
                    ProgressView(value: store.progress).tint(Theme.teal)
                }
                .padding(12)
                .background(.background, in: RoundedRectangle(cornerRadius: 14))
                .shadow(color: .black.opacity(0.15), radius: 10, y: 3)
                .padding(.horizontal, 12)
            } else if !store.hasSearched {
                Notice(text: "タグか右上の検索から、定期区間の駅近を探せます")
            } else {
                if let w = store.warning { Notice(text: w, small: true) }
                HStack {
                    let origin = store.origin(user: location.location)?.label ?? ""
                    (Text("\(places.count)件").foregroundStyle(Theme.teal).bold() +
                     Text("  " + (store.prefs.sort == "station" ? "駅に近い順" : origin + "近い順")))
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10).frame(height: 28)
                        .background(.background, in: Capsule())
                        .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
                    Spacer()
                    if !places.isEmpty {
                        Button("リストで見る") { showList = true }
                            .font(.system(size: 12, weight: .bold))
                            .padding(.horizontal, 12).frame(height: 30)
                            .foregroundStyle(Color(.systemBackground))
                            .background(Color.primary, in: Capsule())
                    }
                }
                .padding(.horizontal, 12)
                if places.isEmpty {
                    Notice(text: "条件に合う場所が見つかりませんでした。条件やタグを変えてみてください")
                } else {
                    carousel(places)
                }
            }
        }
        .padding(.bottom, 8)
    }

    private func carousel(_ places: [Place]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) {
                ForEach(places) { p in
                    PlaceCard(place: p, selected: selection == p.id, onCard: { openCard(p) }, onDetail: { openDetail(p) })
                        .containerRelativeFrame(.horizontal) { w, _ in w * 0.9 }
                        .id(p.id)
                        .onTapGesture { selection = p.id; openCard(p) }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 12, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $selection)
    }

    // MARK: Helpers

    /// Apple のプレイスカード（写真・営業時間・評価）をアプリ内で表示。iOS 17 は Apple Maps アプリで開く
    private func openCard(_ p: Place) {
        let item = store.mapItem(for: p)
        if #available(iOS 18.0, *) { detailItem = item } else { item.openInMaps() }
    }

    /// Google マップで開く（アプリがあればアプリ、なければブラウザ）
    private func openDetail(_ p: Place) {
        UIApplication.shared.open(p.googleMapsURL)
    }

    private func rerun() {
        guard !store.prefs.query.isEmpty, store.hasSearched else { return }
        Task { await store.search(store.prefs.query, label: store.prefs.queryLabel) }
    }

    private func fitStations() {
        let pts = store.focus.flatMap { f in store.scopeStations.filter { $0.name == f } } ?? store.stripStations
        fit(coords: pts.map(\.coord), minSpan: 0.008)
    }

    private func fit(places: [Place]) {
        if places.isEmpty { fitStations() } else { fit(coords: places.map(\.coord), minSpan: 0.006) }
    }

    private func fit(coords: [CLLocationCoordinate2D], minSpan: Double) {
        guard let first = coords.first else { return }
        var minLat = first.latitude, maxLat = first.latitude, minLon = first.longitude, maxLon = first.longitude
        for c in coords {
            minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude); maxLon = max(maxLon, c.longitude)
        }
        let latSpan = max(minSpan, (maxLat - minLat) * 1.3) / 0.62   // 下のカードぶん余白
        let lonSpan = max(minSpan, (maxLon - minLon) * 1.3)
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2 - latSpan * 0.17, longitude: (minLon + maxLon) / 2)
        withAnimation(.easeInOut(duration: 0.4)) {
            camera = .region(MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: latSpan, longitudeDelta: lonSpan)))
        }
    }
}

// MARK: - Small views

struct Chip: View {
    let text: String
    var on = false
    var dark = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 12, weight: .bold))
                .padding(.horizontal, 10).frame(height: 30)
                .foregroundStyle(on ? Color.white : Color.primary)
                .background(on ? (dark ? Color.primary : Theme.teal) : Color(.systemBackground), in: Capsule())
                .overlay(Capsule().stroke(on ? Color.clear : Color(.separator), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct Notice: View {
    let text: String
    var small = false
    var body: some View {
        Text(text)
            .font(.system(size: small ? 11 : 13, weight: .semibold))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(small ? 8 : 12)
            .background(.background, in: RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
            .padding(.horizontal, 12)
    }
}

struct StationMarker: View {
    let focused: Bool
    var body: some View {
        Circle()
            .fill(Theme.blue)
            .frame(width: focused ? 20 : 16, height: focused ? 20 : 16)
            .overlay(Image(systemName: "tram.fill").font(.system(size: focused ? 10 : 8, weight: .bold)).foregroundStyle(.white))
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
    }
}

struct PlacePin: View {
    let walk: Int
    let selected: Bool
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: "figure.walk").font(.system(size: 10, weight: .bold))
                Text("徒歩\(walk)分").font(.system(size: 11, weight: .bold))
            }
            .padding(.horizontal, 8).frame(height: 24)
            .foregroundStyle(selected ? Color.white : Color.black)
            .background(selected ? Color.black : Color.white, in: Capsule())
            .overlay(Capsule().stroke(selected ? Color.black : Theme.orange, lineWidth: 1.5))
            Triangle().fill(selected ? Color.black : Theme.orange).frame(width: 10, height: 6)
        }
        .scaleEffect(selected ? 1.15 : 1, anchor: .bottom)
        .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
        .animation(.spring(duration: 0.25), value: selected)
    }
}

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

/// iOS 18 以降：Apple Maps のプレイスカード（写真・営業時間・評価など）をシートで表示
struct DetailSheet: ViewModifier {
    @Binding var item: MKMapItem?
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.mapItemDetailSheet(item: $item)
        } else {
            content
        }
    }
}
