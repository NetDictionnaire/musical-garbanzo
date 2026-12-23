import SwiftUI

struct ContentView: View {
    @Environment(AudioEngineManager.self) private var audio
    @State private var selectedTab: Int = 0

    var body: some View {
        @Bindable var bindableAudio = audio
        TabView(selection: $selectedTab) {
            HomeView(onSwitchToImport: { selectedTab = 2 })
                .tabItem {
                    Label("Accueil", systemImage: "house.fill")
                }
                .tag(0)

            LibraryView()
                .tabItem {
                    Label("Bibliothèque", systemImage: "books.vertical.fill")
                }
                .tag(1)

            ImportView()
                .tabItem {
                    Label("Importer", systemImage: "plus.circle.fill")
                }
                .tag(2)

            MixConsoleView()
                .tabItem {
                    Label("Mix & EQ", systemImage: "slider.vertical.3")
                }
                .tag(3)
        }
        .onChange(of: selectedTab) { _, _ in
            HapticManager.tabChanged()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if audio.currentTrack != nil {
                MiniPlayerBar()
                    .padding(.bottom, 54)
            }
        }
        .fullScreenCover(isPresented: $bindableAudio.isPresentingNowPlaying) {
            NowPlayingView()
        }
        .alert(
            "Audio",
            isPresented: Binding(
                get: { audio.errorMessage != nil },
                set: { if !$0 { audio.errorMessage = nil } }
            )
        ) {
            Button("OK") { audio.errorMessage = nil }
        } message: {
            Text(audio.errorMessage ?? "")
        }
    }
}
