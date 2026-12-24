import SwiftData
import SwiftUI
import UIKit

struct ExportAudioSheet: View {
    let track: Track
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @State private var theme = ThemeManager.shared

    @State private var includeSpeed = true
    @State private var includeEQAndReverb = true
    @State private var onlyABLoop = false
    @State private var isRendering = false
    @State private var exportedURL: URL?
    @State private var errorMessage: String?
    @State private var addedCopy = false

    private var hasABLoop: Bool {
        if let a = audio.currentTrack?.id == track.id ? audio.loopA : track.abLoopStart,
           let b = audio.currentTrack?.id == track.id ? audio.loopB : track.abLoopEnd {
            return b > a + 0.3
        }
        return false
    }

    private var abStart: Double? {
        audio.currentTrack?.id == track.id ? audio.loopA : track.abLoopStart
    }

    private var abEnd: Double? {
        audio.currentTrack?.id == track.id ? audio.loopB : track.abLoopEnd
    }

    private var effectiveSpeed: Double {
        includeSpeed ? audio.playbackSpeed : 1.0
    }

    private var effectivePreservePitch: Bool {
        includeSpeed ? audio.preservePitch : true
    }

    private var effectiveEQ: [Float] {
        includeEQAndReverb ? audio.eqGains : Array(repeating: 0, count: 10)
    }

    private var effectiveReverb: Float {
        includeEQAndReverb ? audio.reverbMix : 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    HStack(spacing: 12) {
                        ArtworkView(track: track, size: 62, cornerRadius: 14)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(track.title)
                                .font(.headline.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(2)
                            Text("Export hors-ligne AAC 256 kbps (.m4a)")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                    }
                    .pulseCard(elevated: true)

                    VStack(spacing: 12) {
                        Toggle(isOn: $includeSpeed) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Appliquer la vitesse (\(String(format: "%.2gx", audio.playbackSpeed)))")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text(audio.preservePitch ? "Pitch préservé" : "Pitch lié (vinyle / Slowed / Nightcore)")
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                        .tint(AppTheme.accent)

                        Divider().overlay(AppTheme.border)

                        Toggle(isOn: $includeEQAndReverb) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Appliquer EQ & Réverbération")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("EQ : \(audio.activeCustomPresetName ?? audio.activeEQPreset.rawValue) · Reverb \(Int(audio.reverbMix))%")
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                        .tint(AppTheme.accent)

                        if hasABLoop, let a = abStart, let b = abEnd {
                            Divider().overlay(AppTheme.border)
                            Toggle(isOn: $onlyABLoop) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Exporter uniquement la boucle A-B")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Text("\(MediaStorageManager.formatTimePrecise(a)) → \(MediaStorageManager.formatTimePrecise(b))")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                            }
                            .tint(AppTheme.accent)
                        }
                    }
                    .pulseCard(elevated: true)

                    if let err = errorMessage {
                        Text(err)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppTheme.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .pulseCard(padding: 12)
                    }

                    Button {
                        Task { await runRender() }
                    } label: {
                        HStack(spacing: 8) {
                            if isRendering {
                                ProgressView().tint(AppTheme.buttonPrimaryFg)
                                Text("Rendu hors-ligne en cours…")
                            } else {
                                Image(systemName: "waveform.and.magnifyingglass")
                                Text(exportedURL == nil ? "Générer le fichier audio" : "Régénérer le fichier")
                            }
                        }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.buttonPrimaryFg)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 15))
                    }
                    .buttonStyle(.plain)
                    .disabled(isRendering)

                    if let url = exportedURL {
                        VStack(spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AppTheme.accent)
                                Text("Rendu prêt ! Tu peux le partager ou l'ajouter comme nouveau titre.")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                            }

                            ShareLink(item: url) {
                                Label("Partager / Enregistrer dans Fichiers", systemImage: "square.and.arrow.up")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(AppTheme.accentForeground)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                                    .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 14))
                            }

                            Button {
                                saveRenderedCopyToLibrary(from: url)
                            } label: {
                                Label(
                                    addedCopy ? "Ajouté à ta bibliothèque !" : "Ajouter en copie dans PulseWave",
                                    systemImage: addedCopy ? "checkmark" : "plus.circle"
                                )
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(AppTheme.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .disabled(addedCopy)
                        }
                        .pulseCard(elevated: true)
                    }
                }
                .padding(16)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Exporter avec effets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear {
                onlyABLoop = hasABLoop && audio.isABLoopEnabled
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    @MainActor
    private func runRender() async {
        isRendering = true
        errorMessage = nil
        addedCopy = false
        defer { isRendering = false }

        do {
            let url = try await OfflineAudioRenderer.renderModifiedTrack(
                sourceURL: track.audioURL,
                outputBaseName: track.title,
                speed: effectiveSpeed,
                preservePitch: effectivePreservePitch,
                eqGains: effectiveEQ,
                reverbMix: effectiveReverb,
                startTime: onlyABLoop ? abStart : nil,
                endTime: onlyABLoop ? abEnd : nil
            )
            exportedURL = url
            HapticManager.success()
        } catch {
            errorMessage = error.localizedDescription
            HapticManager.error()
        }
    }

    private func saveRenderedCopyToLibrary(from renderedURL: URL) {
        do {
            let saved = try MediaStorageManager.saveAudioFile(from: renderedURL, preferredExtension: "m4a")
            var artCopy: String?
            if let oldArt = track.artworkURL, let img = UIImage(contentsOfFile: oldArt.path) {
                artCopy = MediaStorageManager.saveCoverImage(img)?.fileName
            }
            let suffix = includeSpeed && abs(effectiveSpeed - 1.0) > 0.01 ? " (\(String(format: "%.2gx", effectiveSpeed)))" : " (Edit)"
            let newTrack = Track(
                title: track.title + suffix,
                artist: track.artist,
                album: track.album,
                audioFileName: saved.fileName,
                durationSeconds: saved.duration,
                artworkFileName: artCopy,
                backgroundMode: .autoColor,
                backgroundColorHex: track.backgroundColorHex,
                titleColorHex: track.titleColorHex,
                source: track.source
            )
            context.insert(newTrack)
            try? context.save()
            PulseWaveBackupManager.scheduleAutoBackup(context: context)
            addedCopy = true
            HapticManager.success()
        } catch {
            errorMessage = error.localizedDescription
            HapticManager.error()
        }
    }
}
