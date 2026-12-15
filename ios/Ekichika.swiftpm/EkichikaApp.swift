import SwiftUI

@main
struct EkichikaApp: App {
    @State private var store = AppStore()
    @State private var location = LocationProvider()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(location)
                .tint(Theme.teal)
        }
    }
}

enum Theme {
    static let teal = Color(hex: "0E9F8E")
    static let tealSoft = Color(hex: "0E9F8E").opacity(0.12)
    static let blue = Color(hex: "2F6FD6")
    static let orange = Color(hex: "FF6A2B")
    static let ok = Color(hex: "0F7D43")
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(LocationProvider.self) private var location
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            SearchScreen()
                .tabItem { Label("沿線検索", systemImage: "magnifyingglass") }
                .tag(0)
            NavigationStack { LineSettingsView() }
                .tabItem { Label("定期券区間", systemImage: "ticket") }
                .tag(1)
            NavigationStack { SavedView() }
                .tabItem { Label("保存", systemImage: "bookmark") }
                .tag(2)
            NavigationStack { SettingsView() }
                .tabItem { Label("設定", systemImage: "gearshape") }
                .tag(3)
        }
        .onChange(of: store.prefs) { store.save() }
        .task { location.request() }
    }
}

extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.replacingOccurrences(of: "#", with: "")).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255)
    }
}
