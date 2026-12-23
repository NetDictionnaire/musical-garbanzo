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
    }
}
