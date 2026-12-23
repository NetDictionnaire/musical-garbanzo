import SwiftData
import SwiftUI

struct QueueSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.addedAt, order: .reverse) private var allTracks: [Track]
    @State private var theme = ThemeManager.shared

    @State private var showAddPicker = false

    var body: some View {
        NavigationStack {
            List {
                if let current = audio.currentTrack {
                    Section {
                        HStack(spacing: 12) {
                            ArtworkView(track: current, size: 48, cornerRadius: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(current.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(AppTheme.accent)
                                Text(current.artist)
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: audio.isPlaying ? "waveform" : "pause.fill")
                                .foregroundStyle(AppTheme.accent)
                        }
                        .listRowBackground(AppTheme.surface)
                    } header: {
                        Text("EN COURS")
                    }
                }

                Section {
                    if audio.queue.isEmpty {
                        HStack {
                            Spacer()
                            VStack(spacing: 6) {
                                Text("File d'attente vide")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("Ajoute des morceaux pour enchaîner tes sons.")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            .padding(.vertical, 18)
                            Spacer()
                        }
                        .listRowBackground(AppTheme.background)
                    } else {
                        ForEach(audio.queue) { track in
                            HStack(spacing: 12) {
                                ArtworkView(track: track, size: 44, cornerRadius: 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(track.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .lineLimit(1)
                                    Text("\(track.artist) · \(track.formattedDuration)")
                                        .font(.caption)
                                        .foregroundStyle(AppTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if let idx = audio.queue.firstIndex(where: { $0.id == track.id }) {
                                    let chosen = audio.queue.remove(at: idx)
                                    audio.play(chosen)
                                }
                            }
                            .listRowBackground(AppTheme.background)
                        }
                        .onDelete { offsets in
                            audio.removeFromQueue(at: offsets)
                        }
                        .onMove { source, dest in
                            audio.moveInQueue(from: source, to: dest)
                        }
                    }
                } header: {
                    HStack {
                        Text("À SUIVRE (\(audio.queue.count))")
                        Spacer()
                        if !audio.queue.isEmpty {
                            Button("Vider") {
                                audio.clearQueue()
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.danger)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle("File d'attente")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        HapticManager.tap()
                        showAddPicker = true
                    } label: {
                        Image(systemName: "plus")
                            .foregroundStyle(AppTheme.accent)
                    }
                    Button("OK") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .sheet(isPresented: $showAddPicker) {
                TrackPickerSheet(title: "Ajouter à la file", tracks: allTracks) { track in
                    audio.addToQueue(track)
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }
}
