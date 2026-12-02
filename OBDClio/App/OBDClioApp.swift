import SwiftUI

@main
@MainActor
struct OBDClioApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var manager: OBDManager

    init() {
        let appSettings = AppSettings()
        _settings = StateObject(wrappedValue: appSettings)
        _manager = StateObject(wrappedValue: OBDManager(settings: appSettings))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(settings)
                .environmentObject(manager)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}

enum Theme {
    static let accent = Color(red: 1.0, green: 0.74, blue: 0.05)
    static let card = Color(white: 0.11)
    static let cardHighlight = Color(white: 0.16)
    static let background = Color.black
}

struct ContentView: View {
    @EnvironmentObject private var manager: OBDManager
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            DashboardView()
                .tabItem { Label("Tableau", systemImage: "speedometer") }
                .tag(0)
            AllDataView()
                .tabItem { Label("Données", systemImage: "list.bullet.rectangle") }
                .tag(1)
            DTCView()
                .tabItem { Label("Défauts", systemImage: "exclamationmark.triangle") }
                .tag(2)
            SessionsView()
                .tabItem { Label("Trajets", systemImage: "map") }
                .tag(3)
            MoreView()
                .tabItem { Label("Plus", systemImage: "ellipsis.circle") }
                .tag(4)
        }
        .onAppear {
            manager.autoConnectIfNeeded()
        }
        .onChange(of: tab) { newValue in
            manager.allDataVisible = newValue == 1
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { manager.applyIdleTimer() }
        }
        .alert("Information", isPresented: Binding(
            get: { manager.lastError != nil },
            set: { if !$0 { manager.lastError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(manager.lastError ?? "")
        }
    }
}
