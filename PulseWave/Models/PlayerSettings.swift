import Foundation
import Observation

@Observable
final class PlayerSettings {
    static let shared = PlayerSettings()

    private let defaults = UserDefaults.standard

    var playbackSpeed: Double {
        didSet {
            let clamped = max(0.5, min(2.0, playbackSpeed))
            if clamped != playbackSpeed { playbackSpeed = clamped; return }
            defaults.set(playbackSpeed, forKey: Keys.speed)
        }
    }

    /// When true, pitch stays natural when changing speed (`AVAudioUnitTimePitch.rate`).
    /// When false, speed shifts pitch like vinyl / true slowed+reverb / nightcore!
    var preservePitch: Bool {
        didSet { defaults.set(preservePitch, forKey: Keys.preservePitch) }
    }

    var selectedEQPresetRaw: String {
        didSet { defaults.set(selectedEQPresetRaw, forKey: Keys.eqPreset) }
    }

    var customEQGains: [Float] {
        didSet { defaults.set(customEQGains, forKey: Keys.customGains) }
    }

    var reverbMix: Float {
        didSet {
            let clamped = max(0, min(80, reverbMix))
            if clamped != reverbMix { reverbMix = clamped; return }
            defaults.set(reverbMix, forKey: Keys.reverbMix)
        }
    }

    var autoCrossfadeEnabled: Bool {
        didSet { defaults.set(autoCrossfadeEnabled, forKey: Keys.autoCrossfade) }
    }

    var crossfadeDuration: Double {
        didSet {
            let clamped = max(1, min(12, crossfadeDuration))
            if clamped != crossfadeDuration { crossfadeDuration = clamped; return }
            defaults.set(crossfadeDuration, forKey: Keys.crossfadeDuration)
        }
    }

    var cobaltBaseURL: String {
        didSet { defaults.set(cobaltBaseURL.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Keys.cobaltURL) }
    }

    var importAudioFormatRaw: String {
        didSet { defaults.set(importAudioFormatRaw, forKey: Keys.importFormat) }
    }

    var importAudioBitrate: String {
        didSet { defaults.set(importAudioBitrate, forKey: Keys.importBitrate) }
    }

    var rememberTrackSpeed: Bool {
        didSet { defaults.set(rememberTrackSpeed, forKey: Keys.rememberTrackSpeed) }
    }

    // Reactive Circular Visualizer preferences
    var visualizerStyleRaw: String {
        didSet { defaults.set(visualizerStyleRaw, forKey: Keys.visualizerStyle) }
    }

    var visualizerPlacementRaw: String {
        didSet { defaults.set(visualizerPlacementRaw, forKey: Keys.visualizerPlacement) }
    }

    var visualizerShapeRaw: String {
        didSet { defaults.set(visualizerShapeRaw, forKey: Keys.visualizerShape) }
    }

    /// Empty string = Auto (follows contrast / track accent)
    var visualizerColorHex: String {
        didSet { defaults.set(visualizerColorHex, forKey: Keys.visualizerColor) }
    }

    var visualizerSensitivity: Double {
        didSet {
            let clamped = max(0.4, min(2.5, visualizerSensitivity))
            if clamped != visualizerSensitivity { visualizerSensitivity = clamped; return }
            defaults.set(visualizerSensitivity, forKey: Keys.visualizerSensitivity)
        }
    }

    var visualizerThickness: Double {
        didSet {
            let clamped = max(0.5, min(2.2, visualizerThickness))
            if clamped != visualizerThickness { visualizerThickness = clamped; return }
            defaults.set(visualizerThickness, forKey: Keys.visualizerThickness)
        }
    }

    var visualizerGlow: Double {
        didSet {
            let clamped = max(0.0, min(1.0, visualizerGlow))
            if clamped != visualizerGlow { visualizerGlow = clamped; return }
            defaults.set(visualizerGlow, forKey: Keys.visualizerGlow)
        }
    }

    var autoDJTransitionDuration: Double {
        didSet {
            let clamped = max(2.0, min(16.0, autoDJTransitionDuration))
            if clamped != autoDJTransitionDuration { autoDJTransitionDuration = clamped; return }
            defaults.set(autoDJTransitionDuration, forKey: Keys.autoDJDuration)
        }
    }

    var clipboardDetectionEnabled: Bool {
        didSet { defaults.set(clipboardDetectionEnabled, forKey: Keys.clipboardDetect) }
    }

    var autoApplyTrackProfiles: Bool {
        didSet { defaults.set(autoApplyTrackProfiles, forKey: Keys.autoApplyProfiles) }
    }

    // 8D Spatial Auto-Pan Audio
    var audio8DEnabled: Bool {
        didSet { defaults.set(audio8DEnabled, forKey: Keys.audio8DEnabled) }
    }

    /// Rotation frequency in Hz (`0.06` slow -> `0.35` fast)
    var audio8DSpeed: Double {
        didSet {
            let clamped = max(0.06, min(0.35, audio8DSpeed))
            if clamped != audio8DSpeed { audio8DSpeed = clamped; return }
            defaults.set(audio8DSpeed, forKey: Keys.audio8DSpeed)
        }
    }

    /// Stereo sweep width (`0.2...1.0`)
    var audio8DWidth: Double {
        didSet {
            let clamped = max(0.2, min(1.0, audio8DWidth))
            if clamped != audio8DWidth { audio8DWidth = clamped; return }
            defaults.set(audio8DWidth, forKey: Keys.audio8DWidth)
        }
    }

    var karaokePulseEnabled: Bool {
        didSet { defaults.set(karaokePulseEnabled, forKey: Keys.karaokePulse) }
    }

    // Global Lyrics typography & background preferences
    var lyricsFontStyleRaw: String {
        didSet { defaults.set(lyricsFontStyleRaw, forKey: Keys.lyricsFontStyle) }
    }

    var lyricsFontScale: Double {
        didSet {
            let clamped = max(0.8, min(1.45, lyricsFontScale))
            if clamped != lyricsFontScale { lyricsFontScale = clamped; return }
            defaults.set(lyricsFontScale, forKey: Keys.lyricsFontScale)
        }
    }

    var lyricsBackgroundRaw: String {
        didSet { defaults.set(lyricsBackgroundRaw, forKey: Keys.lyricsBackground) }
    }

    var lyricsCentered: Bool {
        didSet { defaults.set(lyricsCentered, forKey: Keys.lyricsCentered) }
    }

    var lyricsFontStyle: LyricsFontStyle {
        get { LyricsFontStyle(rawValue: lyricsFontStyleRaw) ?? .modern }
        set { lyricsFontStyleRaw = newValue.rawValue }
    }

    var lyricsBackgroundStyle: LyricsBackgroundStyle {
        get { LyricsBackgroundStyle(rawValue: lyricsBackgroundRaw) ?? (karaokePulseEnabled ? .karaokePulse : .appTheme) }
        set { lyricsBackgroundRaw = newValue.rawValue }
    }

    var visualizerStyle: VisualizerStyle {
        get { VisualizerStyle(rawValue: visualizerStyleRaw) ?? .radialBars }
        set { visualizerStyleRaw = newValue.rawValue }
    }

    var visualizerPlacement: VisualizerPlacement {
        get { VisualizerPlacement(rawValue: visualizerPlacementRaw) ?? .around }
        set { visualizerPlacementRaw = newValue.rawValue }
    }

    var visualizerShape: VisualizerArtworkShape {
        get { VisualizerArtworkShape(rawValue: visualizerShapeRaw) ?? .circle }
        set { visualizerShapeRaw = newValue.rawValue }
    }

    var selectedEQPreset: EQPresetType {
        get { EQPresetType(rawValue: selectedEQPresetRaw) ?? .flat }
        set { selectedEQPresetRaw = newValue.rawValue }
    }

    var importAudioFormat: AudioExportFormat {
        get { AudioExportFormat(rawValue: importAudioFormatRaw) ?? .mp3 }
        set { importAudioFormatRaw = newValue.rawValue }
    }

    private enum Keys {
        static let speed = "pw_speed"
        static let preservePitch = "pw_preserve_pitch"
        static let eqPreset = "pw_eq_preset"
        static let customGains = "pw_custom_gains"
        static let reverbMix = "pw_reverb_mix"
        static let autoCrossfade = "pw_auto_crossfade"
        static let crossfadeDuration = "pw_crossfade_duration"
        static let cobaltURL = "pw_cobalt_url"
        static let importFormat = "pw_import_format"
        static let importBitrate = "pw_import_bitrate"
        static let rememberTrackSpeed = "pw_remember_track_speed"
        static let visualizerStyle = "pw_visualizer_style"
        static let visualizerPlacement = "pw_visualizer_placement"
        static let visualizerShape = "pw_visualizer_shape"
        static let visualizerColor = "pw_visualizer_color"
        static let visualizerSensitivity = "pw_visualizer_sensitivity"
        static let visualizerThickness = "pw_visualizer_thickness"
        static let visualizerGlow = "pw_visualizer_glow"
        static let autoDJDuration = "pw_autodj_duration"
        static let clipboardDetect = "pw_clipboard_detect"
        static let autoApplyProfiles = "pw_auto_apply_profiles"
        static let audio8DEnabled = "pw_8d_enabled"
        static let audio8DSpeed = "pw_8d_speed"
        static let audio8DWidth = "pw_8d_width"
        static let karaokePulse = "pw_karaoke_pulse"
        static let lyricsFontStyle = "pw_lyrics_font_style"
        static let lyricsFontScale = "pw_lyrics_font_scale"
        static let lyricsBackground = "pw_lyrics_background"
        static let lyricsCentered = "pw_lyrics_centered"
    }

    private init() {
        let savedSpeed = defaults.double(forKey: Keys.speed)
        self.playbackSpeed = savedSpeed > 0 ? savedSpeed : 1.0
        self.preservePitch = defaults.object(forKey: Keys.preservePitch) == nil ? true : defaults.bool(forKey: Keys.preservePitch)
        self.selectedEQPresetRaw = defaults.string(forKey: Keys.eqPreset) ?? EQPresetType.flat.rawValue
        if let arr = defaults.array(forKey: Keys.customGains) as? [NSNumber], arr.count == 10 {
            self.customEQGains = arr.map { $0.floatValue }
        } else {
            self.customEQGains = Array(repeating: 0, count: 10)
        }
        self.reverbMix = defaults.object(forKey: Keys.reverbMix) == nil ? 0 : defaults.float(forKey: Keys.reverbMix)
        self.autoCrossfadeEnabled = defaults.bool(forKey: Keys.autoCrossfade)
        let savedCF = defaults.double(forKey: Keys.crossfadeDuration)
        self.crossfadeDuration = savedCF > 0 ? savedCF : 4.0
        self.cobaltBaseURL = defaults.string(forKey: Keys.cobaltURL) ?? ""
        self.importAudioFormatRaw = defaults.string(forKey: Keys.importFormat) ?? AudioExportFormat.mp3.rawValue
        self.importAudioBitrate = defaults.string(forKey: Keys.importBitrate) ?? "320"
        self.rememberTrackSpeed = defaults.bool(forKey: Keys.rememberTrackSpeed)
        self.visualizerStyleRaw = defaults.string(forKey: Keys.visualizerStyle) ?? VisualizerStyle.radialBars.rawValue
        self.visualizerPlacementRaw = defaults.string(forKey: Keys.visualizerPlacement) ?? VisualizerPlacement.around.rawValue
        self.visualizerShapeRaw = defaults.string(forKey: Keys.visualizerShape) ?? VisualizerArtworkShape.circle.rawValue
        self.visualizerColorHex = defaults.string(forKey: Keys.visualizerColor) ?? ""
        let savedSens = defaults.double(forKey: Keys.visualizerSensitivity)
        self.visualizerSensitivity = savedSens > 0 ? savedSens : 1.0
        let savedThick = defaults.double(forKey: Keys.visualizerThickness)
        self.visualizerThickness = savedThick > 0 ? savedThick : 1.0
        self.visualizerGlow = defaults.object(forKey: Keys.visualizerGlow) == nil ? 0.35 : defaults.double(forKey: Keys.visualizerGlow)
        let savedAutoDJ = defaults.double(forKey: Keys.autoDJDuration)
        self.autoDJTransitionDuration = savedAutoDJ > 0 ? savedAutoDJ : 6.0
        self.clipboardDetectionEnabled = defaults.object(forKey: Keys.clipboardDetect) == nil ? true : defaults.bool(forKey: Keys.clipboardDetect)
        self.autoApplyTrackProfiles = defaults.object(forKey: Keys.autoApplyProfiles) == nil ? true : defaults.bool(forKey: Keys.autoApplyProfiles)
        self.audio8DEnabled = defaults.bool(forKey: Keys.audio8DEnabled)
        let saved8DSpeed = defaults.double(forKey: Keys.audio8DSpeed)
        self.audio8DSpeed = saved8DSpeed > 0 ? saved8DSpeed : 0.14
        let saved8DWidth = defaults.double(forKey: Keys.audio8DWidth)
        self.audio8DWidth = saved8DWidth > 0 ? saved8DWidth : 0.92
        self.karaokePulseEnabled = defaults.object(forKey: Keys.karaokePulse) == nil ? true : defaults.bool(forKey: Keys.karaokePulse)
        self.lyricsFontStyleRaw = defaults.string(forKey: Keys.lyricsFontStyle) ?? LyricsFontStyle.modern.rawValue
        let savedLyricsScale = defaults.double(forKey: Keys.lyricsFontScale)
        self.lyricsFontScale = savedLyricsScale > 0 ? savedLyricsScale : 1.0
        self.lyricsBackgroundRaw = defaults.string(forKey: Keys.lyricsBackground) ?? LyricsBackgroundStyle.karaokePulse.rawValue
        self.lyricsCentered = defaults.bool(forKey: Keys.lyricsCentered)
    }
}
