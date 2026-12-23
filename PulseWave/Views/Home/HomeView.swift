import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.addedAt, order: .reverse) private var tracks: [Track]
    @Query(sort: \Playlist.updatedAt, order: .reverse) private var playlists: [Playlist]

    var onSwitchToImport: () -> Void = {}

    @State private var showSettings = false
    @State private var showThemePicker = false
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
                    // Airy speed pills bar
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
                                        .foregroundStyle(active ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 7)
                                        .background(active ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated, in: Capsule())
                                        .overlay(
                                            Capsule().strokeBorder(active ? .clear : AppTheme.border, lineWidth: 0.8)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Active EQ status strip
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
                    .pulseCard(elevated: true, padding: 12)

                    if tracks.isEmpty {
                        emptyLibraryHero
                    } else {
                        // Clean 2-column quick cards grid
                        let gridItems = recentlyPlayed.isEmpty ? Array(tracks.prefix(6)) : recentlyPlayed
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(gridItems) { track in
                                Button {
                                    audio.play(track, contextTracks: tracks)
                                } label: {
                                    HStack(spacing: 10) {
                                        ArtworkView(track: track, size: 50, cornerRadius: 11)
                                        Text(track.title)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(
                                                audio.currentTrack?.id == track.id
                                                    ? AppTheme.accent
                                                    : ThemeManager.shared.resolvedTitleColor(for: track, onMediaBackground: false)
                                            )
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                        Spacer(minLength: 2)
                                    }
                                    .padding(4)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(AppTheme.border, lineWidth: 1)
                                    )
                                    .shadow(
                                        color: Color.black.opacity(AppTheme.isDark ? 0 : 0.04),
                                        radius: 6,
                                        x: 0,
                                        y: 2
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        // Playlists shelf
                        if !playlists.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Playlists")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(AppTheme.textPrimary)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 14) {
                                        ForEach(playlists) { playlist in
                                            NavigationLink {
                                                PlaylistDetailView(playlist: playlist)
                                            } label: {
                                                VStack(alignment: .leading, spacing: 7) {
                                                    ZStack {
                                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                                            .fill(LinearGradient(
                                                                colors: [Color(hex: playlist.accentHex), Color(hex: playlist.accentHex).opacity(0.45)],
                                                                startPoint: .topLeading,
                                                                endPoint: .bottomTrailing
                                                            ))
                                                            .frame(width: 132, height: 132)
                                                            .shadow(color: Color(hex: playlist.accentHex).opacity(0.24), radius: 10, x: 0, y: 6)
                                                        Image(systemName: "music.note.list")
                                                            .font(.largeTitle.weight(.bold))
                                                            .foregroundStyle(.white.opacity(0.92))
                                                    }
                                                    Text(playlist.name)
                                                        .font(.subheadline.weight(.bold))
                                                        .foregroundStyle(AppTheme.textPrimary)
                                                        .lineLimit(1)
                                                    Text("\(playlist.trackIds.count) titres")
                                                        .font(.caption2)
                                                        .foregroundStyle(AppTheme.textSecondary)
                                                }
                                                .frame(width: 132, alignment: .leading)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }

                        // Favorites shelf
                        if !favorites.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Titres likés")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(AppTheme.textPrimary)

                                ForEach(Array(favorites.prefix(5).enumerated()), id: \.element.id) { idx, track in
                                    TrackRowView(
                                        track: track,
                                        isCurrent: audio.currentTrack?.id == track.id,
                                        isPlaying: audio.isPlaying && audio.currentTrack?.id == track.id,
                                        indexNumber: idx + 1,
                                        onPlay: { audio.play(track, contextTracks: favorites) },
                                        onEdit: { editingTrack = track },
                                        onMixWith: { audio.loadMixTrack(track, autoPlay: true) },
                                        onDelete: nil
                                    )
                                }
                            }
                        }

                        // Latest imports (numbered minimal list!)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Ajoutés récemment")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)

                            ForEach(Array(tracks.prefix(8).enumerated()), id: \.element.id) { idx, track in
                                TrackRowView(
                                    track: track,
                                    isCurrent: audio.currentTrack?.id == track.id,
                                    isPlaying: audio.isPlaying && audio.currentTrack?.id == track.id,
                                    indexNumber: idx + 1,
                                    onPlay: { audio.play(track, contextTracks: tracks) },
                                    onEdit: { editingTrack = track },
                                    onMixWith: { audio.loadMixTrack(track, autoPlay: true) },
                                    onDelete: { deleteTrack(track) }
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 165)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("PulseWave")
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
            .sheet(isPresented: $showThemePicker) {
                ThemePickerSheet()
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
            Text("Importe tes musiques depuis Fichiers, Photos (avec découpe sur le fil vidéo), ou un lien TikTok, Instagram et YouTube.")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
            Button {
                HapticManager.tap()
                onSwitchToImport()
            } label: {
                Label("Importer mon premier son", systemImage: "plus.circle.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(AppTheme.buttonPrimaryFg)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 13)
                    .background(AppTheme.buttonPrimaryBg, in: Capsule())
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
