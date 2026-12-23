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
    @State private var editingPlaylist: Playlist?
    @State private var showCreatePlaylist = false
    @State private var showThemePicker = false
    @State private var newPlaylistName = ""
    @State private var newPlaylistHex = "#151822"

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
            VStack(spacing: 12) {
                // Clean pill segment switcher matching reference aesthetic
                HStack(spacing: 8) {
                    segmentPill("Titres (\(tracks.count))", tag: 0)
                    segmentPill("Playlists (\(playlists.count))", tag: 1)
                    segmentPill("Favoris", tag: 2)
                }
                .padding(.horizontal, 18)

                if selectedSegment == 1 {
                    ScrollView {
                        if playlists.isEmpty {
                            ContentUnavailableView("Aucune playlist", systemImage: "music.note.list", description: Text("Appuie sur + pour créer ta première playlist."))
                                .padding(.top, 48)
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(playlists) { playlist in
                                    NavigationLink {
                                        PlaylistDetailView(playlist: playlist)
                                    } label: {
                                        HStack(spacing: 14) {
                                            PlaylistCoverView(playlist: playlist, size: 56, cornerRadius: 16)
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(playlist.name)
                                                    .font(.subheadline.weight(.bold))
                                                    .foregroundStyle(AppTheme.textPrimary)
                                                Text("\(playlist.trackIds.count) titre\(playlist.trackIds.count > 1 ? "s" : "")")
                                                    .font(.caption)
                                                    .foregroundStyle(AppTheme.textSecondary)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(AppTheme.textSecondary)
                                        }
                                        .pulseCard(elevated: true, padding: 10)
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button {
                                            editingPlaylist = playlist
                                        } label: {
                                            Label("Éditer nom, image & couleur", systemImage: "pencil")
                                        }
                                        Button(role: .destructive) {
                                            if let cover = playlist.coverURL {
                                                try? FileManager.default.removeItem(at: cover)
                                            }
                                            context.delete(playlist)
                                            try? context.save()
                                            HapticManager.warning()
                                        } label: {
                                            Label("Supprimer la playlist", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.bottom, 28)
                        }
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            if !filteredTracks.isEmpty {
                                // Play & Shuffle dual pill bar matching right reference screen
                                HStack(spacing: 12) {
                                    Button {
                                        if let first = filteredTracks.first {
                                            audio.isShuffleEnabled = false
                                            audio.play(first, contextTracks: filteredTracks)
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

                                    Button {
                                        if let random = filteredTracks.randomElement() {
                                            audio.isShuffleEnabled = true
                                            audio.play(random, contextTracks: filteredTracks)
                                        }
                                    } label: {
                                        Label("Shuffle", systemImage: "shuffle")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 44)
                                            .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .strokeBorder(AppTheme.border, lineWidth: 0.8)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            if filteredTracks.isEmpty {
                                ContentUnavailableView(
                                    selectedSegment == 2 ? "Aucun favori" : "Bibliothèque vide",
                                    systemImage: selectedSegment == 2 ? "heart" : "music.note",
                                    description: Text("Importe des sons depuis l'onglet Importer.")
                                )
                                .padding(.top, 42)
                            } else {
                                LazyVStack(spacing: 4) {
                                    ForEach(Array(filteredTracks.enumerated()), id: \.element.id) { idx, track in
                                        TrackRowView(
                                            track: track,
                                            isCurrent: audio.currentTrack?.id == track.id,
                                            isPlaying: audio.isPlaying && audio.currentTrack?.id == track.id,
                                            indexNumber: idx + 1,
                                            onPlay: { audio.play(track, contextTracks: filteredTracks) },
                                            onEdit: { editingTrack = track },
                                            onMixWith: { audio.loadMixTrack(track, autoPlay: true) },
                                            onDelete: { deleteTrack(track) }
                                        )
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 28)
                    }
                }
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Bibliothèque")
            .searchable(text: $searchText, prompt: "Titre, artiste, album...")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        HapticManager.tap()
                        showThemePicker = true
                    } label: {
                        Image(systemName: "paintpalette.fill")
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    Button {
                        HapticManager.tap()
                        newPlaylistName = ""
                        newPlaylistHex = AppTheme.curatedBackgroundSwatches.randomElement() ?? "#151822"
                        showCreatePlaylist = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
            }
            .sheet(isPresented: $showThemePicker) {
                ThemePickerSheet()
            }
            .sheet(item: $editingTrack) { track in
                EditTrackSheet(track: track)
            }
            .sheet(item: $editingPlaylist) { playlist in
                EditPlaylistSheet(playlist: playlist)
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

    private func segmentPill(_ title: String, tag: Int) -> some View {
        let active = selectedSegment == tag
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedSegment = tag
            }
            HapticManager.selection()
        } label: {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(active ? AppTheme.buttonPrimaryFg : AppTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(active ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated, in: Capsule())
        }
        .buttonStyle(.plain)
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
