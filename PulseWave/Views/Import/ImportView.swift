import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ImportView: View {
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \ImportRecord.createdAt, order: .reverse) private var records: [ImportRecord]

    @State private var linkText = ""
    @State private var isImporting = false
    @State private var statusText = ""
    @State private var feedbackBanner: (isError: Bool, message: String)?
    @State private var showFileImporter = false
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var keepVideoAsCanvas = true
    @State private var showSettings = false

    private var detectedSource: ImportSource? {
        let trimmed = linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.lowercased().hasPrefix("http") else { return nil }
        return ImportSource.detect(from: trimmed)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // 1. Copy & Paste Link (TikTok, Instagram, YouTube, YouTube Shorts, Direct URL)
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("Coller un lien", systemImage: "link.badge.plus")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            if let src = detectedSource {
                                Text(src.rawValue)
                                    .pulsePill(
                                        background: Color(hex: src.accentHex).opacity(0.2),
                                        foreground: Color(hex: src.accentHex),
                                        border: Color(hex: src.accentHex).opacity(0.5)
                                    )
                            }
                        }

                        // Platform chips
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach([ImportSource.tiktok, .instagram, .youtube, .youtubeShorts, .directURL]) { src in
                                    HStack(spacing: 4) {
                                        Image(systemName: src.icon)
                                            .font(.system(size: 10))
                                        Text(src.rawValue)
                                    }
                                    .pulsePill(
                                        background: Color(hex: src.accentHex).opacity(0.14),
                                        foreground: Color(hex: src.accentHex)
                                    )
                                }
                            }
                        }

                        HStack(spacing: 8) {
                            TextField("https://tiktok.com/... ou youtube.com/...", text: $linkText)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 11)
                                .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .strokeBorder(AppTheme.border, lineWidth: 1)
                                )

                            Button {
                                if let pasted = UIPasteboard.general.string {
                                    linkText = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                                    HapticManager.selection()
                                }
                            } label: {
                                Text("Coller")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 12)
                                    .background(AppTheme.textPrimary, in: RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                        }

                        if PlayerSettings.shared.cobaltBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button {
                                HapticManager.tap()
                                showSettings = true
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "info.circle.fill")
                                        .foregroundStyle(AppTheme.warning)
                                    Text("TikTok/IG/YouTube : configure ton serveur Cobalt v10 dans Réglages (liens directs .mp3/.m4a/.mp4 actifs tout de suite).")
                                        .font(.caption2)
                                        .foregroundStyle(AppTheme.textSecondary)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption2)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                                .padding(10)
                                .background(AppTheme.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            Task { await runLinkImport() }
                        } label: {
                            HStack(spacing: 8) {
                                if isImporting {
                                    ProgressView().tint(.black)
                                    Text(statusText.isEmpty ? "Import en cours…" : statusText)
                                } else {
                                    Image(systemName: "arrow.down.circle.fill")
                                    Text("Importer en haute qualité (\(PlayerSettings.shared.importAudioBitrate) kbps)")
                                }
                            }
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                        .disabled(isImporting || linkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .pulseCard(elevated: true)

                    // 2. From Files & From Photos big cards
                    HStack(spacing: 12) {
                        Button {
                            HapticManager.tap()
                            showFileImporter = true
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(AppTheme.accentSecondary.opacity(0.2))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: "folder.fill")
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(AppTheme.accentSecondary)
                                }
                                Text("Depuis Fichiers")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("MP3, M4A, WAV, FLAC, AAC, MP4, MOV")
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .pulseCard()
                        }
                        .buttonStyle(.plain)

                        PhotosPicker(selection: $photoPickerItem, matching: .videos) {
                            VStack(alignment: .leading, spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(AppTheme.accent.opacity(0.2))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: "photo.on.rectangle.angled")
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(AppTheme.accent)
                                }
                                Text("Depuis Photos")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("Extrait l'audio HQ d'une vidéo de la galerie")
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .pulseCard()
                        }
                        .buttonStyle(.plain)
                    }

                    // Keep video as looping Canvas background toggle
                    Toggle(isOn: $keepVideoAsCanvas) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Garder la vidéo importée en fond animé")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Style Spotify Canvas sur l'écran de lecture")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                    .tint(AppTheme.accent)
                    .pulseCard(padding: 12)

                    // Status banner
                    if let banner = feedbackBanner {
                        HStack(spacing: 10) {
                            Image(systemName: banner.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(banner.isError ? AppTheme.danger : AppTheme.accent)
                            Text(banner.message)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Button { feedbackBanner = nil } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                        .pulseCard(padding: 12)
                    }

                    // Recent imports history
                    if !records.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("HISTORIQUE DES IMPORTS")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(AppTheme.textSecondary)

                            ForEach(records.prefix(12)) { rec in
                                HStack(spacing: 10) {
                                    Image(systemName: rec.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .foregroundStyle(rec.success ? AppTheme.accent : AppTheme.danger)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(rec.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .lineLimit(1)
                                        Text("\(rec.source.rawValue) · \(rec.message)")
                                            .font(.caption2)
                                            .foregroundStyle(AppTheme.textSecondary)
                                            .lineLimit(2)
                                    }
                                    Spacer()
                                }
                                .pulseCard(padding: 10)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 125)
            }
            .background(AppTheme.background)
            .navigationTitle("Importer")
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
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.audio, .mp3, .mpeg4Audio, .wav, .aiff, .movie, .mpeg4Movie],
                allowsMultipleSelection: true
            ) { result in
                if case .success(let urls) = result {
                    Task { await importFiles(urls) }
                }
            }
            .onChange(of: photoPickerItem) { _, item in
                guard let item else { return }
                Task { await importFromPhotos(item) }
            }
        }
    }

    // MARK: - Actions
    @MainActor
    private func runLinkImport() async {
        let raw = linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        isImporting = true
        feedbackBanner = nil
        statusText = "Connexion…"
        defer {
            isImporting = false
            statusText = ""
        }

        do {
            let imported = try await LinkImportService.importFromLink(rawURL: raw) { msg in
                statusText = msg
            }
            let track = Track(
                title: imported.title,
                artist: imported.artist,
                album: imported.source.rawValue,
                audioFileName: imported.localAudioFileName,
                durationSeconds: imported.duration,
                artworkFileName: imported.artworkFileName,
                backgroundMode: .autoColor,
                backgroundColorHex: imported.dominantColorHex,
                source: imported.source,
                sourceURL: raw
            )
            context.insert(track)
            context.insert(ImportRecord(title: track.title, source: imported.source, originalURL: raw, success: true, message: "Importé (\(track.formattedDuration))"))
            try? context.save()
            linkText = ""
            feedbackBanner = (false, "« \(track.title) » ajouté et prêt à écouter !")
            HapticManager.success()
            audio.play(track, openPlayer: false)
        } catch {
            let src = ImportSource.detect(from: raw)
            context.insert(ImportRecord(title: raw, source: src, originalURL: raw, success: false, message: error.localizedDescription))
            try? context.save()
            feedbackBanner = (true, error.localizedDescription)
            HapticManager.error()
        }
    }

    @MainActor
    private func importFiles(_ urls: [URL]) async {
        isImporting = true
        feedbackBanner = nil
        defer {
            isImporting = false
            statusText = ""
        }
        var importedCount = 0
        var lastTrack: Track?

        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let ext = url.pathExtension.lowercased()
                let isVideo = MediaStorageManager.isVideoExtension(ext)
                statusText = isVideo ? "Extraction audio…" : "Import…"
                let saved = isVideo
                    ? try await MediaStorageManager.extractAudioAsM4A(from: url)
                    : try MediaStorageManager.saveAudioFile(from: url)

                let meta = await MediaStorageManager.readMetadata(from: url)
                let fallbackTitle = url.deletingPathExtension().lastPathComponent
                var artworkFile: String?
                var dominantHex = "#1DB954"
                if let artData = meta.artworkData, let savedArt = MediaStorageManager.saveCoverData(artData) {
                    artworkFile = savedArt.fileName
                    dominantHex = savedArt.dominantHex
                } else if isVideo, let thumb = await MediaStorageManager.generateThumbnail(from: url), let savedArt = MediaStorageManager.saveCoverImage(thumb) {
                    artworkFile = savedArt.fileName
                    dominantHex = savedArt.dominantHex
                }

                var bgVideoFile: String?
                var bgMode: BackgroundMode = .autoColor
                if isVideo && keepVideoAsCanvas {
                    bgVideoFile = try? MediaStorageManager.saveBackgroundFile(from: url, fileExtension: ext)
                    bgMode = bgVideoFile != nil ? .video : .autoColor
                }

                let track = Track(
                    title: meta.title?.isEmpty == false ? meta.title! : fallbackTitle,
                    artist: meta.artist?.isEmpty == false ? meta.artist! : "Artiste inconnu",
                    album: meta.album?.isEmpty == false ? meta.album! : "Fichiers",
                    audioFileName: saved.fileName,
                    durationSeconds: saved.duration,
                    artworkFileName: artworkFile,
                    backgroundMediaFileName: bgVideoFile,
                    backgroundMode: bgMode,
                    backgroundColorHex: dominantHex,
                    source: .files
                )
                context.insert(track)
                context.insert(ImportRecord(title: track.title, source: .files, success: true, message: "Importé (\(track.formattedDuration))"))
                importedCount += 1
                lastTrack = track
            } catch {
                context.insert(ImportRecord(title: url.lastPathComponent, source: .files, success: false, message: error.localizedDescription))
            }
        }
        try? context.save()
        if importedCount > 0 {
            feedbackBanner = (false, "\(importedCount) fichier\(importedCount > 1 ? "s" : "") importé\(importedCount > 1 ? "s" : "") !")
            HapticManager.success()
            if let lastTrack { audio.play(lastTrack) }
        } else {
            feedbackBanner = (true, "Aucun fichier n'a pu être importé.")
            HapticManager.error()
        }
    }

    @MainActor
    private func importFromPhotos(_ item: PhotosPickerItem) async {
        isImporting = true
        feedbackBanner = nil
        statusText = "Chargement vidéo…"
        defer {
            isImporting = false
            statusText = ""
            photoPickerItem = nil
        }

        do {
            guard let movie = try await item.loadTransferable(type: VideoTransferFile.self) else {
                feedbackBanner = (true, "Impossible de lire cette vidéo depuis Photos.")
                HapticManager.error()
                return
            }
            defer { try? FileManager.default.removeItem(at: movie.url) }

            statusText = "Extraction audio AAC HQ…"
            let saved = try await MediaStorageManager.extractAudioAsM4A(from: movie.url)

            var artworkFile: String?
            var dominantHex = "#1DB954"
            if let thumb = await MediaStorageManager.generateThumbnail(from: movie.url),
               let savedArt = MediaStorageManager.saveCoverImage(thumb) {
                artworkFile = savedArt.fileName
                dominantHex = savedArt.dominantHex
            }

            var bgVideoFile: String?
            var bgMode: BackgroundMode = .autoColor
            if keepVideoAsCanvas {
                bgVideoFile = try? MediaStorageManager.saveBackgroundFile(from: movie.url, fileExtension: movie.url.pathExtension)
                bgMode = bgVideoFile != nil ? .video : .autoColor
            }

            let track = Track(
                title: "Vidéo \(Date().formatted(.dateTime.day().month(.abbreviated).hour().minute()))",
                artist: "Import Photos",
                album: "Photos",
                audioFileName: saved.fileName,
                durationSeconds: saved.duration,
                artworkFileName: artworkFile,
                backgroundMediaFileName: bgVideoFile,
                backgroundMode: bgMode,
                backgroundColorHex: dominantHex,
                source: .photos
            )
            context.insert(track)
            context.insert(ImportRecord(title: track.title, source: .photos, success: true, message: "Audio extrait (\(track.formattedDuration))"))
            try? context.save()
            feedbackBanner = (false, "Audio extrait de la vidéo avec succès !")
            HapticManager.success()
            audio.play(track)
        } catch {
            context.insert(ImportRecord(title: "Vidéo Photos", source: .photos, success: false, message: error.localizedDescription))
            try? context.save()
            feedbackBanner = (true, error.localizedDescription)
            HapticManager.error()
        }
    }
}
