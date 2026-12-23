import SwiftData
import SwiftUI
import UIKit

@main
struct PulseWaveApp: App {
    let modelContainer: ModelContainer
    @State private var audioEngine = AudioEngineManager()

    init() {
        let schema = Schema([
            Track.self,
            Playlist.self,
            CustomEQPreset.self,
            ImportRecord.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            self.modelContainer = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Impossible d'initialiser SwiftData pour PulseWave : \(error.localizedDescription)")
        }
        Self.configureAppearance()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(audioEngine)
                .preferredColorScheme(.dark)
                .tint(AppTheme.accent)
                .onAppear {
                    audioEngine.attachContext(modelContainer.mainContext)
                }
        }
        .modelContainer(modelContainer)
    }

    private static func configureAppearance() {
        let bg = UIColor(red: 10 / 255, green: 10 / 255, blue: 13 / 255, alpha: 1)
        let surface = UIColor(red: 20 / 255, green: 20 / 255, blue: 25 / 255, alpha: 0.96)
        let accent = UIColor(red: 29 / 255, green: 185 / 255, blue: 84 / 255, alpha: 1)
        let muted = UIColor(red: 154 / 255, green: 154 / 255, blue: 168 / 255, alpha: 1)
        let text = UIColor(red: 245 / 255, green: 245 / 255, blue: 247 / 255, alpha: 1)

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = surface
        tab.shadowColor = UIColor(red: 44 / 255, green: 44 / 255, blue: 56 / 255, alpha: 0.6)
        [tab.stackedLayoutAppearance, tab.inlineLayoutAppearance, tab.compactInlineLayoutAppearance].forEach {
            $0.normal.iconColor = muted
            $0.normal.titleTextAttributes = [.foregroundColor: muted]
            $0.selected.iconColor = accent
            $0.selected.titleTextAttributes = [.foregroundColor: accent]
        }
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = bg
        nav.shadowColor = .clear
        nav.titleTextAttributes = [.foregroundColor: text]
        nav.largeTitleTextAttributes = [.foregroundColor: text]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
    }
}
