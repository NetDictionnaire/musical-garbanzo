import Foundation
import SwiftUI

enum BackgroundMode: String, Codable, CaseIterable, Identifiable {
    case autoColor = "Auto"
    case customColor = "Couleur"
    case image = "Image"
    case gif = "GIF"
    case video = "Vidéo"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .autoColor: return "sparkles"
        case .customColor: return "paintpalette.fill"
        case .image: return "photo.fill"
        case .gif: return "photo.stack.fill"
        case .video: return "video.fill"
        }
    }
}

enum RepeatMode: String, Codable, CaseIterable, Identifiable {
    case off = "Désactivé"
    case all = "Tout"
    case one = "Un titre"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .off: return "repeat"
        case .all: return "repeat"
        case .one: return "repeat.1"
        }
    }

    var next: RepeatMode {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }
}

enum SpeedPreset: Double, CaseIterable, Identifiable {
    case x075 = 0.75
    case x090 = 0.90
    case x100 = 1.00
    case x115 = 1.15
    case x125 = 1.25
    case x150 = 1.50

    var id: Double { rawValue }

    var label: String {
        switch self {
        case .x075: return "0.75x"
        case .x090: return "0.9x"
        case .x100: return "1x"
        case .x115: return "1.15x"
        case .x125: return "1.25x"
        case .x150: return "1.5x"
        }
    }

    var subtitle: String {
        switch self {
        case .x075: return "Slow"
        case .x090: return "Chill"
        case .x100: return "Normal"
        case .x115: return "Boost"
        case .x125: return "Fast"
        case .x150: return "Hyper"
        }
    }
}

/// Standard 10-band ISO equalizer frequencies in Hz.
enum EQFrequencies {
    static let bands: [Float] = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    static let labels: [String] = ["32", "64", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    static let minGain: Float = -12
    static let maxGain: Float = 12
}

enum EQPresetType: String, Codable, CaseIterable, Identifiable {
    case flat = "Flat"
    case bassBoost = "Bass Boost"
    case vocalBright = "Vocal Bright"
    case deepBass = "Deep Bass"
    case slowedReverb = "Slowed + Reverb"
    case nightcoreBright = "Nightcore Bright"
    case car = "Car"
    case earbuds = "Earbuds"
    case speaker = "Speaker"
    case custom = "Custom"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .flat: return "slider.horizontal.3"
        case .bassBoost: return "speaker.wave.3.fill"
        case .vocalBright: return "mic.fill"
        case .deepBass: return "waveform.path.ecg"
        case .slowedReverb: return "moon.stars.fill"
        case .nightcoreBright: return "sparkles"
        case .car: return "car.fill"
        case .earbuds: return "airpodspro"
        case .speaker: return "hifispeaker.fill"
        case .custom: return "dial.medium.fill"
        }
    }

    var accentHex: String {
        switch self {
        case .flat: return "#8E9BB0"
        case .bassBoost: return "#FF6B35"
        case .vocalBright: return "#38BDF8"
        case .deepBass: return "#A855F7"
        case .slowedReverb: return "#6366F1"
        case .nightcoreBright: return "#EC4899"
        case .car: return "#F59E0B"
        case .earbuds: return "#1DB954"
        case .speaker: return "#14B8A6"
        case .custom: return "#FFD60A"
        }
    }

    /// 10-band gain values (dB) matching `EQFrequencies.bands`.
    var gains: [Float] {
        switch self {
        case .flat:
            return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        case .bassBoost:
            return [6, 5.5, 4, 2, 0, 0, 0.5, 1, 1.5, 1]
        case .vocalBright:
            return [-2, -1.5, -1, 0, 2, 4, 5, 4.5, 3, 2]
        case .deepBass:
            return [9, 7.5, 5, 1.5, -1, -1.5, -0.5, 0, 0.5, 0]
        case .slowedReverb:
            return [4.5, 4, 3, 1.5, 0, -1, -2, -2.5, -3, -3.5]
        case .nightcoreBright:
            return [1.5, 1, 0, 0, 1, 2.5, 4, 5.5, 6.5, 6]
        case .car:
            return [5, 4.5, 2.5, -1, -1.5, 1, 2.5, 3, 2.5, 1.5]
        case .earbuds:
            return [3.5, 3, 1.5, 0, -0.5, 0.5, 2, 3, 3.5, 2.5]
        case .speaker:
            return [4, 3.5, 2, 0.5, 1, 2, 2.5, 2, 1.5, 1]
        case .custom:
            return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        }
    }

    var defaultReverbMix: Float {
        switch self {
        case .slowedReverb: return 42
        case .nightcoreBright: return 10
        default: return 0
        }
    }

    var descriptionFR: String {
        switch self {
        case .flat: return "Son neutre et fidèle à l'original."
        case .bassBoost: return "Basses percutantes sans écraser la voix."
        case .vocalBright: return "Voix cristallines et présence renforcée."
        case .deepBass: return "Sub-basses profondes pour gros beats."
        case .slowedReverb: return "Ambiance chaude, planante + réverbération."
        case .nightcoreBright: return "Aigus brillants et punch dynamique."
        case .car: return "Optimisé pour compenser le bruit en voiture."
        case .earbuds: return "Courbe équilibrée en V pour écouteurs."
        case .speaker: return "Plus de corps et de clarté sur enceinte."
        case .custom: return "Tes réglages manuels sur les 10 bandes."
        }
    }
}

enum ImportSource: String, Codable, CaseIterable, Identifiable {
    case files = "Fichiers"
    case photos = "Photos"
    case tiktok = "TikTok"
    case instagram = "Instagram"
    case youtube = "YouTube"
    case youtubeShorts = "YouTube Shorts"
    case directURL = "Lien direct"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .files: return "folder.fill"
        case .photos: return "photo.on.rectangle.angled"
        case .tiktok: return "music.note"
        case .instagram: return "camera.fill"
        case .youtube: return "play.rectangle.fill"
        case .youtubeShorts: return "bolt.fill"
        case .directURL: return "link"
        }
    }

    var accentHex: String {
        switch self {
        case .files: return "#4F8CFF"
        case .photos: return "#30D158"
        case .tiktok: return "#00F2EA"
        case .instagram: return "#E1306C"
        case .youtube, .youtubeShorts: return "#FF3B30"
        case .directURL: return "#A855F7"
        }
    }

    static func detect(from urlString: String) -> ImportSource {
        let lower = urlString.lowercased()
        if lower.contains("tiktok.com") { return .tiktok }
        if lower.contains("instagram.com") || lower.contains("instagr.am") { return .instagram }
        if lower.contains("youtube.com/shorts") { return .youtubeShorts }
        if lower.contains("youtube.com") || lower.contains("youtu.be") { return .youtube }
        return .directURL
    }

    var requiresExtractorAPI: Bool {
        switch self {
        case .tiktok, .instagram, .youtube, .youtubeShorts: return true
        case .files, .photos, .directURL: return false
        }
    }
}

enum AudioExportFormat: String, CaseIterable, Identifiable {
    case mp3 = "mp3"
    case wav = "wav"
    case opus = "opus"
    case ogg = "ogg"
    case best = "best"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .mp3: return "MP3 (universel)"
        case .wav: return "WAV (sans perte)"
        case .opus: return "Opus (compact HQ)"
        case .ogg: return "OGG"
        case .best: return "Meilleure source"
        }
    }
}

enum VisualizerStyle: String, Codable, CaseIterable, Identifiable {
    case off = "Désactivé"
    case radialBars = "Lignes"
    case mirroredBars = "Miroir"
    case continuousWave = "Continue"
    case dualRing = "Double anneau"
    case dottedOrbit = "Points"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .off: return "circle.dashed"
        case .radialBars: return "sun.max"
        case .mirroredBars: return "waveform.circle"
        case .continuousWave: return "circle.hexagonpath"
        case .dualRing: return "target"
        case .dottedOrbit: return "ellipsis.circle"
        }
    }

    var descriptionFR: String {
        switch self {
        case .off: return "Aucun cercle réactif."
        case .radialBars: return "Barres séparées rayonnantes autour du rond."
        case .mirroredBars: return "Barres symétriques dedans et dehors."
        case .continuousWave: return "Onde continue fluide et organique."
        case .dualRing: return "Anneau lumineux + traits séparés."
        case .dottedOrbit: return "Perles lumineuses réactives en orbite."
        }
    }
}

enum VisualizerPlacement: String, Codable, CaseIterable, Identifiable {
    case around = "Autour"
    case overlay = "Sur l'image"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .around: return "circle.circle"
        case .overlay: return "square.stack.3d.up"
        }
    }
}

enum VisualizerArtworkShape: String, Codable, CaseIterable, Identifiable {
    case circle = "Rond"
    case roundedSquare = "Arrondi"

    var id: String { rawValue }
}

enum PresetMoodTag: String, CaseIterable, Identifiable {
    case gym = "Gym"
    case night = "Nuit"
    case car = "Voiture"
    case slowed = "Slowed"
    case chill = "Chill"
    case hype = "Hype"
    case focus = "Focus"
    case party = "Soirée"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .gym: return "figure.strengthtraining.traditional"
        case .night: return "moon.stars.fill"
        case .car: return "car.fill"
        case .slowed: return "hourglass"
        case .chill: return "leaf.fill"
        case .hype: return "flame.fill"
        case .focus: return "headphones"
        case .party: return "sparkles"
        }
    }

    var hex: String {
        switch self {
        case .gym: return "#EF4444"
        case .night: return "#6366F1"
        case .car: return "#F59E0B"
        case .slowed: return "#8B5CF6"
        case .chill: return "#10B981"
        case .hype: return "#F97316"
        case .focus: return "#0EA5E9"
        case .party: return "#EC4899"
        }
    }
}

struct EffectiveVisualizerConfig {
    let style: VisualizerStyle
    let placement: VisualizerPlacement
    let shape: VisualizerArtworkShape
    let colorHex: String
    let sensitivity: Double
    let thickness: Double
    let glow: Double

    static func resolve(for track: Track?) -> EffectiveVisualizerConfig {
        let s = PlayerSettings.shared
        guard let track else {
            return EffectiveVisualizerConfig(
                style: s.visualizerStyle,
                placement: s.visualizerPlacement,
                shape: s.visualizerShape,
                colorHex: s.visualizerColorHex,
                sensitivity: s.visualizerSensitivity,
                thickness: s.visualizerThickness,
                glow: s.visualizerGlow
            )
        }
        return EffectiveVisualizerConfig(
            style: track.preferredVisualizerStyleRaw.flatMap { VisualizerStyle(rawValue: $0) } ?? s.visualizerStyle,
            placement: track.preferredVisualizerPlacementRaw.flatMap { VisualizerPlacement(rawValue: $0) } ?? s.visualizerPlacement,
            shape: track.preferredVisualizerShapeRaw.flatMap { VisualizerArtworkShape(rawValue: $0) } ?? s.visualizerShape,
            colorHex: track.preferredVisualizerColorHex ?? s.visualizerColorHex,
            sensitivity: track.preferredVisualizerSensitivity ?? s.visualizerSensitivity,
            thickness: track.preferredVisualizerThickness ?? s.visualizerThickness,
            glow: track.preferredVisualizerGlow ?? s.visualizerGlow
        )
    }
}

enum LyricsFontStyle: String, Codable, CaseIterable, Identifiable {
    case modern = "Moderne"
    case rounded = "Arrondi"
    case serif = "Éditorial"
    case mono = "Machine"
    case avenir = "Géométrique"
    case georgia = "Cinéma"

    var id: String { rawValue }

    func swiftUIFont(size: CGFloat, isActive: Bool) -> Font {
        let weight: Font.Weight = isActive ? .heavy : .semibold
        switch self {
        case .modern:
            return .system(size: size, weight: weight, design: .default)
        case .rounded:
            return .system(size: size, weight: weight, design: .rounded)
        case .serif:
            return .system(size: size, weight: weight, design: .serif)
        case .mono:
            return .system(size: max(14, size - 2), weight: weight, design: .monospaced)
        case .avenir:
            return .custom(isActive ? "AvenirNext-Heavy" : "AvenirNext-DemiBold", size: size)
        case .georgia:
            return .custom(isActive ? "Georgia-Bold" : "Georgia", size: size)
        }
    }
}

enum LyricsBackgroundStyle: String, Codable, CaseIterable, Identifiable {
    case karaokePulse = "Karaoké pulsant"
    case trackColor = "Couleur du son"
    case oledBlack = "Noir OLED"
    case appTheme = "Thème de l'app"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .karaokePulse: return "sparkles"
        case .trackColor: return "paintpalette.fill"
        case .oledBlack: return "moon.fill"
        case .appTheme: return "circle.lefthalf.filled"
        }
    }

    var prefersLightInk: Bool {
        switch self {
        case .karaokePulse, .oledBlack: return true
        case .trackColor, .appTheme: return false // dynamically computed
        }
    }
}

struct EffectiveLyricsStyle {
    let font: LyricsFontStyle
    let scale: Double
    let background: LyricsBackgroundStyle
    let centered: Bool

    static func resolve(for track: Track) -> EffectiveLyricsStyle {
        let s = PlayerSettings.shared
        return EffectiveLyricsStyle(
            font: track.lyricsFontStyleRaw.flatMap { LyricsFontStyle(rawValue: $0) } ?? s.lyricsFontStyle,
            scale: track.lyricsFontScale ?? s.lyricsFontScale,
            background: track.lyricsBackgroundRaw.flatMap { LyricsBackgroundStyle(rawValue: $0) } ?? s.lyricsBackgroundStyle,
            centered: track.lyricsCentered ?? s.lyricsCentered
        )
    }
}
