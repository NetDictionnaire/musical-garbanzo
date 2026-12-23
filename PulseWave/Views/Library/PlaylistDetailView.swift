import SwiftData
import SwiftUI

struct PlaylistDetailView: View {
    @Bindable var playlist: Playlist
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.addedAt, order: .reverse) private var allTracks: [Track]

    @State private var showAddTracks = false
    @State private var editingTrack: Track?

    private var tracks: [Track] {
        playlist.orderedTracks(from: allTracks)
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(LinearGradient(
                                    colors: [Color(hex: playlist.accentHex), Color(hex: playlist.accentHex).opacity(0.45)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                                .frame(width: 72, height: 72)
                            Image(systemName: "music.note.list")
                                .font(.title.weight(.bold))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(playlist.name)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("\(tracks.count) titre\(tracks.count > 1 ? "s" : "")")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            if let first = tracks.first {
                                audio.isShuffleEnabled = false
                                audio.play(first, contextTracks: tracks)
                            }
                        } label: {
                            Label("Lire", systemImage: "play.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(AppTheme.accent, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(tracks.isEmpty)

                        Button {
                            if let rnd = tracks.randomElement() {
                                audio.isShuffleEnabled = true
                                audio.play(rnd, contextTracks: tracks)
                            }
                        } label: {
                            Label("Aléatoire", systemImage: "shuffle")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(AppTheme.surfaceElevated, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(tracks.isEmpty)
                    }
                }
                .listRowBackground(AppTheme.background)
                .listRowSeparator(.hidden)
            }

            Section {
                ForEach(tracks) { track in
                    TrackRowView(
                        track: track,
                        isCurrent: audio.currentTrack?.id == track.id,
                        isPlaying: audio.isPlaying && audio.currentTrack?.id == track.id,
                        onPlay: { audio.play(track, contextTracks: tracks) },
                        onEdit: { editingTrack = track },
                        onMixWith: { audio.loadMixTrack(track, autoPlay: true) },
                        onDelete: nil
                    )
                    .listRowBackground(AppTheme.background)
                }
                .onDelete { offsets in
                    playlist.trackIds.remove(atOffsets: offsets)
                    playlist.updatedAt = .now
                    try? context.save()
                    HapticManager.warning()
                }
                .onMove { source, dest in
                    playlist.trackIds.move(fromOffsets: source, toOffset: dest)
                    playlist.updatedAt = .now
                    try? context.save()
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(AppTheme.background)
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                EditButton()
                    .foregroundStyle(AppTheme.textSecondary)
                Button {
                    HapticManager.tap()
                    showAddTracks = true
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
        .sheet(isPresented: $showAddTracks) {
            TrackPickerSheet(
                title: "Ajouter à \(playlist.name)",
                tracks: allTracks.filter { !playlist.trackIds.contains($0.id.uuidString) }
            ) { selected in
                playlist.trackIds.append(selected.id.uuidString)
                playlist.updatedAt = .now
                try? context.save()
                HapticManager.success()
            }
        }
        .sheet(item: $editingTrack) { track in
            EditTrackSheet(track: track)
        }
    }
}
