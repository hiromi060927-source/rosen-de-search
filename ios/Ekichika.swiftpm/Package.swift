// swift-tools-version: 5.9

// えきちか — 沿線駅近ナビ
// Xcode 15以降 / Swift Playgrounds 4.4以降で開けます。

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Ekichika",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "えきちか",
            targets: ["AppModule"],
            bundleIdentifier: "com.example.ekichika", // ← 自分のものに変更
            teamIdentifier: "",                         // ← Xcodeの Signing で設定
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .map),
            accentColor: .presetColor(.teal),
            supportedDeviceFamilies: [
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait
            ],
            capabilities: [
                .locationWhenInUse(purposeString: "現在地から近い順にお店を並べるために使います。")
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: ".",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
