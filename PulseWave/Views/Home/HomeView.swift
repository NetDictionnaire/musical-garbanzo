import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.addedAt, order: .reverse) private var tracks: [Track]
    @Query(sort: \Playlist.updatedAt, order: .reverse) private var playlists: [Playlist]

    var onSwitchToImport: () -> Void = {}

    @State private var showSettings = false
    @State private var editingTrack: Track?

    private var recentlyPlayed: [Track] {
        tracks.filter { $0.lastPlayedAt != nil }
            .sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
            .prefix(6)
            .map { $0 }
    }

    private var favorites: [Track] {
        tracks.filter { $0.isFavorite }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Quick speed pills header (instant gym/car/chill switch!)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(SpeedPreset.allCases) { preset in
                                let active = abs(audio.playbackSpeed - preset.rawValue) < 0.01
                                Button {
                                    audio.applySpeedAndPitch(speed: preset.rawValue)
                                    HapticManager.selection()
                                } label: {
                                    Text(preset.label)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(active ? .black : AppTheme.textPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(active ? AppTheme.accent : AppTheme.surfaceElevated, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Active EQ badge
                    HStack(spacing: 8) {
                        Image(systemName: audio.activeEQPreset.icon)
                            .foregroundStyle(Color(hex: audio.activeEQPreset.accentHex))
                        Text("EQ : \(audio.activeCustomPresetName ?? audio.activeEQPreset.rawValue)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        if audio.reverbMix > 0 {
                            Text("· Reverb \(Int(audio.reverbMix))%")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                        Text("\(tracks.count) titre\(tracks.count > 1 ? "s" : "")")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .pulseCard(padding: 11)

                    if tracks.isEmpty {
                        emptyLibraryHero
                    } else {
                        // Spotify-style 2-column quick grid (recent or latest)
                        let gridItems = recentlyPlayed.isEmpty ? Array(tracks.prefix(6)) : recentlyPlayed
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(gridItems) { track in
                                Button {
                                    audio.play(track, contextTracks: tracks)
                                } label: {
                                    HStack(spacing: 10) {
                                        ArtworkView(track: track, size: 50, cornerRadius: 6)
                                        Text(track.title)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(audio.currentTrack?.id == track.id ? AppTheme.accent : AppTheme.textPrimary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                        Spacer(minLength: 2)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(AppTheme.border.opacity(0.6), lineWidth: 0.7)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        // Playlists shelf
                        if !playlists.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Tes playlists")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(AppTheme.textPrimary)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(playlists) { playlist in
                                            NavigationLink {
                                                PlaylistDetailView(playlist: playlist)
                                            } label: {
                                                VStack(alignment: .leading, spacing: 6) {
                                                    ZStack {
                                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                            .fill(LinearGradient(
                                                                colors: [Color(hex: playlist.accentHex), Color(hex: playlist.accentHex).opacity(0.4)],
                                                                startPoint: .topLeading,
                                                                endPoint: .bottomTrailing
                                                            ))
                                                            .frame(width: 126, height: 126)
                                                        Image(systemName: "music.note.list")
                                                            .font(.largeTitle.weight(.bold))
                                                            .foregroundStyle(.white.opacity(0.9))
                                                    }
                                                    Text(playlist.name)
                                                        .font(.subheadline.weight(.bold))
                                                        .foregroundStyle(AppTheme.textPrimary)
                                                        .lineLimit(1)
                                                    Text("\(playlist.trackIds.count) titres")
                                                        .font(.caption2)
                                                        .foregroundStyle(AppTheme.textSecondary)
                                                }
                                                .frame(width: 126, alignment: .leading)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }

                        // Favorites shelf
                        if !favorites.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Titres likés")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(AppTheme.textPrimary)

                                ForEach(favorites.prefix(5)) { track in
                                    TrackRowView(
                                        track: track,
                                        isCurrent: audio.currentTrack?.id == track.id,
                                        isPlaying: audio.isPlaying && audio.currentTrack?.id == track.id,
                                        onPlay: { audio.play(track, contextTracks: favorites) },
                                        onEdit: { editingTrack = track },
                                        onMixWith: { audio.loadMixTrack(track, autoPlay: true) },
                                        onDelete: nil
                                    )
                                }
                            }
                        }

                        // Latest imports
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Ajoutés récemment")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)

                            ForEach(tracks.prefix(8)) { track in
                                TrackRowView(
                                    track: track,
                                    isCurrent: audio.currentTrack?.id == track.id,
                                    isPlaying: audio.isPlaying && audio.currentTrack?.id == track.id,
                                    onPlay: { audio.play(track, contextTracks: tracks) },
                                    onEdit: { editingTrack = track },
                                    onMixWith: { audio.loadMixTrack(track, autoPlay: true) },
                                    onDelete: { deleteTrack(track) }
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 125)
            }
            .background(AppTheme.background)
            .navigationTitle("PulseWave")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticManager.tap()
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(item: $editingTrack) { track in
                EditTrackSheet(track: track)
            }
        }
    }

    private var emptyLibraryHero: some View {
        VStack(spacing: 14) {
            Image(systemName: "waveform.circle.fill")
                .font(.system(size: 62))
                .foregroundStyle(AppTheme.accent)
            Text("Bienvenue sur PulseWave")
                .font(.title2.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
            Text("Importe tes musiques depuis Fichiers, Photos ou en collant un lien TikTok, Instagram, YouTube ou YouTube Shorts.")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
            Button {
                HapticManager.tap()
                onSwitchToImport()
            } label: {
                Label("Importer mon premier son", systemImage: "plus.circle.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 13)
                    .background(AppTheme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .pulseCard(elevated: true)
    }

    private func deleteTrack(_ track: Track) {
        if audio.currentTrack?.id == track.id {
            audio.isPlaying = false
            audio.currentTrack = nil
        }
        MediaStorageManager.deleteTrackFiles(track)
        context.delete(track)
        try? context.save()
        HapticManager.warning()
    }
}
