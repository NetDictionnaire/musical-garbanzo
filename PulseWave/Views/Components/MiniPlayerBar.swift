import SwiftUI

struct MiniPlayerBar: View {
    @Environment(AudioEngineManager.self) private var audio

    var body: some View {
        if let track = audio.currentTrack {
            let accent = Color(hex: track.backgroundColorHex)
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    ArtworkView(track: track, size: 44, cornerRadius: 8)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(track.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(1)

                            if abs(audio.playbackSpeed - 1.0) > 0.01 {
                                Text(String(format: "%.2gx", audio.playbackSpeed))
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(accent, in: Capsule())
                            }
                        }

                        HStack(spacing: 5) {
                            Text(track.artist)
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(1)

                            if audio.mixTrack != nil {
                                Text("· MIX")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(AppTheme.accent)
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    Button {
                        audio.togglePlayPause()
                    } label: {
                        Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)

                    Button {
                        audio.playNext()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(width: 34, height: 36)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)

                // Thin live progress bar at the bottom of the mini-player
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(.white.opacity(0.14))
                        Rectangle()
                            .fill(accent)
                            .frame(width: geo.size.width * CGFloat(audio.progress))
                    }
                }
                .frame(height: 2.5)
            }
            .background(
                ZStack {
                    AppTheme.surfaceElevated
                    accent.opacity(0.20)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.white.opacity(0.09), lineWidth: 0.8)
            )
            .shadow(color: .black.opacity(0.55), radius: 14, x: 0, y: 6)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .onTapGesture {
                HapticManager.tap()
                audio.isPresentingNowPlaying = true
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
