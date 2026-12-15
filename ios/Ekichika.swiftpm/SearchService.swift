import Foundation
import MapKit

struct SearchChunk {
    var places: [Place] = []
    var items: [String: MKMapItem] = [:]
    var error: String?
}

enum SearchService {

    // Apple Maps のスポット検索（MKLocalSearch）— キー不要・無料

    static func apple(term: String, center: CLLocationCoordinate2D, radius: Double) async -> SearchChunk {
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = term
        req.region = MKCoordinateRegion(center: center, latitudinalMeters: radius * 2, longitudinalMeters: radius * 2)
        req.resultTypes = .pointOfInterest
        if #available(iOS 18.0, *) { req.regionPriority = .required }
        do {
            let resp = try await MKLocalSearch(request: req).start()
            var chunk = SearchChunk()
            for item in resp.mapItems {
                let c = item.placemark.coordinate
                let id = "a:" + (item.name ?? "") + String(format: "%.5f,%.5f", c.latitude, c.longitude)
                let p = Place(id: id,
                              name: item.name ?? "名称不明",
                              category: categoryName(item.pointOfInterestCategory),
                              address: address(item.placemark),
                              lat: c.latitude, lon: c.longitude,
                              website: item.url,
                              phone: item.phoneNumber)
                chunk.places.append(p)
                chunk.items[id] = item
            }
            return chunk
        } catch {
            if let mk = error as? MKError, mk.code == .placemarkNotFound { return SearchChunk() }
            if let mk = error as? MKError, mk.code == .loadingThrottled {
                return SearchChunk(error: "検索回数の上限に達したため、一部の駅を検索できませんでした。少し待ってからもう一度お試しください。")
            }
            return SearchChunk(error: "一部の駅で検索に失敗しました（\(error.localizedDescription)）")
        }
    }

    private static func address(_ pm: MKPlacemark) -> String {
        [pm.administrativeArea, pm.locality, pm.subLocality, pm.thoroughfare, pm.subThoroughfare]
            .compactMap { $0 }.joined()
    }

    private static func categoryName(_ c: MKPointOfInterestCategory?) -> String? {
        guard let c else { return nil }
        let map: [MKPointOfInterestCategory: String] = [
            .cafe: "カフェ", .restaurant: "飲食店", .bakery: "パン屋", .brewery: "ブルワリー", .winery: "ワイナリー",
            .nightlife: "バー・ナイトライフ", .foodMarket: "スーパー・食料品", .store: "ショップ", .pharmacy: "薬局",
            .fitnessCenter: "ジム", .hospital: "病院", .laundry: "ランドリー", .library: "図書館", .bank: "銀行",
            .atm: "ATM", .postOffice: "郵便局", .movieTheater: "映画館", .museum: "博物館・美術館", .park: "公園",
            .hotel: "ホテル", .parking: "駐車場", .gasStation: "ガソリンスタンド", .school: "学校", .university: "大学"
        ]
        return map[c]
    }
}
