import Foundation
import Observation
import SwiftUI
import UIKit

enum ThemeAppearanceMode: String, CaseIterable, Identifiable {
    case light = "Clair"
    case dark = "Sombre"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme {
        self == .light ? .light : .dark
    }
}

struct ThemeBackgroundPreset: Identifiable, Hashable {
    let id: String
    let name: String
    let hex: String
    let accentHex: String
    let isDark: Bool
}

@Observable
final class ThemeManager {
    static let shared = ThemeManager()

    private let defaults = UserDefaults.standard
    private var isLoading = false

    static let presets: [ThemeBackgroundPreset] = [
        // Light presets (first matches uploaded reference screenshot)
        ThemeBackgroundPreset(id: "white", name: "Blanc", hex: "#FAFAFC", accentHex: "#151822", isDark: false),
        ThemeBackgroundPreset(id: "pearl", name: "Gris clair", hex: "#ECEEF2", accentHex: "#181B26", isDark: false),
        ThemeBackgroundPreset(id: "sand", name: "Sable", hex: "#F5F1E8", accentHex: "#2C241E", isDark: false),
        ThemeBackgroundPreset(id: "mint", name: "Vert doux", hex: "#EBF5EE", accentHex: "#15803D", isDark: false),
        ThemeBackgroundPreset(id: "sky", name: "Bleu doux", hex: "#EDF3FA", accentHex: "#1D4ED8", isDark: false),
        // Dark presets
        ThemeBackgroundPreset(id: "obsidian", name: "Noir", hex: "#0A0B0E", accentHex: "#1DB954", isDark: true),
        ThemeBackgroundPreset(id: "charcoal", name: "Gris foncé", hex: "#1B1E24", accentHex: "#F3F4F6", isDark: true),
        ThemeBackgroundPreset(id: "forest", name: "Vert forêt", hex: "#0F2419", accentHex: "#22C55E", isDark: true),
        ThemeBackgroundPreset(id: "emerald", name: "Vert intense", hex: "#113B2A", accentHex: "#4ADE80", isDark: true),
        ThemeBackgroundPreset(id: "slate", name: "Ardoise", hex: "#111A2B", accentHex: "#60A5FA", isDark: true),
        ThemeBackgroundPreset(id: "burgundy", name: "Bordeaux", hex: "#281118", accentHex: "#FB7185", isDark: true),
        ThemeBackgroundPreset(id: "plum", name: "Prune", hex: "#1F132A", accentHex: "#C084FC", isDark: true)
    ]

    static let titleColorSwatches: [String] = [
        "#151822", "#FFFFFF", "#1DB954", "#22C55E",
        "#3B82F6", "#8B5CF6", "#EC4899", "#F43F5E",
        "#F59E0B", "#EAB308", "#06B6D4", "#94A3B8"
    ]

    var appearanceModeRaw: String {
        didSet { defaults.set(appearanceModeRaw, forKey: Keys.mode); persistToFileIfReady() }
    }

    var backgroundHex: String {
        didSet { defaults.set(backgroundHex, forKey: Keys.bgHex); persistToFileIfReady() }
    }

    var accentHex: String {
        didSet { defaults.set(accentHex, forKey: Keys.accentHex); persistToFileIfReady() }
    }

    /// Optional global override for track titles across the app (empty = auto contrast)
    var globalTitleHex: String {
        didSet { defaults.set(globalTitleHex, forKey: Keys.titleHex); persistToFileIfReady() }
    }

    var appearanceMode: ThemeAppearanceMode {
        get { ThemeAppearanceMode(rawValue: appearanceModeRaw) ?? .light }
        set {
            appearanceModeRaw = newValue.rawValue
            // Snap to matching polarity preset if current background doesn't match
            if newValue == .light && isDarkBackground {
                backgroundHex = "#FAFAFC"
                accentHex = "#151822"
            } else if newValue == .dark && !isDarkBackground {
                backgroundHex = "#0A0B0E"
                accentHex = "#1DB954"
            }
        }
    }

    var colorScheme: ColorScheme {
        isDarkBackground ? .dark : .light
    }

    var backgroundColor: Color { Color(hex: backgroundHex) }
    var accentColor: Color { Color(hex: accentHex) }

    var isDarkBackground: Bool {
        backgroundColor.luminance < 0.50
    }

    var surfaceColor: Color {
        isDarkBackground
            ? backgroundColor.blended(with: .white, amount: 0.06)
            : backgroundColor.blended(with: .white, amount: 0.55)
    }

    var surfaceElevatedColor: Color {
        isDarkBackground
            ? backgroundColor.blended(with: .white, amount: 0.11)
            : backgroundColor.blended(with: .black, amount: 0.045)
    }

    var cardColor: Color {
        isDarkBackground
            ? backgroundColor.blended(with: .white, amount: 0.08)
            : .white
    }

    var borderColor: Color {
        isDarkBackground
            ? Color.white.opacity(0.11)
            : Color.black.opacity(0.08)
    }

    var textPrimaryColor: Color {
        isDarkBackground ? Color(hex: "#F5F6FA") : Color(hex: "#151822")
    }

    var textSecondaryColor: Color {
        isDarkBackground ? Color(hex: "#A0A6B8") : Color(hex: "#73798A")
    }

    var accentForegroundColor: Color {
        accentColor.luminance < 0.52 ? .white : Color(hex: "#12141C")
    }

    var buttonPrimaryBg: Color {
        isDarkBackground ? accentColor : Color(hex: "#151822")
    }

    var buttonPrimaryFg: Color {
        buttonPrimaryBg.luminance < 0.52 ? .white : Color(hex: "#12141C")
    }

    /// Signature floating mini-player capsule from reference screenshot:
    /// Deep charcoal on light backgrounds, rich elevated surface on dark backgrounds.
    var miniPlayerBackground: Color {
        isDarkBackground
            ? backgroundColor.blended(with: .white, amount: 0.12)
            : Color(hex: "#161923")
    }

    var miniPlayerPrimaryText: Color { .white }
    var miniPlayerSecondaryText: Color { Color.white.opacity(0.68) }
    var miniPlayerButtonBg: Color { .white }
    var miniPlayerButtonFg: Color { Color(hex: "#151822") }

    var globalTitleColor: Color? {
        let trimmed = globalTitleHex.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 6 else { return nil }
        return Color(hex: trimmed)
    }

    func applyPreset(_ preset: ThemeBackgroundPreset) {
        backgroundHex = preset.hex
        accentHex = preset.accentHex
        appearanceModeRaw = (preset.isDark ? ThemeAppearanceMode.dark : ThemeAppearanceMode.light).rawValue
    }

    func setCustomBackground(_ color: Color) {
        backgroundHex = color.toHex
        appearanceModeRaw = (color.luminance < 0.50 ? ThemeAppearanceMode.dark : ThemeAppearanceMode.light).rawValue
    }

    func resolvedTitleColor(for track: Track, onMediaBackground: Bool = false) -> Color {
        if let hex = track.titleColorHex?.trimmingCharacters(in: .whitespacesAndNewlines), hex.count >= 6 {
            return Color(hex: hex)
        }
        if let global = globalTitleColor {
            return global
        }
        return onMediaBackground ? .white : textPrimaryColor
    }

    func resetToReferenceLight() {
        appearanceModeRaw = ThemeAppearanceMode.light.rawValue
        backgroundHex = "#FAFAFC"
        accentHex = "#151822"
        globalTitleHex = ""
    }

    private enum Keys {
        static let mode = "pw_theme_mode"
        static let bgHex = "pw_theme_bg_hex"
        static let accentHex = "pw_theme_accent_hex"
        static let titleHex = "pw_theme_title_hex"
    }

    func toDTO() -> PulseWaveThemeSettingsDTO {
        PulseWaveThemeSettingsDTO(
            appearanceModeRaw: appearanceModeRaw,
            backgroundHex: backgroundHex,
            accentHex: accentHex,
            globalTitleHex: globalTitleHex
        )
    }

    func applyDTO(_ dto: PulseWaveThemeSettingsDTO) {
        isLoading = true
        appearanceModeRaw = dto.appearanceModeRaw
        backgroundHex = dto.backgroundHex
        accentHex = dto.accentHex
        globalTitleHex = dto.globalTitleHex
        isLoading = false
        persistToFile()
    }

    private func persistToFileIfReady() {
        guard !isLoading else { return }
        persistToFile()
    }

    private func persistToFile() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(toDTO()) else { return }
        try? data.write(to: PulseWaveBackupManager.themeSettingsURL, options: .atomic)
    }

    private static func loadFromFile() -> PulseWaveThemeSettingsDTO? {
        guard let data = try? Data(contentsOf: PulseWaveBackupManager.themeSettingsURL) else { return nil }
        return try? JSONDecoder().decode(PulseWaveThemeSettingsDTO.self, from: data)
    }

    private init() {
        self.isLoading = true
        if let dto = Self.loadFromFile() {
            self.appearanceModeRaw = dto.appearanceModeRaw
            self.backgroundHex = dto.backgroundHex
            self.accentHex = dto.accentHex
            self.globalTitleHex = dto.globalTitleHex
        } else {
            self.appearanceModeRaw = defaults.string(forKey: Keys.mode) ?? ThemeAppearanceMode.light.rawValue
            self.backgroundHex = defaults.string(forKey: Keys.bgHex) ?? "#FAFAFC"
            self.accentHex = defaults.string(forKey: Keys.accentHex) ?? "#151822"
            self.globalTitleHex = defaults.string(forKey: Keys.titleHex) ?? ""
        }
        self.isLoading = false
        persistToFile()
    }
}
