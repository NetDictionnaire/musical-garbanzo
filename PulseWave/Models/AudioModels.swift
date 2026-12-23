import Foundation
import SwiftData

@Model
final class Track {
    @Attribute(.unique) var id: UUID
    var title: String
    var artist: String
    var album: String
    /// Filename stored inside `Documents/Audio/`
    var audioFileName: String
    var durationSeconds: Double
    /// Filename inside `Documents/Covers/`
    var artworkFileName: String?
    /// Filename inside `Documents/Backgrounds/` (for custom image, GIF, or looping video)
    var backgroundMediaFileName: String?
    var backgroundModeRaw: String
    /// User-chosen hex color or auto-extracted dominant artwork color
    var backgroundColorHex: String
    /// Optional custom title text color (nil = theme default)
    var titleColorHex: String?
    var sourceRaw: String
    var sourceURL: String?
    var isFavorite: Bool
    var playCount: Int
    var lastPlayedAt: Date?
    var addedAt: Date
    /// Per-track preferred speed (optional override; defaults to 1.0)
    var preferredSpeed: Double
    /// Per-track preferred EQ preset raw value (optional)
    var preferredEQPresetRaw: String?

    init(
        id: UUID = UUID(),
        title: String,
        artist: String = "Artiste inconnu",
        album: String = "Importé",
        audioFileName: String,
        durationSeconds: Double = 0,
        artworkFileName: String? = nil,
        backgroundMediaFileName: String? = nil,
        backgroundMode: BackgroundMode = .autoColor,
        backgroundColorHex: String = "#1DB954",
        titleColorHex: String? = nil,
        source: ImportSource = .files,
        sourceURL: String? = nil,
        isFavorite: Bool = false,
        playCount: Int = 0,
        lastPlayedAt: Date? = nil,
        addedAt: Date = .now,
        preferredSpeed: Double = 1.0,
        preferredEQPresetRaw: String? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.audioFileName = audioFileName
        self.durationSeconds = durationSeconds
        self.artworkFileName = artworkFileName
        self.backgroundMediaFileName = backgroundMediaFileName
        self.backgroundModeRaw = backgroundMode.rawValue
        self.backgroundColorHex = backgroundColorHex
        self.titleColorHex = titleColorHex
        self.sourceRaw = source.rawValue
        self.sourceURL = sourceURL
        self.isFavorite = isFavorite
        self.playCount = playCount
        self.lastPlayedAt = lastPlayedAt
        self.addedAt = addedAt
        self.preferredSpeed = preferredSpeed
        self.preferredEQPresetRaw = preferredEQPresetRaw
    }

    var backgroundMode: BackgroundMode {
        get { BackgroundMode(rawValue: backgroundModeRaw) ?? .autoColor }
        set { backgroundModeRaw = newValue.rawValue }
    }

    var source: ImportSource {
        get { ImportSource(rawValue: sourceRaw) ?? .files }
        set { sourceRaw = newValue.rawValue }
    }

    var audioURL: URL {
        MediaStorageManager.audioURL(for: audioFileName)
    }

    var artworkURL: URL? {
        artworkFileName.map { MediaStorageManager.coverURL(for: $0) }
    }

    var backgroundMediaURL: URL? {
        backgroundMediaFileName.map { MediaStorageManager.backgroundURL(for: $0) }
    }

    var formattedDuration: String {
        MediaStorageManager.formatTime(durationSeconds)
    }
}

@Model
final class Playlist {
    @Attribute(.unique) var id: UUID
    var name: String
    var notes: String
    var accentHex: String
    var coverFileName: String?
    /// Ordered list of `Track.id.uuidString`
    var trackIds: [String]
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        notes: String = "",
        accentHex: String = "#1DB954",
        coverFileName: String? = nil,
        trackIds: [String] = [],
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.notes = notes
        self.accentHex = accentHex
        self.coverFileName = coverFileName
        self.trackIds = trackIds
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var coverURL: URL? {
        coverFileName.map { MediaStorageManager.coverURL(for: $0) }
    }

    func orderedTracks(from allTracks: [Track]) -> [Track] {
        let lookup = Dictionary(uniqueKeysWithValues: allTracks.map { ($0.id.uuidString, $0) })
        return trackIds.compactMap { lookup[$0] }
    }
}

@Model
final class CustomEQPreset {
    @Attribute(.unique) var id: UUID
    var name: String
    /// 10 band values in dB (`-12...12`)
    var gains: [Float]
    var reverbMix: Float
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        gains: [Float],
        reverbMix: Float = 0,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.gains = gains.count == 10 ? gains : Array(repeating: 0, count: 10)
        self.reverbMix = reverbMix
        self.createdAt = createdAt
    }
}

@Model
final class ImportRecord {
    @Attribute(.unique) var id: UUID
    var title: String
    var sourceRaw: String
    var originalURL: String?
    var success: Bool
    var message: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        source: ImportSource,
        originalURL: String? = nil,
        success: Bool,
        message: String = "",
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.sourceRaw = source.rawValue
        self.originalURL = originalURL
        self.success = success
        self.message = message
        self.createdAt = createdAt
    }

    var source: ImportSource {
        ImportSource(rawValue: sourceRaw) ?? .files
    }
}
