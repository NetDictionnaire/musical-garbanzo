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
    }
}
