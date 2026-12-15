import Foundation
import CoreLocation
import MapKit
import SwiftUI

struct SavedPlace: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var station: String
    var walk: Int
    var address: String
    var lat: Double
    var lon: Double
    var url: String
}

struct Prefs: Codable, Equatable {
    var lines: [String] = ["34002", "34003", "99610", "99611"]
    var ranges: [String: [Int]] = [:]
    var history: [String] = []
    var walk = 5
    var sort = "near"
    var baseStation = ""
    var current = "34002"
    var saved: [SavedPlace] = []
    var query = ""
    var queryLabel = ""
}

enum Catalog {
    static let tags: [(label: String, query: String)] = [
        ("#電源・Wi-Fi", "電源 Wi-Fi カフェ"), ("#カフェ・作業", "作業 カフェ"), ("#サクッと1人飯", "定食"),
        ("#ランチ", "ランチ"), ("#ディナー", "レストラン"), ("#ジム", "ジム"), ("#銭湯・サウナ", "銭湯"),
        ("#マクド", "マクドナルド"), ("#ラーメン", "ラーメン"), ("#居酒屋", "居酒屋"), ("#コンビニ", "コンビニ")
    ]
    static let presets = ["ランチ", "ディナー", "カフェ", "ジム", "銭湯", "サウナ", "マクド", "スタバ", "ラーメン", "居酒屋", "コンビニ", "本屋", "ドラッグストア", "コインランドリー"]
    static let aliases: [String: String] = [
        "マクド": "マクドナルド", "マック": "マクドナルド", "スタバ": "スターバックス", "ミスド": "ミスタードーナツ",
        "ケンタ": "ケンタッキー", "サイゼ": "サイゼリヤ", "ドンキ": "ドン・キホーテ", "ディナー": "レストラン"
    ]
}

// MARK: - Place

struct Place: Identifiable, Equatable {
    let id: String
    let name: String
    let category: String?
    let address: String
    let lat: Double
    let lon: Double
    var website: URL? = nil
    var phone: String? = nil

    // 検索後に計算
    var stationName = ""
    var stationColor = Theme.teal
    var stationDistance: Double = 0
    var walkMin = 0
    var bearing: Double = 0

    var coord: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }

    static func == (a: Place, b: Place) -> Bool { a.id == b.id }

    /// Google マップで店名＋住所を検索するURL（キー不要・無料のMaps URLs）
    var googleMapsURL: URL {
        var c = URLComponents(string: "https://www.google.com/maps/search/")!
        c.queryItems = [URLQueryItem(name: "api", value: "1"),
                        URLQueryItem(name: "query", value: address.isEmpty ? "\(name) \(lat),\(lon)" : "\(name) \(address)")]
        return c.url!
    }
}
