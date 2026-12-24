import Foundation
import SQLite3
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

// MARK: - SwiftUI Document Wrapper

struct PulseWaveBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Codable Backup DTOs

struct PulseWavePlayerSettingsDTO: Codable {
    var playbackSpeed: Double
    var preservePitch: Bool
    var selectedEQPresetRaw: String
    var customEQGains: [Float]
    var reverbMix: Float
    var autoCrossfadeEnabled: Bool
    var crossfadeDuration: Double
    var cobaltBaseURL: String
    var importAudioFormatRaw: String
    var importAudioBitrate: String
    var rememberTrackSpeed: Bool
    var visualizerStyleRaw: String
    var visualizerPlacementRaw: String
    var visualizerShapeRaw: String
    var visualizerColorHex: String
    var visualizerSensitivity: Double
    var visualizerThickness: Double
    var visualizerGlow: Double
    var autoDJTransitionDuration: Double
    var clipboardDetectionEnabled: Bool
    var autoApplyTrackProfiles: Bool
    var audio8DEnabled: Bool
    var audio8DSpeed: Double
    var audio8DWidth: Double
    var karaokePulseEnabled: Bool
    var lyricsFontStyleRaw: String
    var lyricsFontScale: Double
    var lyricsBackgroundRaw: String
    var lyricsCentered: Bool
}

struct PulseWaveThemeSettingsDTO: Codable {
    var appearanceModeRaw: String
    var backgroundHex: String
    var accentHex: String
    var globalTitleHex: String
}

struct PulseWaveTrackDTO: Codable {
    var id: UUID
    var title: String
    var artist: String
    var album: String
    var audioFileName: String
    var durationSeconds: Double
    var artworkFileName: String?
    var backgroundMediaFileName: String?
    var backgroundModeRaw: String
    var backgroundColorHex: String
    var titleColorHex: String?
    var tagsCSV: String?
    var lyricsText: String?
    var lyricsOffsetSeconds: Double?
    var lyricsFontStyleRaw: String?
    var lyricsFontScale: Double?
    var lyricsBackgroundRaw: String?
    var lyricsCentered: Bool?
    var backgroundBlur: Double?
    var backgroundDim: Double?
    var totalListenSeconds: Double?
    var abLoopStart: Double?
    var abLoopEnd: Double?
    var perTrackProfileEnabled: Bool?
    var preferredPreservePitch: Bool?
    var preferredEQGainsCSV: String?
    var preferredReverbMix: Float?
    var preferredVisualizerStyleRaw: String?
    var preferredVisualizerPlacementRaw: String?
    var preferredVisualizerShapeRaw: String?
    var preferredVisualizerColorHex: String?
    var preferredVisualizerSensitivity: Double?
    var preferredVisualizerThickness: Double?
    var preferredVisualizerGlow: Double?
    var preferred8DEnabled: Bool?
    var artworkScale: Double?
    var artworkOffsetX: Double?
    var artworkOffsetY: Double?
    var backgroundScale: Double?
    var backgroundOffsetX: Double?
    var backgroundOffsetY: Double?
    var sourceRaw: String
    var sourceURL: String?
    var isFavorite: Bool
    var playCount: Int
    var lastPlayedAt: Date?
    var addedAt: Date
    var preferredSpeed: Double
    var preferredEQPresetRaw: String?
}

struct PulseWavePlaylistDTO: Codable {
    var id: UUID
    var name: String
    var notes: String
    var accentHex: String
    var coverFileName: String?
    var trackIds: [String]
    var createdAt: Date
    var updatedAt: Date
}

struct PulseWaveEQPresetDTO: Codable {
    var id: UUID
    var name: String
    var gains: [Float]
    var reverbMix: Float
    var createdAt: Date
}

struct PulseWaveImportRecordDTO: Codable {
    var id: UUID
    var title: String
    var sourceRaw: String
    var originalURL: String?
    var success: Bool
    var message: String
    var createdAt: Date
}

struct PulseWaveBackupSnapshot: Codable {
    var schemaVersion: Int
    var appName: String
    var exportedAt: Date
    var playerSettings: PulseWavePlayerSettingsDTO
    var themeSettings: PulseWaveThemeSettingsDTO
    var tracks: [PulseWaveTrackDTO]
    var playlists: [PulseWavePlaylistDTO]
    var customEQPresets: [PulseWaveEQPresetDTO]
    var importRecords: [PulseWaveImportRecordDTO]

    var userRecordCount: Int {
        tracks.count + playlists.count + customEQPresets.count
    }

    var hasUserData: Bool {
        userRecordCount > 0
    }
}

struct PulseWaveLocalBackupInfo: Identifiable {
    let url: URL
    let name: String
    let date: Date
    let sizeBytes: Int64
    var id: String { url.path }
}

struct PulseWaveRestoreSummary {
    var tracks: Int = 0
    var playlists: Int = 0
    var eqPresets: Int = 0
    var importRecords: Int = 0
    var settingsRestored: Bool = false

    var totalItems: Int {
        tracks + playlists + eqPresets + importRecords
    }

    var messageFR: String {
        if totalItems == 0 && !settingsRestored {
            return "Aucune nouvelle donnée à restaurer (tout était déjà présent)."
        }
        var parts: [String] = []
        if tracks > 0 { parts.append("\(tracks) morceau\(tracks > 1 ? "x" : "")") }
        if playlists > 0 { parts.append("\(playlists) playlist\(playlists > 1 ? "s" : "")") }
        if eqPresets > 0 { parts.append("\(eqPresets) preset\(eqPresets > 1 ? "s" : "") EQ") }
        if importRecords > 0 { parts.append("\(importRecords) historique\(importRecords > 1 ? "s" : "")") }
        if settingsRestored && parts.isEmpty {
            return "Réglages et thème restaurés."
        }
        return "Restauré : " + parts.joined(separator: ", ") + "."
    }
}

// MARK: - Storage & Backup Manager

enum PulseWaveBackupManager {
    private static let fm = FileManager.default
    private static let maxDailySnapshots = 7
    private static let externalBookmarkFileName = "external_backup_bookmark.dat"
    private static let externalFolderNameFileName = "external_backup_folder_name.txt"
    private static let externalMirrorFileName = "PulseWave-auto-backup.json"
    private static let supportedAudioExtensions: Set<String> = [
        "mp3", "m4a", "wav", "flac", "aac", "mp4", "mov", "m4v", "caf", "aiff"
    ]

    @MainActor static var storeExistedBeforeLaunch = false
    @MainActor static var storeWasResetAfterFailure = false
    @MainActor static var lastRecoveryMessage: String?
    @MainActor static var lastBackupDate: Date?
    @MainActor static var lastExternalBackupDate: Date?
    @MainActor private static var didFinishBootstrap = false
    @MainActor private static var pendingBackupTask: Task<Void, Never>?

    // MARK: - Directories (isolated in Documents/PulseWaveData, visible in Files app)

    static var documentsURL: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var dataDir: URL {
        ensureDirectory(documentsURL.appendingPathComponent("PulseWaveData", isDirectory: true))
    }

    static var storeURL: URL {
        dataDir.appendingPathComponent("PulseWave.store")
    }

    static var playerSettingsURL: URL {
        dataDir.appendingPathComponent("player_settings.json")
    }

    static var themeSettingsURL: URL {
        dataDir.appendingPathComponent("theme_settings.json")
    }

    static var backupsDir: URL {
        ensureDirectory(dataDir.appendingPathComponent("Backups", isDirectory: true))
    }

    static var latestBackupURL: URL {
        backupsDir.appendingPathComponent("latest_backup.json")
    }

    private static var externalBookmarkURL: URL {
        dataDir.appendingPathComponent(externalBookmarkFileName)
    }

    private static var externalFolderNameURL: URL {
        dataDir.appendingPathComponent(externalFolderNameFileName)
    }

    private static var legacyStoreURL: URL {
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupport.appendingPathComponent("default.store")
    }

    @discardableResult
    private static func ensureDirectory(_ url: URL) -> URL {
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    // MARK: - ModelContainer Creation (Isolated Store + Safe Fallback)

    @MainActor
    static func makeModelContainer(schema: Schema) -> ModelContainer {
        _ = dataDir
        let targetURL = storeURL
        storeExistedBeforeLaunch = fm.fileExists(atPath: targetURL.path)

        let isolatedConfig = ModelConfiguration(
            schema: schema,
            url: targetURL,
            allowsSave: true,
            cloudKitDatabase: .none
        )

        do {
            return try ModelContainer(for: schema, configurations: [isolatedConfig])
        } catch {
            // Preserve the unreadable store instead of deleting it, then rebuild cleanly so backups can restore.
            quarantineStoreFiles(at: targetURL)
            storeWasResetAfterFailure = true
            storeExistedBeforeLaunch = false
            do {
                return try ModelContainer(for: schema, configurations: [isolatedConfig])
            } catch {
                let fallbackConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
                lastRecoveryMessage = "Base locale temporairement inaccessible : mode secours activé. Exporte une sauvegarde JSON."
                do {
                    return try ModelContainer(for: schema, configurations: [fallbackConfig])
                } catch {
                    fatalError("Impossible d'initialiser SwiftData pour PulseWave : \(error.localizedDescription)")
                }
            }
        }
    }

    private static func quarantineStoreFiles(at baseURL: URL) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = formatter.string(from: Date())
        for suffix in ["", "-wal", "-shm"] {
            let src = URL(fileURLWithPath: baseURL.path + suffix)
            if fm.fileExists(atPath: src.path) {
                let dst = URL(fileURLWithPath: baseURL.path + ".corrupt-\(stamp)" + suffix)
                try? fm.moveItem(at: src, to: dst)
            }
        }
    }

    // MARK: - Bootstrap: Legacy Migration + Auto-Recovery + Orphan Audio Scan

    @MainActor
    static func bootstrapRecoveryIfNeeded(schema: Schema, context: ModelContext) {
        // 1. Migrate legacy Application Support/default.store ONLY if it contains PulseWave tables.
        if !storeExistedBeforeLaunch && !storeWasResetAfterFailure {
            if let legacySummary = migrateLegacyDefaultStoreIfOwned(schema: schema, into: context),
               legacySummary.totalItems > 0 {
                lastRecoveryMessage = "Données migrées vers le stockage protégé PulseWave (\(legacySummary.messageFR))."
            }
        }

        // 2. Auto-restore from local/external JSON backup if store was reset or is empty while a non-empty backup exists.
        let dbEmpty = isDatabaseEmptyOfUserData(context: context)
        if storeWasResetAfterFailure || (dbEmpty && latestBackupHasUserData()) {
            if let restored = restoreFromBestAvailableBackup(context: context),
               restored.totalItems > 0 || restored.settingsRestored {
                lastRecoveryMessage = "Sauvegarde automatique restaurée : \(restored.messageFR)"
            }
        } else if dbEmpty, let extSummary = tryRestoreFromExternalFolderIfPresent(context: context),
                  extSummary.totalItems > 0 {
            lastRecoveryMessage = "Sauvegarde externe (iCloud/Fichiers) restaurée : \(extSummary.messageFR)"
        }

        didFinishBootstrap = true
        lastBackupDate = fileModificationDate(latestBackupURL)

        // Never overwrite an existing non-empty backup with an empty database on launch.
        if !(isDatabaseEmptyOfUserData(context: context) && latestBackupHasUserData()) {
            saveAutoBackup(context: context, forceDailyCheck: true)
        }
    }

    /// Scans `Documents/Audio/` and re-indexes any audio files missing from SwiftData.
    @MainActor
    static func recoverOrphanedAudioFiles(context: ModelContext) async -> Int {
        let existingTracks = (try? context.fetch(FetchDescriptor<Track>())) ?? []
        let knownFileNames = Set(existingTracks.map(\.audioFileName))

        let audioDir = MediaStorageManager.audioDir
        guard let urls = try? fm.contentsOfDirectory(
            at: audioDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var recovered = 0
        for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let fileName = url.lastPathComponent
            let ext = url.pathExtension.lowercased()
            guard supportedAudioExtensions.contains(ext), !knownFileNames.contains(fileName) else {
                continue
            }

            let meta = await MediaStorageManager.readMetadata(from: url)
            let duration = await MediaStorageManager.probeDurationAsync(url: url)
            let fallbackTitle = url.deletingPathExtension().lastPathComponent
            let title = (meta.title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                ? meta.title!.trimmingCharacters(in: .whitespacesAndNewlines)
                : fallbackTitle
            let artist = (meta.artist?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                ? meta.artist!.trimmingCharacters(in: .whitespacesAndNewlines)
                : "Artiste inconnu"
            let album = (meta.album?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                ? meta.album!.trimmingCharacters(in: .whitespacesAndNewlines)
                : "Récupéré"

            var artworkFileName: String? = nil
            var hex = "#1DB954"
            if let artData = meta.artworkData, let savedArt = MediaStorageManager.saveCoverData(artData) {
                artworkFileName = savedArt.fileName
                hex = savedArt.dominantHex
            }

            let addedDate = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .now
            let track = Track(
                title: title,
                artist: artist,
                album: album,
                audioFileName: fileName,
                durationSeconds: duration,
                artworkFileName: artworkFileName,
                backgroundColorHex: hex,
                source: .files,
                addedAt: addedDate
            )
            context.insert(track)
            recovered += 1
        }

        if recovered > 0 {
            try? context.save()
            lastRecoveryMessage = "\(recovered) fichier\(recovered > 1 ? "s" : "") audio récupéré\(recovered > 1 ? "s" : "") depuis Documents/Audio."
            saveAutoBackup(context: context, forceDailyCheck: true)
        }
        return recovered
    }

    // MARK: - Legacy default.store Detection & Safe Read-Only Migration

    private static func sqliteStoreContainsTable(_ tableName: String, at url: URL) -> Bool {
        guard fm.fileExists(atPath: url.path) else { return false }
        var db: OpaquePointer?
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            if let db { sqlite3_close(db) }
            return false
        }
        defer { sqlite3_close(db) }

        var stmt: OpaquePointer?
        let sql = "SELECT 1 FROM sqlite_master WHERE type='table' AND name=? LIMIT 1;"
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return false }
        defer { sqlite3_finalize(stmt) }

        return tableName.withCString { cStr in
            guard sqlite3_bind_text(stmt, 1, cStr, -1, nil) == SQLITE_OK else { return false }
            return sqlite3_step(stmt) == SQLITE_ROW
        }
    }

    @MainActor
    private static func migrateLegacyDefaultStoreIfOwned(schema: Schema, into targetContext: ModelContext) -> PulseWaveRestoreSummary? {
        let legacyURL = legacyStoreURL
        guard fm.fileExists(atPath: legacyURL.path) else { return nil }
        // Only open legacy default.store if it contains PulseWave tables (prevents touching IronTrack's store in shared containers!).
        guard sqliteStoreContainsTable("ZTRACK", at: legacyURL)
            || sqliteStoreContainsTable("ZPLAYLIST", at: legacyURL) else {
            return nil
        }

        let legacyConfig = ModelConfiguration(
            schema: schema,
            url: legacyURL,
            allowsSave: false,
            cloudKitDatabase: .none
        )

        guard let legacyContainer = try? ModelContainer(for: schema, configurations: [legacyConfig]) else {
            return nil
        }
        let legacySnapshot = makeSnapshot(context: legacyContainer.mainContext)
        guard legacySnapshot.hasUserData || !legacySnapshot.importRecords.isEmpty else {
            return nil
        }
        return restore(snapshot: legacySnapshot, into: targetContext, restoreSettings: false)
    }

    // MARK: - Auto-Backup Scheduling

    @MainActor
    static func scheduleAutoBackup(context: ModelContext) {
        guard didFinishBootstrap else { return }
        pendingBackupTask?.cancel()
        pendingBackupTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            saveAutoBackup(context: context, forceDailyCheck: false)
        }
    }

    @MainActor
    static func saveAutoBackup(context: ModelContext, forceDailyCheck: Bool = true) {
        guard didFinishBootstrap else { return }
        pendingBackupTask?.cancel()
        pendingBackupTask = nil

        let snapshot = makeSnapshot(context: context)
        guard let data = encodeSnapshot(snapshot) else { return }

        do {
            try data.write(to: latestBackupURL, options: .atomic)
            lastBackupDate = Date()
        } catch {
            return
        }

        if forceDailyCheck || snapshot.hasUserData {
            let dayFormatter = DateFormatter()
            dayFormatter.dateFormat = "yyyy-MM-dd"
            let dayName = "backup-\(dayFormatter.string(from: Date())).json"
            let dayURL = backupsDir.appendingPathComponent(dayName)
            let shouldWriteDaily: Bool
            if !fm.fileExists(atPath: dayURL.path) {
                shouldWriteDaily = snapshot.hasUserData
            } else if let existing = readSnapshot(from: dayURL) {
                shouldWriteDaily = snapshot.userRecordCount >= existing.userRecordCount && snapshot.hasUserData
            } else {
                shouldWriteDaily = snapshot.hasUserData
            }
            if shouldWriteDaily {
                try? data.write(to: dayURL, options: .atomic)
            }
            pruneOldDailySnapshots()
        }

        if fm.fileExists(atPath: externalBookmarkURL.path) && snapshot.hasUserData {
            writeToExternalBackupFolderIfConfigured(data: data)
        }
    }

    @MainActor
    static func exportBackupData(context: ModelContext) -> Data? {
        let snapshot = makeSnapshot(context: context)
        return encodeSnapshot(snapshot)
    }

    static func defaultExportFilename() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return "PulseWave-Sauvegarde-\(formatter.string(from: Date())).json"
    }

    // MARK: - Snapshot List & Restore

    static func listLocalBackups() -> [PulseWaveLocalBackupInfo] {
        guard let urls = try? fm.contentsOfDirectory(
            at: backupsDir,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return urls
            .filter { $0.pathExtension.lowercased() == "json" }
            .compactMap { url -> PulseWaveLocalBackupInfo? in
                let attrs = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
                let date = attrs?.contentModificationDate ?? Date.distantPast
                let size = Int64(attrs?.fileSize ?? 0)
                return PulseWaveLocalBackupInfo(url: url, name: url.lastPathComponent, date: date, sizeBytes: size)
            }
            .sorted { $0.date > $1.date }
    }

    @MainActor
    static func restoreFromURL(_ url: URL, context: ModelContext, restoreSettings: Bool = true) throws -> PulseWaveRestoreSummary {
        let needsSecurity = url.startAccessingSecurityScopedResource()
        defer {
            if needsSecurity { url.stopAccessingSecurityScopedResource() }
        }
        let data = try Data(contentsOf: url)
        return try restoreFromData(data, context: context, restoreSettings: restoreSettings)
    }

    @MainActor
    static func restoreFromData(_ data: Data, context: ModelContext, restoreSettings: Bool = true) throws -> PulseWaveRestoreSummary {
        let snapshot = try decodeSnapshot(data)
        let summary = restore(snapshot: snapshot, into: context, restoreSettings: restoreSettings)
        saveAutoBackup(context: context, forceDailyCheck: true)
        return summary
    }

    @MainActor
    private static func restoreFromBestAvailableBackup(context: ModelContext) -> PulseWaveRestoreSummary? {
        if let latest = readSnapshot(from: latestBackupURL), latest.hasUserData {
            return restore(snapshot: latest, into: context, restoreSettings: true)
        }
        let candidates = listLocalBackups()
            .filter { $0.url != latestBackupURL }
            .compactMap { readSnapshot(from: $0.url) }
            .filter { $0.hasUserData }
            .sorted { $0.exportedAt > $1.exportedAt }

        if let best = candidates.first {
            return restore(snapshot: best, into: context, restoreSettings: true)
        }
        return tryRestoreFromExternalFolderIfPresent(context: context)
    }

    @MainActor
    private static func tryRestoreFromExternalFolderIfPresent(context: ModelContext) -> PulseWaveRestoreSummary? {
        guard let folderURL = resolveExternalBackupFolder() else { return nil }
        let needsSecurity = folderURL.startAccessingSecurityScopedResource()
        defer {
            if needsSecurity { folderURL.stopAccessingSecurityScopedResource() }
        }
        let mirrorURL = folderURL.appendingPathComponent(externalMirrorFileName)
        guard fm.fileExists(atPath: mirrorURL.path),
              let data = try? Data(contentsOf: mirrorURL),
              let snapshot = try? decodeSnapshot(data),
              snapshot.hasUserData else {
            return nil
        }
        return restore(snapshot: snapshot, into: context, restoreSettings: true)
    }

    // MARK: - External Folder (iCloud Drive / Files) via Security-Scoped Bookmark

    static var externalBackupFolderName: String? {
        guard fm.fileExists(atPath: externalBookmarkURL.path) else { return nil }
        if let name = try? String(contentsOf: externalFolderNameURL, encoding: .utf8) {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return "Dossier externe configuré"
    }

    @MainActor
    static func saveExternalBackupFolder(url: URL, context: ModelContext) throws {
        let needsSecurity = url.startAccessingSecurityScopedResource()
        defer {
            if needsSecurity { url.stopAccessingSecurityScopedResource() }
        }
        // iOS bookmarkData MUST use empty options (`.withSecurityScope` is macOS-only).
        let bookmark = try url.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        try bookmark.write(to: externalBookmarkURL, options: .atomic)
        try url.lastPathComponent.write(to: externalFolderNameURL, atomically: true, encoding: .utf8)

        if let data = exportBackupData(context: context) {
            let dest = url.appendingPathComponent(externalMirrorFileName)
            try data.write(to: dest, options: .atomic)
            lastExternalBackupDate = Date()
        }
    }

    @MainActor
    static func clearExternalBackupFolder() {
        try? fm.removeItem(at: externalBookmarkURL)
        try? fm.removeItem(at: externalFolderNameURL)
        lastExternalBackupDate = nil
    }

    private static func resolveExternalBackupFolder() -> URL? {
        guard let bookmarkData = try? Data(contentsOf: externalBookmarkURL) else { return nil }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else { return nil }
        if isStale {
            let needsSecurity = url.startAccessingSecurityScopedResource()
            defer {
                if needsSecurity { url.stopAccessingSecurityScopedResource() }
            }
            if let refreshed = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
                try? refreshed.write(to: externalBookmarkURL, options: .atomic)
            }
        }
        return url
    }

    @MainActor
    private static func writeToExternalBackupFolderIfConfigured(data: Data) {
        guard let folderURL = resolveExternalBackupFolder() else { return }
        let needsSecurity = folderURL.startAccessingSecurityScopedResource()
        defer {
            if needsSecurity { folderURL.stopAccessingSecurityScopedResource() }
        }
        let dest = folderURL.appendingPathComponent(externalMirrorFileName)
        do {
            try data.write(to: dest, options: .atomic)
            lastExternalBackupDate = Date()
        } catch {
            // Keep local backups intact if external folder is temporarily unavailable.
        }
    }

    // MARK: - Snapshot Construction & Restore Core

    @MainActor
    static func isDatabaseEmptyOfUserData(context: ModelContext) -> Bool {
        let tracks = (try? context.fetchCount(FetchDescriptor<Track>())) ?? 0
        let playlists = (try? context.fetchCount(FetchDescriptor<Playlist>())) ?? 0
        let presets = (try? context.fetchCount(FetchDescriptor<CustomEQPreset>())) ?? 0
        return tracks == 0 && playlists == 0 && presets == 0
    }

    private static func latestBackupHasUserData() -> Bool {
        if let latest = readSnapshot(from: latestBackupURL), latest.hasUserData {
            return true
        }
        return false
    }

    @MainActor
    private static func makeSnapshot(context: ModelContext) -> PulseWaveBackupSnapshot {
        let player = PlayerSettings.shared
        let theme = ThemeManager.shared

        let allTracks = (try? context.fetch(FetchDescriptor<Track>())) ?? []
        let trackDTOs = allTracks.map { t in
            PulseWaveTrackDTO(
                id: t.id,
                title: t.title,
                artist: t.artist,
                album: t.album,
                audioFileName: t.audioFileName,
                durationSeconds: t.durationSeconds,
                artworkFileName: t.artworkFileName,
                backgroundMediaFileName: t.backgroundMediaFileName,
                backgroundModeRaw: t.backgroundModeRaw,
                backgroundColorHex: t.backgroundColorHex,
                titleColorHex: t.titleColorHex,
                tagsCSV: t.tagsCSV,
                lyricsText: t.lyricsText,
                lyricsOffsetSeconds: t.lyricsOffsetSeconds,
                lyricsFontStyleRaw: t.lyricsFontStyleRaw,
                lyricsFontScale: t.lyricsFontScale,
                lyricsBackgroundRaw: t.lyricsBackgroundRaw,
                lyricsCentered: t.lyricsCentered,
                backgroundBlur: t.backgroundBlur,
                backgroundDim: t.backgroundDim,
                totalListenSeconds: t.totalListenSeconds,
                abLoopStart: t.abLoopStart,
                abLoopEnd: t.abLoopEnd,
                perTrackProfileEnabled: t.perTrackProfileEnabled,
                preferredPreservePitch: t.preferredPreservePitch,
                preferredEQGainsCSV: t.preferredEQGainsCSV,
                preferredReverbMix: t.preferredReverbMix,
                preferredVisualizerStyleRaw: t.preferredVisualizerStyleRaw,
                preferredVisualizerPlacementRaw: t.preferredVisualizerPlacementRaw,
                preferredVisualizerShapeRaw: t.preferredVisualizerShapeRaw,
                preferredVisualizerColorHex: t.preferredVisualizerColorHex,
                preferredVisualizerSensitivity: t.preferredVisualizerSensitivity,
                preferredVisualizerThickness: t.preferredVisualizerThickness,
                preferredVisualizerGlow: t.preferredVisualizerGlow,
                preferred8DEnabled: t.preferred8DEnabled,
                artworkScale: t.artworkScale,
                artworkOffsetX: t.artworkOffsetX,
                artworkOffsetY: t.artworkOffsetY,
                backgroundScale: t.backgroundScale,
                backgroundOffsetX: t.backgroundOffsetX,
                backgroundOffsetY: t.backgroundOffsetY,
                sourceRaw: t.sourceRaw,
                sourceURL: t.sourceURL,
                isFavorite: t.isFavorite,
                playCount: t.playCount,
                lastPlayedAt: t.lastPlayedAt,
                addedAt: t.addedAt,
                preferredSpeed: t.preferredSpeed,
                preferredEQPresetRaw: t.preferredEQPresetRaw
            )
        }

        let allPlaylists = (try? context.fetch(FetchDescriptor<Playlist>())) ?? []
        let playlistDTOs = allPlaylists.map { p in
            PulseWavePlaylistDTO(
                id: p.id,
                name: p.name,
                notes: p.notes,
                accentHex: p.accentHex,
                coverFileName: p.coverFileName,
                trackIds: p.trackIds,
                createdAt: p.createdAt,
                updatedAt: p.updatedAt
            )
        }

        let allPresets = (try? context.fetch(FetchDescriptor<CustomEQPreset>())) ?? []
        let presetDTOs = allPresets.map { eq in
            PulseWaveEQPresetDTO(
                id: eq.id,
                name: eq.name,
                gains: eq.gains,
                reverbMix: eq.reverbMix,
                createdAt: eq.createdAt
            )
        }

        let allRecords = (try? context.fetch(FetchDescriptor<ImportRecord>())) ?? []
        let recordDTOs = allRecords.map { r in
            PulseWaveImportRecordDTO(
                id: r.id,
                title: r.title,
                sourceRaw: r.sourceRaw,
                originalURL: r.originalURL,
                success: r.success,
                message: r.message,
                createdAt: r.createdAt
            )
        }

        return PulseWaveBackupSnapshot(
            schemaVersion: 1,
            appName: "PulseWave",
            exportedAt: Date(),
            playerSettings: player.toDTO(),
            themeSettings: theme.toDTO(),
            tracks: trackDTOs,
            playlists: playlistDTOs,
            customEQPresets: presetDTOs,
            importRecords: recordDTOs
        )
    }

    @MainActor
    private static func restore(
        snapshot: PulseWaveBackupSnapshot,
        into context: ModelContext,
        restoreSettings: Bool
    ) -> PulseWaveRestoreSummary {
        var summary = PulseWaveRestoreSummary()

        if restoreSettings {
            PlayerSettings.shared.applyDTO(snapshot.playerSettings)
            ThemeManager.shared.applyDTO(snapshot.themeSettings)
            summary.settingsRestored = true
        }

        let existingTracks = (try? context.fetch(FetchDescriptor<Track>())) ?? []
        var existingTrackIDs = Set(existingTracks.map(\.id))
        for dto in snapshot.tracks where !existingTrackIDs.contains(dto.id) {
            let track = Track(
                id: dto.id,
                title: dto.title,
                artist: dto.artist,
                album: dto.album,
                audioFileName: dto.audioFileName,
                durationSeconds: dto.durationSeconds,
                artworkFileName: dto.artworkFileName,
                backgroundMediaFileName: dto.backgroundMediaFileName,
                backgroundMode: BackgroundMode(rawValue: dto.backgroundModeRaw) ?? .autoColor,
                backgroundColorHex: dto.backgroundColorHex,
                titleColorHex: dto.titleColorHex,
                source: ImportSource(rawValue: dto.sourceRaw) ?? .files,
                sourceURL: dto.sourceURL,
                isFavorite: dto.isFavorite,
                playCount: dto.playCount,
                lastPlayedAt: dto.lastPlayedAt,
                addedAt: dto.addedAt,
                preferredSpeed: dto.preferredSpeed,
                preferredEQPresetRaw: dto.preferredEQPresetRaw
            )
            track.tagsCSV = dto.tagsCSV
            track.lyricsText = dto.lyricsText
            track.lyricsOffsetSeconds = dto.lyricsOffsetSeconds
            track.lyricsFontStyleRaw = dto.lyricsFontStyleRaw
            track.lyricsFontScale = dto.lyricsFontScale
            track.lyricsBackgroundRaw = dto.lyricsBackgroundRaw
            track.lyricsCentered = dto.lyricsCentered
            track.backgroundBlur = dto.backgroundBlur
            track.backgroundDim = dto.backgroundDim
            track.totalListenSeconds = dto.totalListenSeconds
            track.abLoopStart = dto.abLoopStart
            track.abLoopEnd = dto.abLoopEnd
            track.perTrackProfileEnabled = dto.perTrackProfileEnabled
            track.preferredPreservePitch = dto.preferredPreservePitch
            track.preferredEQGainsCSV = dto.preferredEQGainsCSV
            track.preferredReverbMix = dto.preferredReverbMix
            track.preferredVisualizerStyleRaw = dto.preferredVisualizerStyleRaw
            track.preferredVisualizerPlacementRaw = dto.preferredVisualizerPlacementRaw
            track.preferredVisualizerShapeRaw = dto.preferredVisualizerShapeRaw
            track.preferredVisualizerColorHex = dto.preferredVisualizerColorHex
            track.preferredVisualizerSensitivity = dto.preferredVisualizerSensitivity
            track.preferredVisualizerThickness = dto.preferredVisualizerThickness
            track.preferredVisualizerGlow = dto.preferredVisualizerGlow
            track.preferred8DEnabled = dto.preferred8DEnabled
            track.artworkScale = dto.artworkScale
            track.artworkOffsetX = dto.artworkOffsetX
            track.artworkOffsetY = dto.artworkOffsetY
            track.backgroundScale = dto.backgroundScale
            track.backgroundOffsetX = dto.backgroundOffsetX
            track.backgroundOffsetY = dto.backgroundOffsetY
            context.insert(track)
            existingTrackIDs.insert(dto.id)
            summary.tracks += 1
        }

        let existingPlaylists = (try? context.fetch(FetchDescriptor<Playlist>())) ?? []
        var existingPlaylistIDs = Set(existingPlaylists.map(\.id))
        for dto in snapshot.playlists where !existingPlaylistIDs.contains(dto.id) {
            let playlist = Playlist(
                id: dto.id,
                name: dto.name,
                notes: dto.notes,
                accentHex: dto.accentHex,
                coverFileName: dto.coverFileName,
                trackIds: dto.trackIds,
                createdAt: dto.createdAt,
                updatedAt: dto.updatedAt
            )
            context.insert(playlist)
            existingPlaylistIDs.insert(dto.id)
            summary.playlists += 1
        }

        let existingPresets = (try? context.fetch(FetchDescriptor<CustomEQPreset>())) ?? []
        var existingPresetIDs = Set(existingPresets.map(\.id))
        for dto in snapshot.customEQPresets where !existingPresetIDs.contains(dto.id) {
            let preset = CustomEQPreset(
                id: dto.id,
                name: dto.name,
                gains: dto.gains,
                reverbMix: dto.reverbMix,
                createdAt: dto.createdAt
            )
            context.insert(preset)
            existingPresetIDs.insert(dto.id)
            summary.eqPresets += 1
        }

        let existingRecords = (try? context.fetch(FetchDescriptor<ImportRecord>())) ?? []
        var existingRecordIDs = Set(existingRecords.map(\.id))
        for dto in snapshot.importRecords where !existingRecordIDs.contains(dto.id) {
            let record = ImportRecord(
                id: dto.id,
                title: dto.title,
                source: ImportSource(rawValue: dto.sourceRaw) ?? .files,
                originalURL: dto.originalURL,
                success: dto.success,
                message: dto.message,
                createdAt: dto.createdAt
            )
            context.insert(record)
            existingRecordIDs.insert(dto.id)
            summary.importRecords += 1
        }

        try? context.save()
        return summary
    }

    // MARK: - Helpers

    private static func encodeSnapshot(_ snapshot: PulseWaveBackupSnapshot) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(snapshot)
    }

    private static func decodeSnapshot(_ data: Data) throws -> PulseWaveBackupSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(PulseWaveBackupSnapshot.self, from: data)
    }

    private static func readSnapshot(from url: URL) -> PulseWaveBackupSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decodeSnapshot(data)
    }

    private static func pruneOldDailySnapshots() {
        guard let urls = try? fm.contentsOfDirectory(at: backupsDir, includingPropertiesForKeys: nil) else { return }
        let daily = urls
            .filter { $0.lastPathComponent.hasPrefix("backup-") && $0.pathExtension.lowercased() == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        if daily.count > maxDailySnapshots {
            for old in daily.dropFirst(maxDailySnapshots) {
                try? fm.removeItem(at: old)
            }
        }
    }

    private static func fileModificationDate(_ url: URL) -> Date? {
        guard let attrs = try? fm.attributesOfItem(atPath: url.path) else { return nil }
        return attrs[.modificationDate] as? Date
    }
}
