# 路線DEサーチ（えきちか）

定期区間の路線を登録して、帰り道の駅近のお店をまとめて探せる地図アプリ。

- `index.html` … Web版（Apple MapKit JS）。GitHub Pages で公開
- `ios/Ekichika.swiftpm` … iOS版（SwiftUI + MapKit）

## Web版を実データで使う

Apple Developer の Certificates, Identifiers & Profiles → Services → Maps → Tokens で
「MapKit JS」トークン（ドメイン制限：`hiromi060927-source.github.io`）を作り、
ページ右上の設定から貼り付けます。

駅データ：駅データ.jp（open-data-jp-railway-stations）

## 公開・収益化の手順（運営者向け）

コードの準備はできています。下の値を `tools/build.py` が読むテンプレートの `MONEY`（index.html 内）に入れて再ビルドすると、その機能が動きます。空のままなら何も表示されません。

| やること | どこに入れる | メモ |
|---|---|---|
| ホットペッパーの中継 | `worker/hotpepper-proxy.js` を Cloudflare Workers に置き、URL を設定→開発者向けの設定 | 営業時間・予算・Wi-Fi が出るようになる |
| Plus（480円買い切り） | `MONEY.plusUrl` に Stripe Payment Link | 決済後の戻り先を `https://hiromi060927-source.github.io/rosen-de-search/?plus=コード` に。コードはリポジトリに置かない（ハッシュだけ入っている） |
| 特商法の表記 | `tokushoho.html` の【】を埋める | Plus を売る前に必須 |
| 広告 | `MONEY.adClient` / `MONEY.adSlot` | AdSense は独自ドメインが必要。Plus の人には出ない |
| PR枠（お店の掲載） | `sponsors.json`（例：`sponsors.example.json`） | 検索に合い、区間の駅の徒歩圏にある店を一覧の先頭に「PR」付きで1件 |

ホットペッパーのデータを使ったまま広告・有料機能で収益を得る場合は、事前にリクルートの書面の承諾を得てください（Webサービス利用規約）。
