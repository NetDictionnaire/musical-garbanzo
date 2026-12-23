import SwiftUI

struct TrackRowView: View {
    let track: Track
    let isCurrent: Bool
    let isPlaying: Bool
    let onPlay: () -> Void
    let onEdit: () -> Void
    let onMixWith: () -> Void
    let onDelete: (() -> Void)?

    @Environment(AudioEngineManager.self) private var audio

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                ArtworkView(track: track, size: 50, cornerRadius: 9)
                if isCurrent {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(.black.opacity(0.42))
                        .frame(width: 50, height: 50)
                    Image(systemName: isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.accent)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isCurrent ? AppTheme.accent : AppTheme.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 6) {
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
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(AppTheme.textSecondary.opacity(0.8))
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
                    Label("Éditer titre, image & fond", systemImage: "pencil")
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
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture {
            onPlay()
        }
    }
}
