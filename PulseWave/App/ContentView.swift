import SwiftUI

struct ContentView: View {
    @Environment(AudioEngineManager.self) private var audio
    @State private var theme = ThemeManager.shared
    @State private var selectedTab: Int = 0

    var body: some View {
        @Bindable var bindableAudio = audio
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case 0:
                    HomeView(onSwitchToImport: { selectedTab = 2 })
                case 1:
                    LibraryView()
                case 2:
                    ImportView()
                default:
                    MixConsoleView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.backgroundColor.ignoresSafeArea())

            VStack(spacing: 8) {
                if audio.currentTrack != nil {
                    MiniPlayerBar()
                }

                PulseTabBar(selectedTab: $selectedTab)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .preferredColorScheme(theme.colorScheme)
        .tint(theme.accentColor)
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

private struct PulseTabBar: View {
    @Binding var selectedTab: Int
    @State private var theme = ThemeManager.shared

    private struct TabItem {
        let index: Int
        let title: String
        let icon: String
        let activeIcon: String
    }

    private let items: [TabItem] = [
        TabItem(index: 0, title: "Accueil", icon: "house", activeIcon: "house.fill"),
        TabItem(index: 1, title: "Biblio", icon: "music.note.list", activeIcon: "music.note.list"),
        TabItem(index: 2, title: "Importer", icon: "plus.circle", activeIcon: "plus.circle.fill"),
        TabItem(index: 3, title: "Mix & EQ", icon: "slider.vertical.3", activeIcon: "slider.vertical.3")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.index) { item in
                let isSelected = selectedTab == item.index
                Button {
                    if selectedTab != item.index {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                            selectedTab = item.index
                        }
                        HapticManager.tabChanged()
                    }
                } label: {
                    VStack(spacing: 4) {
                        ZStack {
                            if isSelected {
                                Circle()
                                    .fill(theme.buttonPrimaryBg)
                                    .frame(width: 30, height: 30)
                            }
                            Image(systemName: isSelected ? item.activeIcon : item.icon)
                                .font(.system(size: isSelected ? 14 : 18, weight: isSelected ? .bold : .regular))
                                .foregroundStyle(isSelected ? theme.buttonPrimaryFg : theme.textSecondaryColor)
                        }
                        .frame(height: 30)

                        Text(item.title)
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? theme.textPrimaryColor : theme.textSecondaryColor)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 26)
        .background(
            theme.cardColor
                .shadow(color: Color.black.opacity(theme.isDarkBackground ? 0.35 : 0.06), radius: 12, x: 0, y: -4)
        )
        .overlay(alignment: .top) {
            Rectangle()
                .fill(theme.borderColor)
                .frame(height: 0.7)
        }
    }
}
