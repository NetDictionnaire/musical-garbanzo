import SwiftData
import SwiftUI

struct PlaylistDetailView: View {
    @Bindable var playlist: Playlist
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.addedAt, order: .reverse) private var allTracks: [Track]

    @State private var showAddTracks = false
    @State private var editingTrack: Track?
    @State private var showSearch = false
    @State private var searchText = ""
    @State private var showRenameAlert = false
    @State private var renameDraft = ""

    private var orderedTracks: [Track] {
        playlist.orderedTracks(from: allTracks)
    }

    private var displayedTracks: [Track] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return orderedTracks }
        return orderedTracks.filter {
            $0.title.lowercased().contains(q) || $0.artist.lowercased().contains(q)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header matching right reference screen: Cover left, meta + Title + subtitle + 3 icons right
                HStack(alignment: .top, spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: playlist.accentHex), Color(hex: playlist.accentHex).opacity(0.45)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 112, height: 112)
                            .shadow(color: Color(hex: playlist.accentHex).opacity(0.28), radius: 14, x: 0, y: 8)
                        Image(systemName: "music.note.list")
                            .font(.system(size: 38, weight: .bold))
                            .foregroundStyle(.white.opacity(0.95))
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Playlist · \(orderedTracks.count) titre\(orderedTracks.count > 1 ? "s" : "")")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary)

                        Text(playlist.name)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(2)

                        Text(playlist.notes.isEmpty ? "PulseWave Collection" : playlist.notes)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .underline(!playlist.notes.isEmpty)
                            .lineLimit(1)

                        HStack(spacing: 14) {
                            Button {
                                HapticManager.tap()
                                showAddTracks = true
                            } label: {
                                Image(systemName: "plus.rectangle.on.rectangle")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                            }

                            Button {
                                if let first = orderedTracks.first {
                                    audio.addToQueue(first)
                                }
                            } label: {
                                Image(systemName: "arrow.down.circle")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                            }
                            .disabled(orderedTracks.isEmpty)

                            Menu {
                                Button {
                                    renameDraft = playlist.name
                                    showRenameAlert = true
                                } label: {
                                    Label("Renommer", systemImage: "pencil")
                                }
                                Button {
                                    showAddTracks = true
                                } label: {
                                    Label("Ajouter des sons", systemImage: "plus")
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .overlay(Capsule().strokeBorder(AppTheme.border, lineWidth: 1.2))
                            }
                        }
                        .padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // Dual action bar: Solid Play + Soft Shuffle (exact right reference screen!)
                HStack(spacing: 12) {
                    Button {
                        if let first = orderedTracks.first {
                            audio.isShuffleEnabled = false
                            audio.play(first, contextTracks: orderedTracks)
                        }
                    } label: {
                        Label("Play", systemImage: "play.circle")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.buttonPrimaryFg)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(orderedTracks.isEmpty)

                    Button {
                        if let rnd = orderedTracks.randomElement() {
                            audio.isShuffleEnabled = true
                            audio.play(rnd, contextTracks: orderedTracks)
                        }
                    } label: {
                        Label("Shuffle", systemImage: "shuffle")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(AppTheme.border, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(orderedTracks.isEmpty)
                }

                if showSearch {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(AppTheme.textSecondary)
                        TextField("Filtrer cette playlist…", text: $searchText)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textPrimary)
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12))
                }

                // Numbered tracklist with elevated active track card!
                if displayedTracks.isEmpty {
                    ContentUnavailableView(
                        orderedTracks.isEmpty ? "Playlist vide" : "Aucun résultat",
                        systemImage: "music.note",
                        description: Text("Appuie sur + pour ajouter des sons.")
                    )
                    .padding(.top, 24)
                } else {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(displayedTracks.enumerated()), id: \.element.id) { idx, track in
                            TrackRowView(
                                track: track,
                                isCurrent: audio.currentTrack?.id == track.id,
                                isPlaying: audio.isPlaying && audio.currentTrack?.id == track.id,
                                indexNumber: idx + 1,
                                onPlay: { audio.play(track, contextTracks: orderedTracks) },
                                onEdit: { editingTrack = track },
                                onMixWith: { audio.loadMixTrack(track, autoPlay: true) },
                                onDelete: {
                                    if let pos = playlist.trackIds.firstIndex(of: track.id.uuidString) {
                                        playlist.trackIds.remove(at: pos)
                                        playlist.updatedAt = .now
                                        try? context.save()
                                        HapticManager.warning()
                                    }
                                }
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 155)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    withAnimation { showSearch.toggle() }
                    HapticManager.light()
                } label: {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(AppTheme.textPrimary)
                }
                Button {
                    HapticManager.tap()
                    showAddTracks = true
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(AppTheme.textPrimary)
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
        .alert("Renommer la playlist", isPresented: $showRenameAlert) {
            TextField("Nom", text: $renameDraft)
            Button("Annuler", role: .cancel) {}
            Button("Enregistrer") {
                let clean = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty else { return }
                playlist.name = clean
                playlist.updatedAt = .now
                try? context.save()
                HapticManager.success()
            }
        }
    }
}
