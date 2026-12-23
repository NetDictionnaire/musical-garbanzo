import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AudioEngineManager.self) private var audio
    @State private var theme = ThemeManager.shared
    @State private var selectedTab: Int = 0

    // Automatic clipboard link detection on app open
    @State private var detectedClipboardURL: String?
    @State private var lastDismissedClipboardURL: String?
    @State private var pendingImportURL: String?

    var body: some View {
        @Bindable var bindableAudio = audio
        VStack(spacing: 0) {
            if let clipURL = detectedClipboardURL {
                let source = ImportSource.detect(from: clipURL)
                HStack(spacing: 10) {
                    Image(systemName: source.icon)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color(hex: source.accentHex))
                        .frame(width: 30, height: 30)
                        .background(Color(hex: source.accentHex).opacity(0.16), in: Circle())

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Lien \(source.rawValue) détecté")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(clipURL)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Button("Importer") {
                        pendingImportURL = clipURL
                        lastDismissedClipboardURL = clipURL
                        detectedClipboardURL = nil
                        selectedTab = 2
                        HapticManager.selection()
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.buttonPrimaryFg)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(AppTheme.buttonPrimaryBg, in: Capsule())
                    .buttonStyle(.plain)

                    Button {
                        lastDismissedClipboardURL = clipURL
                        withAnimation { detectedClipboardURL = nil }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(AppTheme.card)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(AppTheme.border).frame(height: 0.7)
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            Group {
                switch selectedTab {
                case 0:
                    HomeView(onSwitchToImport: { selectedTab = 2 })
                case 1:
                    LibraryView()
                case 2:
                    ImportView(autoImportURL: $pendingImportURL)
                default:
                    MixConsoleView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            // Solid docked bottom chrome (zero page content bleeding behind or below!)
            VStack(spacing: 0) {
                if audio.currentTrack != nil {
                    MiniPlayerBar()
                        .padding(.top, 8)
                        .padding(.bottom, 6)
                }

                PulseTabBar(selectedTab: $selectedTab)
            }
            .background(
                theme.cardColor
                    .shadow(color: Color.black.opacity(theme.isDarkBackground ? 0.35 : 0.06), radius: 10, x: 0, y: -3)
                    .ignoresSafeArea(edges: .bottom)
            )
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(theme.borderColor)
                    .frame(height: 0.7)
            }
        }
        .background(theme.backgroundColor.ignoresSafeArea())
        .preferredColorScheme(theme.colorScheme)
        .tint(theme.accentColor)
        .onAppear { checkClipboardForSupportedLink() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { checkClipboardForSupportedLink() }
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

    private func checkClipboardForSupportedLink() {
        guard PlayerSettings.shared.clipboardDetectionEnabled else { return }
        guard UIPasteboard.general.hasURLs || UIPasteboard.general.hasStrings else { return }
        guard let raw = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              raw.lowercased().hasPrefix("http") else { return }
        guard raw != lastDismissedClipboardURL else { return }

        let lower = raw.lowercased()
        let isSupported = lower.contains("tiktok.com")
            || lower.contains("instagram.com")
            || lower.contains("instagr.am")
            || lower.contains("youtube.com")
            || lower.contains("youtu.be")
            || lower.hasSuffix(".mp3")
            || lower.hasSuffix(".m4a")
            || lower.hasSuffix(".wav")
            || lower.hasSuffix(".mp4")

        if isSupported {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                detectedClipboardURL = raw
            }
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
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                            selectedTab = item.index
                        }
                        HapticManager.tabChanged()
                    }
                } label: {
                    VStack(spacing: 3) {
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
        .padding(.top, 7)
        .padding(.bottom, 6)
    }
}
