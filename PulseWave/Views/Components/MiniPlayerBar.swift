import SwiftData
import SwiftUI

struct MiniPlayerBar: View {
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @State private var theme = ThemeManager.shared

    var body: some View {
        if let track = audio.currentTrack {
            let accent = Color(hex: track.backgroundColorHex)
            let bg = theme.miniPlayerBackground
            let titleColor: Color = {
                if let hex = track.titleColorHex?.trimmingCharacters(in: .whitespacesAndNewlines), hex.count >= 6 {
                    let custom = Color(hex: hex)
                    return abs(custom.luminance - bg.luminance) > 0.25 ? custom : theme.miniPlayerPrimaryText
                }
                return theme.miniPlayerPrimaryText
            }()

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    ArtworkView(track: track, size: 52, cornerRadius: 12)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(track.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(titleColor)
                                .lineLimit(1)

                            if abs(audio.playbackSpeed - 1.0) > 0.01 {
                                Text(String(format: "%.2gx", audio.playbackSpeed))
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(theme.miniPlayerButtonFg)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(theme.miniPlayerButtonBg.opacity(0.92), in: Capsule())
                            }
                        }

                        HStack(spacing: 5) {
                            Text(track.artist)
                                .font(.caption)
                                .foregroundStyle(theme.miniPlayerSecondaryText)
                                .lineLimit(1)

                            if audio.mixTrack != nil {
                                Text("· MIX")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(accent)
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    Button {
                        track.isFavorite.toggle()
                        try? context.save()
                        PulseWaveBackupManager.scheduleAutoBackup(context: context)
                        HapticManager.selection()
                    } label: {
                        Image(systemName: track.isFavorite ? "heart.fill" : "heart")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(track.isFavorite ? accent : theme.miniPlayerPrimaryText.opacity(0.85))
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)

                    Button {
                        audio.togglePlayPause()
                    } label: {
                        Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(theme.miniPlayerButtonFg)
                            .frame(width: 38, height: 38)
                            .background(
                                theme.miniPlayerButtonBg,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)

                // Hairline live progress indicator
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(Color.white.opacity(0.14))
                        Rectangle()
                            .fill(theme.isDarkBackground ? theme.accentColor : Color.white.opacity(0.9))
                            .frame(width: geo.size.width * CGFloat(audio.progress))
                    }
                }
                .frame(height: 2.5)
            }
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.white.opacity(theme.isDarkBackground ? 0.12 : 0.06), lineWidth: 0.8)
            )
            .shadow(color: Color.black.opacity(theme.isDarkBackground ? 0.45 : 0.18), radius: 16, x: 0, y: 7)
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
            .onTapGesture {
                HapticManager.tap()
                audio.isPresentingNowPlaying = true
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
