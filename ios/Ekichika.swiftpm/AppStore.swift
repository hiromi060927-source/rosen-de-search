import SwiftUI
import MapKit
import Observation

@MainActor
@Observable
final class AppStore {
    var prefs: Prefs
    var results: [Place] = []
    var hasSearched = false
    var searching = false
    var progress: Double = 0
    var warning: String?
    var focus: String?
    var appleItems: [String: MKMapItem] = [:]
    /// 検索のたびに増える番号（地図の全体表示に使う）
    var searchSerial = 0

    @ObservationIgnored private var cache: [String: SearchChunk] = [:]
    @ObservationIgnored let catalog = LineCatalog.shared
    @ObservationIgnored private let key = "ekichika.prefs.v1"

    init() {
        if let d = UserDefaults.standard.data(forKey: key), let p = try? JSONDecoder().decode(Prefs.self, from: d) {
            prefs = p
        } else {
            prefs = Prefs()
        }
        prefs.lines = prefs.lines.filter { catalog.byId[$0] != nil }
        if prefs.current != "all" && !prefs.lines.contains(prefs.current) { prefs.current = prefs.lines.first ?? "all" }
    }

    func save() {
        if let d = try? JSONEncoder().encode(prefs) { UserDefaults.standard.set(d, forKey: key) }
    }

    // MARK: Lines & stations

    var selectedLines: [RailLine] { prefs.lines.compactMap { catalog.byId[$0] } }

    func range(of line: RailLine) -> ClosedRange<Int> {
        let n = line.stations.count
        guard let r = prefs.ranges[line.id], r.count == 2 else { return 0...(n - 1) }
        let a = max(0, min(n - 1, r[0])), b = max(0, min(n - 1, r[1]))
        return min(a, b)...max(a, b)
    }

    func setRange(_ line: RailLine, start: Int? = nil, end: Int? = nil) {
        let r = range(of: line)
        prefs.ranges[line.id] = [start ?? r.lowerBound, end ?? r.upperBound]
    }

    func toggleLine(_ id: String) {
        if prefs.lines.contains(id) {
            prefs.lines.removeAll { $0 == id }
            prefs.ranges[id] = nil
            if prefs.current == id { prefs.current = prefs.lines.first ?? "all" }
        } else {
            prefs.lines.append(id)
            if prefs.lines.count == 1 { prefs.current = id }
        }
    }

    /// 定期区間の全駅（乗換駅はまとめる）
    var scopeStations: [ScopeStation] {
        var out: [ScopeStation] = []
        for l in selectedLines {
            for s in l.stations[range(of: l)] {
                if let i = out.firstIndex(where: { $0.name == s.name && Geo.distance($0.coord, s.coord) < 800 }) {
                    if !out[i].lines.contains(l) { out[i].lines.append(l) }
                } else {
                    out.append(ScopeStation(name: s.name, lat: s.lat, lon: s.lon, lines: [l]))
                }
            }
        }
        return out
    }

    /// 上の帯に出す駅
    var stripStations: [ScopeStation] {
        guard prefs.current != "all", let l = catalog.byId[prefs.current] else { return scopeStations }
        return l.stations[range(of: l)].map { ScopeStation(name: $0.name, lat: $0.lat, lon: $0.lon, lines: [l]) }
    }

    var currentLineLabel: String {
        if prefs.current == "all" || catalog.byId[prefs.current] == nil {
            return prefs.lines.isEmpty ? "路線を設定してください" : "すべてのマイ路線（\(prefs.lines.count)路線）"
        }
        return catalog.byId[prefs.current]!.display
    }

    var radiusMeters: Double { Double(prefs.walk) * 80 / 1.25 }

    func toggleFocus(_ name: String) { focus = focus == name ? nil : name }

    // MARK: Conditions

    var conditionText: String {
        var a = ["徒歩\(prefs.walk)分以内"]
        if prefs.sort == "station" { a.append("駅に近い順") }
        return a.joined(separator: "・")
    }

    func origin(user: CLLocation?) -> (coord: CLLocationCoordinate2D, label: String)? {
        if let f = focus, let s = scopeStations.first(where: { $0.name == f }) { return (s.coord, f + "駅から") }
        if let u = user { return (u.coordinate, "現在地から") }
        let sts = scopeStations
        if let s = sts.first(where: { $0.name == prefs.baseStation }) ?? sts.first { return (s.coord, s.name + "駅から") }
        return nil
    }

    func filtered(user: CLLocation?) -> [Place] {
        let o = origin(user: user)?.coord
        var list = results.filter { p in focus == nil || p.stationName == focus }
        if prefs.sort == "station" {
            list.sort { $0.stationDistance < $1.stationDistance }
        } else if let o {
            list.sort { Geo.distance(o, $0.coord) < Geo.distance(o, $1.coord) }
        }
        return list
    }

    // MARK: Search

    func search(_ query: String, label: String? = nil) async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        let label = label ?? q
        prefs.query = q
        prefs.queryLabel = label
        prefs.history = [label] + prefs.history.filter { $0 != label }
        if prefs.history.count > 20 { prefs.history = Array(prefs.history.prefix(20)) }

        let sts = scopeStations
        hasSearched = true
        guard !sts.isEmpty else { results = []; return }
        searching = true
        progress = 0
        warning = nil

        let term = Catalog.aliases[q] ?? q
        let radius = radiusMeters
        // 近い駅はまとめて1回で検索（Apple の検索には回数制限があるので広めにまとめる）
        let clusterDist = 1000.0
        var groups: [[ScopeStation]] = []
        for s in sts {
            if let i = groups.firstIndex(where: { Geo.distance($0[0].coord, s.coord) < clusterDist }) { groups[i].append(s) }
            else { groups.append([s]) }
        }
        let jobs: [(center: CLLocationCoordinate2D, radius: Double, key: String)] = groups.map { g in
            let lat = g.map(\.lat).reduce(0, +) / Double(g.count)
            let lon = g.map(\.lon).reduce(0, +) / Double(g.count)
            let c = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            let spread = g.map { Geo.distance(c, $0.coord) }.max() ?? 0
            let r = spread + radius + 100
            return (c, r, "\(term)|\(String(format: "%.4f,%.4f", lat, lon))|\(Int(r))")
        }

        var found: [String: Place] = [:]
        var items: [String: MKMapItem] = [:]
        var errors: [String] = []
        var done = 0
        let limit = 2

        await withTaskGroup(of: (String, SearchChunk).self) { group in
            var next = 0
            func launch(_ i: Int) {
                let job = jobs[i]
                if let cached = cache[job.key] {
                    group.addTask { (job.key, cached) }
                } else {
                    group.addTask {
                        let chunk = await SearchService.apple(term: term, center: job.center, radius: job.radius)
                        return (job.key, chunk)
                    }
                }
            }
            while next < min(limit, jobs.count) { launch(next); next += 1 }
            for await (k, chunk) in group {
                if chunk.error == nil { cache[k] = chunk } else if let e = chunk.error { errors.append(e) }
                for p in chunk.places { found[p.id] = p }
                items.merge(chunk.items) { a, _ in a }
                done += 1
                progress = Double(done) / Double(jobs.count)
                if next < jobs.count { launch(next); next += 1 }
            }
        }

        var list: [Place] = []
        for var p in found.values {
            guard let near = sts.min(by: { Geo.distance($0.coord, p.coord) < Geo.distance($1.coord, p.coord) }) else { continue }
            let d = Geo.distance(near.coord, p.coord)
            let w = Geo.walkMinutes(d)
            guard w <= prefs.walk else { continue }
            p.stationName = near.name
            p.stationColor = near.color
            p.stationDistance = d
            p.walkMin = w
            p.bearing = Geo.bearing(near.coord, p.coord)
            list.append(p)
        }
        results = list
        appleItems = items
        warning = errors.first
        searching = false
        searchSerial += 1
    }

    func clearSearch() {
        prefs.query = ""
        prefs.queryLabel = ""
        results = []
        hasSearched = false
        warning = nil
    }

    // MARK: Saved

    func isSaved(_ p: Place) -> Bool { prefs.saved.contains { $0.id == p.id } }

    func toggleSave(_ p: Place) {
        if isSaved(p) { prefs.saved.removeAll { $0.id == p.id }; return }
        prefs.saved.insert(SavedPlace(id: p.id, name: p.name, station: p.stationName, walk: p.walkMin,
                                      address: p.address, lat: p.lat, lon: p.lon,
                                      url: p.googleMapsURL.absoluteString), at: 0)
    }

    func mapItem(for p: Place) -> MKMapItem {
        if let item = appleItems[p.id] { return item }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: p.coord))
        item.name = p.name
        return item
    }
}

@MainActor
@Observable
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    var location: CLLocation?
    var denied = false
    @ObservationIgnored private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func request() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
        default: denied = true
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let l = locations.last
        Task { @MainActor in self.location = l }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let s = manager.authorizationStatus
        if s == .authorizedWhenInUse || s == .authorizedAlways { manager.requestLocation() }
        Task { @MainActor in self.denied = (s == .denied || s == .restricted) }
    }
}
