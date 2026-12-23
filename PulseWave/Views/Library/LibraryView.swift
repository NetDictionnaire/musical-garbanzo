import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.addedAt, order: .reverse) private var tracks: [Track]
    @Query(sort: \Playlist.updatedAt, order: .reverse) private var playlists: [Playlist]

    @State private var searchText = ""
    @State private var selectedSegment = 0 // 0: Titres, 1: Playlists, 2: Favoris
    @State private var editingTrack: Track?
    @State private var showCreatePlaylist = false
    @State private var newPlaylistName = ""
    @State private var newPlaylistHex = "#1DB954"

    private var filteredTracks: [Track] {
        let base = selectedSegment == 2 ? tracks.filter { $0.isFavorite } : tracks
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.title.lowercased().contains(q) ||
            $0.artist.lowercased().contains(q) ||
            $0.album.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Picker("Section", selection: $selectedSegment) {
                    Text("Titres (\(tracks.count))").tag(0)
                    Text("Playlists (\(playlists.count))").tag(1)
                    Text("Favoris").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .onChange(of: selectedSegment) { _, _ in
                    HapticManager.selection()
                }

                if selectedSegment == 1 {
                    List {
                        ForEach(playlists) { playlist in
                            NavigationLink {
                                PlaylistDetailView(playlist: playlist)
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(Color(hex: playlist.accentHex).opacity(0.85))
                                            .frame(width: 50, height: 50)
                                        Image(systemName: "music.note.list")
                                            .font(.title3.weight(.bold))
                                            .foregroundStyle(.white)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(playlist.name)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Text("\(playlist.trackIds.count) titre\(playlist.trackIds.count > 1 ? "s" : "")")
                                            .font(.caption)
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .listRowBackground(AppTheme.background)
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                context.delete(playlists[idx])
                            }
                            try? context.save()
                            HapticManager.warning()
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .overlay {
                        if playlists.isEmpty {
                            ContentUnavailableView("Aucune playlist", systemImage: "music.note.list", description: Text("Appuie sur + pour créer ta première playlist."))
                        }
                    }
                } else {
                    List {
                        if !filteredTracks.isEmpty {
                            HStack(spacing: 10) {
                                Button {
                                    if let first = filteredTracks.first {
                                        audio.isShuffleEnabled = false
                                        audio.play(first, contextTracks: filteredTracks)
                                    }
                                } label: {
                                    Label("Lire tout", systemImage: "play.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(AppTheme.accent, in: Capsule())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    if let random = filteredTracks.randomElement() {
                                        audio.isShuffleEnabled = true
                                        audio.play(random, contextTracks: filteredTracks)
                                    }
                                } label: {
                                    Label("Aléatoire", systemImage: "shuffle")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(AppTheme.surfaceElevated, in: Capsule())
                                        .overlay(Capsule().strokeBorder(AppTheme.border, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                            .listRowBackground(AppTheme.background)
                            .listRowSeparator(.hidden)
                        }

                        ForEach(filteredTracks) { track in
                            TrackRowView(
                                track: track,
                                isCurrent: audio.currentTrack?.id == track.id,
                                isPlaying: audio.isPlaying && audio.currentTrack?.id == track.id,
                                onPlay: { audio.play(track, contextTracks: filteredTracks) },
                                onEdit: { editingTrack = track },
                                onMixWith: { audio.loadMixTrack(track, autoPlay: true) },
                                onDelete: { deleteTrack(track) }
                            )
                            .listRowBackground(AppTheme.background)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 110) }
                    .overlay {
                        if filteredTracks.isEmpty {
                            ContentUnavailableView(
                                selectedSegment == 2 ? "Aucun favori" : "Bibliothèque vide",
                                systemImage: selectedSegment == 2 ? "heart" : "music.note",
                                description: Text("Importe des sons depuis l'onglet Importer.")
                            )
                        }
                    }
                }
            }
            .background(AppTheme.background)
            .navigationTitle("Bibliothèque")
            .searchable(text: $searchText, prompt: "Titre, artiste, album...")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticManager.tap()
                        newPlaylistName = ""
                        newPlaylistHex = AppTheme.curatedBackgroundSwatches.randomElement() ?? "#1DB954"
                        showCreatePlaylist = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(AppTheme.accent)
                    }
                }
            }
            .sheet(item: $editingTrack) { track in
                EditTrackSheet(track: track)
            }
            .alert("Nouvelle playlist", isPresented: $showCreatePlaylist) {
                TextField("Nom de la playlist", text: $newPlaylistName)
                Button("Annuler", role: .cancel) {}
                Button("Créer") {
                    let clean = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !clean.isEmpty else { return }
                    let p = Playlist(name: clean, accentHex: newPlaylistHex)
                    context.insert(p)
                    try? context.save()
                    HapticManager.success()
                }
            }
        }
    }

    private func deleteTrack(_ track: Track) {
        if audio.currentTrack?.id == track.id {
            audio.isPlaying = false
            audio.currentTrack = nil
        }
        if audio.mixTrack?.id == track.id {
            audio.stopAndClearMix()
        }
        MediaStorageManager.deleteTrackFiles(track)
        context.delete(track)
        try? context.save()
        HapticManager.warning()
    }
}
