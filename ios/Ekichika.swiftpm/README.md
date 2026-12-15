# えきちか（沿線駅近ナビ）iOSアプリ

定期区間の路線を登録して、その区間の駅の近くにあるお店や施設をまとめて探す iOS アプリです。
地図とお店の情報は Apple Maps（MapKit）、詳細は Google マップへのリンクで開きます。iOS 17 以上で動きます。

## 動かし方（Mac の Xcode）

1. `Ekichika.swiftpm` をダブルクリックすると Xcode で開きます（Xcode 15 以降）。
2. 左のナビゲータで「Ekichika」を選び、Signing & Capabilities の **Team** で自分の Apple Developer チームを選びます。
3. `Package.swift` の `bundleIdentifier` を自分のもの（例：`com.あなたの名前.ekichika`）に変えます。
4. iPhone をつないで ▶︎ で実行します。初回は位置情報の許可を求められます。

iPad の Swift Playgrounds（4.4 以降）でも開けて、そのまま実行や App Store Connect へのアップロードができます。

## お店のデータ

- 地図・お店の検索はすべて Apple Maps（MapKit / MKLocalSearch）です。APIキー・サーバー・利用料は不要です。
- カードをタップするか「写真・営業時間」を押すと、Apple のプレイスカード（写真・営業時間・評価など）をアプリ内で表示します（iOS 18 以上。iOS 17 では Apple Maps アプリで開きます）。営業時間などのデータそのものは MapKit から取得できないため、絞り込みには使えません。
- 「Google」ボタンは、店名＋住所で Google マップを開きます（Maps URLs。キー不要・無料）。
- Google Places API のデータは使っていません（Google 以外の地図と組み合わせることが規約で禁止されているため）。

## 正確さのための仕組み

- 駅ごとに「その駅の近くで」検索し、返ってきた結果について、定期区間の中で一番近い駅からの距離をアプリ側で計算し直します。指定した徒歩分数を超える場所は出しません。
- 徒歩分数は直線距離からの目安です（道のりを直線の1.25倍、80m/分として計算）。
- Apple の検索には回数制限があるため、1km以内の駅はまとめて1回で検索します。制限にかかった場合は画面に表示します。

## ファイル構成

- `EkichikaApp.swift` — アプリの入口とタブ
- `SearchScreen.swift` — メイン画面（路線の帯・タグ・地図・カード）
- `Components.swift` — 路線カード、お店カード、リスト、検索、条件
- `SettingsViews.swift` — 定期券区間・保存・設定
- `AppStore.swift` — 状態・検索の取りまとめ・位置情報
- `SearchService.swift` — Apple Maps のスポット検索
- `Models.swift` / `Lines.swift` — データ型と路線データ
- `Resources/stations.json` — 関西125路線・1,650駅（駅データ.jp 由来）

## App Store に出すとき

- `Package.swift` の `appIcon` は仮のアイコンです。Xcode で Asset Catalog を追加して、本番用のアイコンに差し替えてください。
- 位置情報を使う理由の文言は `Package.swift` の `purposeString` にあります。
- 駅データ.jp の利用条件（商用利用・出典表示）を確認してください。
