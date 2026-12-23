import SwiftUI

struct TrackRowView: View {
    let track: Track
    let isCurrent: Bool
    let isPlaying: Bool
    var indexNumber: Int? = nil
    let onPlay: () -> Void
    let onEdit: () -> Void
    let onMixWith: () -> Void
    let onDelete: (() -> Void)?

    @Environment(AudioEngineManager.self) private var audio
    @State private var theme = ThemeManager.shared

    var body: some View {
        let titleColor = theme.resolvedTitleColor(for: track, onMediaBackground: false)

        HStack(spacing: 12) {
            if let indexNumber {
                // Numbered tracklist style from the reference right screen
                ZStack {
                    if isCurrent {
                        Image(systemName: isPlaying ? "chart.bar.fill" : "pause.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                    } else {
                        Text(String(format: "%02d", indexNumber))
                            .font(.subheadline.monospacedDigit().weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .frame(width: 28, alignment: .center)
            } else {
                ZStack {
                    ArtworkView(track: track, size: 50, cornerRadius: 12)
                    if isCurrent {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.black.opacity(0.42))
                            .frame(width: 50, height: 50)
                        Image(systemName: isPlaying ? "waveform" : "pause.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.subheadline.weight(isCurrent ? .bold : .semibold))
                    .foregroundStyle(isCurrent && track.titleColorHex == nil && theme.globalTitleHex.isEmpty ? AppTheme.accent : titleColor)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Text(track.artist)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)

                    if track.backgroundMode == .gif || track.backgroundMode == .video {
                        Image(systemName: track.backgroundMode.icon)
                            .font(.system(size: 9))
                            .foregroundStyle(Color(hex: track.backgroundColorHex))
                    }

                    Text("· \(track.formattedDuration)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(AppTheme.textSecondary.opacity(0.85))
                }
            }

            Spacer(minLength: 4)

            if track.isFavorite {
                Image(systemName: "heart.fill")
                    .font(.caption)
                    .foregroundStyle(AppTheme.accent)
            }

            Menu {
                Button {
                    audio.playNextInQueue(track)
                } label: {
                    Label("Lire ensuite", systemImage: "text.line.first.and.arrowtriangle.forward")
                }

                Button {
                    audio.addToQueue(track)
                } label: {
                    Label("Ajouter à la file d'attente", systemImage: "text.append")
                }

                Button {
                    onMixWith()
                } label: {
                    Label("Mixer avec ce son (Deck B)", systemImage: "slider.horizontal.2.square.on.square")
                }

                Divider()

                Button {
                    track.isFavorite.toggle()
                    HapticManager.selection()
                } label: {
                    Label(
                        track.isFavorite ? "Retirer des favoris" : "Ajouter aux favoris",
                        systemImage: track.isFavorite ? "heart.slash" : "heart"
                    )
                }

                Button {
                    onEdit()
                } label: {
                    Label("Éditer titre, couleur & fond", systemImage: "pencil")
                }

                if let onDelete {
                    Divider()
                    Button(role: .destructive) {
                        onDelete()
                    } label: {
                        Label("Supprimer", systemImage: "trash")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, isCurrent ? 12 : 4)
        .padding(.vertical, 10)
        .background {
            if isCurrent {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(AppTheme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(AppTheme.border, lineWidth: 1)
                    )
                    .shadow(
                        color: Color.black.opacity(AppTheme.isDark ? 0.3 : 0.07),
                        radius: 10,
                        x: 0,
                        y: 4
                    )
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onPlay()
        }
    }
}
