import SwiftData
import SwiftUI

@main
struct PulseWaveApp: App {
    let modelContainer: ModelContainer
    @State private var audioEngine = AudioEngineManager()
    @State private var theme = ThemeManager.shared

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
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(audioEngine)
                .environment(theme)
                .preferredColorScheme(theme.colorScheme)
                .tint(theme.accentColor)
                .onAppear {
                    audioEngine.attachContext(modelContainer.mainContext)
                }
        }
        .modelContainer(modelContainer)
    }
}
