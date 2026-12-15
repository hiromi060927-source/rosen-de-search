# 路線DEサーチ（えきちか）

定期区間の路線を登録して、帰り道の駅近のお店をまとめて探せる地図アプリ。

- `index.html` … Web版（Apple MapKit JS）。GitHub Pages で公開
- `ios/Ekichika.swiftpm` … iOS版（SwiftUI + MapKit）

## Web版を実データで使う

Apple Developer の Certificates, Identifiers & Profiles → Services → Maps → Tokens で
「MapKit JS」トークン（ドメイン制限：`hiromi060927-source.github.io`）を作り、
ページ右上の設定から貼り付けます。

駅データ：駅データ.jp（open-data-jp-railway-stations）
