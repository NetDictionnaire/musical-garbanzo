import SwiftData
import SwiftUI

@main
struct PulseWaveApp: App {
    let modelContainer: ModelContainer
    private let schema: Schema
    @Environment(\.scenePhase) private var scenePhase
    @State private var audioEngine = AudioEngineManager()
    @State private var theme = ThemeManager.shared
    @State private var didBootstrap = false

    init() {
        let appSchema = Schema([
            Track.self,
            Playlist.self,
            CustomEQPreset.self,
            ImportRecord.self
        ])
        self.schema = appSchema
        self.modelContainer = PulseWaveBackupManager.makeModelContainer(schema: appSchema)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(audioEngine)
                .environment(theme)
                .preferredColorScheme(theme.colorScheme)
                .tint(theme.accentColor)
                .onAppear {
                    bootstrapIfNeeded()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .inactive || newPhase == .background {
                        let context = modelContainer.mainContext
                        try? context.save()
                        PulseWaveBackupManager.saveAutoBackup(context: context, forceDailyCheck: true)
                    }
                }
        }
        .modelContainer(modelContainer)
    }

    @MainActor
    private func bootstrapIfNeeded() {
        guard !didBootstrap else { return }
        didBootstrap = true

        let context = modelContainer.mainContext
        audioEngine.attachContext(context)
        PulseWaveBackupManager.bootstrapRecoveryIfNeeded(schema: schema, context: context)
        if PulseWaveBackupManager.isDatabaseEmptyOfUserData(context: context) {
            Task { @MainActor in
                _ = await PulseWaveBackupManager.recoverOrphanedAudioFiles(context: context)
            }
        }
    }
}
