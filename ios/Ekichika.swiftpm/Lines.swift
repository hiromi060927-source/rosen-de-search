import SwiftUI
import CoreLocation

struct Station: Hashable {
    let name: String
    let lat: Double
    let lon: Double
    var coord: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
}

struct RailLine: Identifiable, Hashable {
    let id: String
    let name: String
    let company: String
    let display: String
    let color: Color
    let stations: [Station]
}

/// 定期区間に含まれる駅（同じ名前の乗換駅は1つにまとめる）
struct ScopeStation: Identifiable, Hashable {
    let name: String
    let lat: Double
    let lon: Double
    var lines: [RailLine]
    var id: String { name }
    var coord: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
    var color: Color { lines.first?.color ?? Theme.teal }
}

final class LineCatalog {
    static let shared = LineCatalog()
    let lines: [RailLine]
    let byId: [String: RailLine]

    static let companyOrder = ["阪急", "JR", "Osaka Metro", "京都市営地下鉄", "京阪", "阪神", "近鉄", "南海", "神戸市営地下鉄", "北大阪急行", "大阪モノレール", "能勢電鉄", "叡山電鉄", "嵐電", "山陽電鉄", "神戸電鉄", "神戸新交通", "神戸高速", "北神急行", "泉北高速", "阪堺電車", "近江鉄道", "京都丹後鉄道", "和歌山電鐵", "水間鉄道", "嵯峨野観光鉄道", "その他"]

    private static let companies: [(String, String, String)] = [
        ("阪急", "阪急", "7B2232"), ("阪神", "阪神", "0A6CB7"), ("京阪", "京阪", "0B7A4B"), ("近鉄", "近鉄", "D6153A"),
        ("南海", "南海", "F18A00"), ("大阪市高速電気軌道", "Osaka Metro", ""), ("京都市営地下鉄", "京都市営地下鉄", ""),
        ("神戸市営地下鉄", "神戸市営地下鉄", "0F9A5A"), ("神戸新交通", "神戸新交通", "3B8FD0"), ("神戸高速", "神戸高速", "555555"),
        ("神戸電鉄", "神戸電鉄", "C8102E"), ("山陽電鉄", "山陽電鉄", "D01F2E"), ("北大阪急行電鉄", "北大阪急行", "E5171F"),
        ("北神急行", "北神急行", "0F9A5A"), ("能勢電鉄", "能勢電鉄", "8A2432"), ("大阪高速鉄道", "大阪モノレール", "0072BC"),
        ("大阪モノレール", "大阪モノレール", "0072BC"), ("泉北高速鉄道", "泉北高速", "2A7BC1"), ("叡山電鉄", "叡山電鉄", "2B8A3E"),
        ("京福電鉄", "嵐電", "9B2335"), ("阪堺電軌", "阪堺電車", "2B8A3E"), ("近江鉄道", "近江鉄道", "1F5FA8"),
        ("京都丹後鉄道", "京都丹後鉄道", "B4282E"), ("和歌山電鐵", "和歌山電鐵", "D14B2A"), ("水間鉄道", "水間鉄道", "2A7BC1"),
        ("嵯峨野観光鉄道", "嵯峨野観光鉄道", "7A4B2A")
    ]
    private static let lineColors: [String: String] = [
        "御堂筋線": "E5171F", "谷町線": "7A3B8F", "四つ橋線": "0078BA", "中央線": "019A66", "千日前線": "E44D93",
        "堺筋線": "814721", "長堀鶴見緑地線": "8CBA3B", "今里筋線": "EE7B1A", "南港ポートタウン線": "00A3D9",
        "烏丸線": "1F9A4B", "東西線": "E2701B", "大阪環状線": "E8443A", "大和路線": "00A33C",
        "阪和線(天王寺～和歌山)": "F39800", "JR東西線": "E3007F", "嵯峨野線": "8A4B9C", "奈良線": "A8823A",
        "湖西線": "1AA0D6", "福知山線": "F6B500", "片町線": "E6488A"
    ]

    private struct RawLine: Decodable { let id: String; let name: String; let st: [RawSt] }
    private struct RawSt: Decodable { let n: String; let la: Double; let lo: Double }

    private init() {
        var out: [RailLine] = []
        if let url = Bundle.module.url(forResource: "stations", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let raw = try? JSONDecoder().decode([RawLine].self, from: data) {
            for r in raw {
                var company = "JR", short = r.name, hex = "1D6FB8"
                for (prefix, label, c) in Self.companies where r.name.hasPrefix(prefix) {
                    company = label
                    short = String(r.name.dropFirst(prefix.count))
                    if short.isEmpty { short = r.name }
                    hex = c.isEmpty ? "666666" : c
                    break
                }
                if company == "JR" && !r.id.hasPrefix("11") { company = "その他" }
                if let c = Self.lineColors[short] { hex = c }
                let display: String
                switch company {
                case "JR": display = r.name.hasPrefix("JR") ? r.name : "JR" + r.name
                case "その他": display = r.name
                default: display = company + " " + short
                }
                out.append(RailLine(id: r.id, name: r.name, company: company, display: display,
                                    color: Color(hex: hex),
                                    stations: r.st.map { Station(name: $0.n, lat: $0.la, lon: $0.lo) }))
            }
        }
        lines = out
        byId = Dictionary(uniqueKeysWithValues: out.map { ($0.id, $0) })
    }
}

enum Geo {
    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }
    static func bearing(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let r = Double.pi / 180
        let y = sin((b.longitude - a.longitude) * r) * cos(b.latitude * r)
        let x = cos(a.latitude * r) * sin(b.latitude * r) - sin(a.latitude * r) * cos(b.latitude * r) * cos((b.longitude - a.longitude) * r)
        return (atan2(y, x) / r + 360).truncatingRemainder(dividingBy: 360)
    }
    static func direction(_ deg: Double) -> String {
        ["北", "北東", "東", "南東", "南", "南西", "西", "北西"][Int((deg / 45).rounded()) % 8]
    }
    /// 直線距離からの徒歩分数の目安（道のりは直線の約1.25倍、80m/分）
    static func walkMinutes(_ meters: Double) -> Int { max(1, Int((meters * 1.25 / 80).rounded())) }
    static func format(_ m: Double) -> String {
        m < 1000 ? "\(Int((m / 10).rounded()) * 10)m" : String(format: "%.1fkm", m / 1000)
    }
}
