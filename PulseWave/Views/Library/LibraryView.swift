import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.addedAt, order: .reverse) private var tracks: [Track]
    @Query(sort: \Playlist.updatedAt, order: .reverse) private var playlists: [Playlist]

    @State private var searchText = ""
    @State private var selectedSegment = 0 // 0: Titres, 1: Playlists, 2: Favoris
    @State private var selectedTagFilter: String?
    @State private var editingTrack: Track?
    @State private var editingPlaylist: Playlist?
    @State private var showCreatePlaylist = false
    @State private var showThemePicker = false
    @State private var newPlaylistName = ""
    @State private var newPlaylistHex = "#151822"

    private var availableTags: [String] {
        var counts: [String: Int] = [:]
        for t in tracks {
            for tag in t.tags { counts[tag, default: 0] += 1 }
        }
        return counts.sorted { $0.value > $1.value }.map { $0.key }
    }

    private var filteredTracks: [Track] {
        var base = selectedSegment == 2 ? tracks.filter { $0.isFavorite } : tracks
        if let tag = selectedTagFilter {
            base = base.filter { $0.tags.contains { $0.lowercased() == tag.lowercased() } }
        }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.title.lowercased().contains(q) ||
            $0.artist.lowercased().contains(q) ||
            $0.album.lowercased().contains(q) ||
            $0.tags.contains { $0.lowercased().contains(q) }
        }
    }

    private var mostPlayedTracks: [Track] {
        tracks.filter { $0.playCount > 0 }
            .sorted { $0.playCount > $1.playCount }
    }

    private var slowedModTracks: [Track] {
        tracks.filter {
            abs($0.preferredSpeed - 1.0) > 0.01 ||
            $0.hasCustomAudioProfile ||
            $0.tags.contains { $0.lowercased() == "slowed" }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    segmentPill("Titres (\(tracks.count))", tag: 0)
                    segmentPill("Playlists (\(playlists.count))", tag: 1)
                    segmentPill("Favoris", tag: 2)
                }
                .padding(.horizontal, 18)

                if selectedSegment == 1 {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            // Smart Playlists shelf
                            VStack(alignment: .leading, spacing: 10) {
                                Text("PLAYLISTS INTELLIGENTES")
                                    .font(.caption.weight(.bold))
                                    .tracking(0.8)
                                    .foregroundStyle(AppTheme.textSecondary)

                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                                    NavigationLink {
                                        SmartPlaylistView(
                                            title: "Plus écoutés",
                                            subtitle: "Tes sons en boucle",
                                            icon: "flame.fill",
                                            accentHex: "#F97316",
                                            tracks: mostPlayedTracks
                                        )
                                    } label: {
                                        smartCard("Plus écoutés", count: mostPlayedTracks.count, icon: "flame.fill", hex: "#F97316")
                                    }
                                    .buttonStyle(.plain)

                                    NavigationLink {
                                        SmartPlaylistView(
                                            title: "Slowed & Mods",
                                            subtitle: "Profils & vitesses custom",
                                            icon: "speedometer",
                                            accentHex: "#8B5CF6",
                                            tracks: slowedModTracks
                                        )
                                    } label: {
                                        smartCard("Slowed & Mods", count: slowedModTracks.count, icon: "speedometer", hex: "#8B5CF6")
                                    }
                                    .buttonStyle(.plain)

                                    NavigationLink {
                                        SmartPlaylistView(
                                            title: "Ajouts récents",
                                            subtitle: "Derniers imports",
                                            icon: "clock.fill",
                                            accentHex: "#0EA5E9",
                                            tracks: Array(tracks.prefix(20))
                                        )
                                    } label: {
                                        smartCard("Ajouts récents", count: min(20, tracks.count), icon: "clock.fill", hex: "#0EA5E9")
                                    }
                                    .buttonStyle(.plain)

                                    NavigationLink {
                                        SmartPlaylistView(
                                            title: "Favoris",
                                            subtitle: "Tes coups de cœur",
                                            icon: "heart.fill",
                                            accentHex: "#EC4899",
                                            tracks: tracks.filter { $0.isFavorite }
                                        )
                                    } label: {
                                        smartCard("Favoris", count: tracks.filter { $0.isFavorite }.count, icon: "heart.fill", hex: "#EC4899")
                                    }
                                    .buttonStyle(.plain)
                                }

                                // Auto-generated mood/tag smart playlists
                                if !availableTags.isEmpty {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 8) {
                                            ForEach(availableTags, id: \.self) { tag in
                                                let matching = tracks.filter { $0.tags.contains { $0.lowercased() == tag.lowercased() } }
                                                let moodHex = PresetMoodTag.allCases.first { $0.rawValue.lowercased() == tag.lowercased() }?.hex ?? "#1DB954"
                                                NavigationLink {
                                                    SmartPlaylistView(
                                                        title: "#\(tag)",
                                                        subtitle: "Ambiance",
                                                        icon: "tag.fill",
                                                        accentHex: moodHex,
                                                        tracks: matching
                                                    )
                                                } label: {
                                                    HStack(spacing: 5) {
                                                        Text("#\(tag)")
                                                            .font(.caption.weight(.bold))
                                                        Text("· \(matching.count)")
                                                            .font(.caption2.monospacedDigit())
                                                            .opacity(0.75)
                                                    }
                                                    .foregroundStyle(.white)
                                                    .padding(.horizontal, 12)
                                                    .padding(.vertical, 8)
                                                    .background(Color(hex: moodHex), in: Capsule())
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                    }
                                }
                            }

                            // User playlists
                            VStack(alignment: .leading, spacing: 10) {
                                Text("MES PLAYLISTS")
                                    .font(.caption.weight(.bold))
                                    .tracking(0.8)
                                    .foregroundStyle(AppTheme.textSecondary)

                                if playlists.isEmpty {
                                    ContentUnavailableView("Aucune playlist", systemImage: "music.note.list", description: Text("Appuie sur + pour créer ta première playlist."))
                                        .padding(.top, 20)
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
                                                    PulseWaveBackupManager.scheduleAutoBackup(context: context)
                                                    HapticManager.warning()
                                                } label: {
                                                    Label("Supprimer la playlist", systemImage: "trash")
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 28)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            // Tag filter pills when tags exist
                            if !availableTags.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 7) {
                                        filterChip("Tous", active: selectedTagFilter == nil) {
                                            selectedTagFilter = nil
                                        }
                                        ForEach(availableTags, id: \.self) { tag in
                                            filterChip("#\(tag)", active: selectedTagFilter?.lowercased() == tag.lowercased()) {
                                                selectedTagFilter = (selectedTagFilter?.lowercased() == tag.lowercased()) ? nil : tag
                                            }
                                        }
                                    }
                                }
                            }

                            if !filteredTracks.isEmpty {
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
                                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(AppTheme.border, lineWidth: 0.8))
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
            .searchable(text: $searchText, prompt: "Titre, artiste, album, #tag...")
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
                    PulseWaveBackupManager.scheduleAutoBackup(context: context)
                    HapticManager.success()
                }
            }
        }
    }

    private func smartCard(_ title: String, count: Int, icon: String, hex: String) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(hex: hex))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text("\(count) titre\(count > 1 ? "s" : "")")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .pulseCard(elevated: true, padding: 10)
    }

    private func filterChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            HapticManager.selection()
        } label: {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(active ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(active ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated, in: Capsule())
        }
        .buttonStyle(.plain)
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
        PulseWaveBackupManager.scheduleAutoBackup(context: context)
        HapticManager.warning()
    }
}
