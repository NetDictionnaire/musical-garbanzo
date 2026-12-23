import SwiftUI

struct SmartPlaylistView: View {
    let title: String
    let subtitle: String
    let icon: String
    let accentHex: String
    let tracks: [Track]

    @Environment(AudioEngineManager.self) private var audio
    @State private var editingTrack: Track?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: accentHex), Color(hex: accentHex).opacity(0.45)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 96, height: 96)
                        Image(systemName: icon)
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("PLAYLIST INTELLIGENTE")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)
                        Text(title)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("\(subtitle) · \(tracks.count) titre\(tracks.count > 1 ? "s" : "")")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    Spacer()
                }

                HStack(spacing: 12) {
                    Button {
                        if let first = tracks.first {
                            audio.isShuffleEnabled = false
                            audio.play(first, contextTracks: tracks)
                        }
                    } label: {
                        Label("Play", systemImage: "play.circle")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.buttonPrimaryFg)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(tracks.isEmpty)

                    Button {
                        if let rnd = tracks.randomElement() {
                            audio.isShuffleEnabled = true
                            audio.play(rnd, contextTracks: tracks)
                        }
                    } label: {
                        Label("Shuffle", systemImage: "shuffle")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(AppTheme.border, lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .disabled(tracks.isEmpty)
                }

                if tracks.isEmpty {
                    ContentUnavailableView("Aucun son", systemImage: icon, description: Text("Aucun titre ne correspond à cette liste pour l'instant."))
                        .padding(.top, 24)
                } else {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(tracks.enumerated()), id: \.element.id) { idx, track in
                            TrackRowView(
                                track: track,
                                isCurrent: audio.currentTrack?.id == track.id,
                                isPlaying: audio.isPlaying && audio.currentTrack?.id == track.id,
                                indexNumber: idx + 1,
                                onPlay: { audio.play(track, contextTracks: tracks) },
                                onEdit: { editingTrack = track },
                                onMixWith: { audio.loadMixTrack(track, autoPlay: true) },
                                onDelete: nil
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingTrack) { track in
            EditTrackSheet(track: track)
        }
    }
}
