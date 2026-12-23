import SwiftUI

struct VisualizerSettingsSheet: View {
    let track: Track?
    @Environment(\.dismiss) private var dismiss
    @Environment(AudioEngineManager.self) private var audio
    @State private var settings = PlayerSettings.shared
    @State private var theme = ThemeManager.shared
    @State private var customColor: Color = Color(hex: "#1DB954")

    private let colorSwatches: [String] = [
        "#151822", "#FFFFFF", "#1DB954", "#22C55E",
        "#06B6D4", "#3B82F6", "#8B5CF6", "#EC4899",
        "#F43F5E", "#F59E0B", "#EAB308", "#94A3B8"
    ]

    private var previewColor: Color {
        let hex = settings.visualizerColorHex.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.count >= 6 { return Color(hex: hex) }
        if let track { return Color(hex: track.backgroundColorHex) }
        return AppTheme.isDark ? .white : Color(hex: "#151822")
    }

    private var previewLevels: [Float] {
        if audio.isPlaying && audio.spectrumLevels.contains(where: { $0 > 0.05 }) {
            return audio.spectrumLevels
        }
        // Static lively demo wave when paused so user can see every style clearly
        return (0..<64).map { i in
            let t = Float(i) / 64.0 * Float.pi * 2
            let wave = 0.45 + 0.35 * sin(t * 3.0) + 0.20 * cos(t * 7.0)
            return max(0.10, min(0.95, wave))
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Live preview of the circular visualizer
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(AppTheme.surfaceElevated)
                            .frame(height: 220)
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(AppTheme.border, lineWidth: 1)
                            )

                        if settings.visualizerPlacement == .around {
                            CircularVisualizerView(
                                levels: previewLevels,
                                bassLevel: audio.isPlaying ? audio.bassLevel : 0.25,
                                style: settings.visualizerStyle,
                                color: previewColor,
                                innerRadius: 56,
                                maxBarLength: 38,
                                isOverlay: false
                            )
                            .frame(width: 210, height: 210)
                        }

                        if let track {
                            ArtworkView(
                                track: track,
                                size: settings.visualizerShape == .circle ? 104 : 96,
                                cornerRadius: settings.visualizerShape == .circle ? 52 : 20
                            )
                            .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
                        } else {
                            Circle()
                                .fill(AppTheme.card)
                                .frame(width: 100, height: 100)
                                .overlay(Image(systemName: "music.note").font(.title).foregroundStyle(AppTheme.textSecondary))
                        }

                        if settings.visualizerPlacement == .overlay {
                            CircularVisualizerView(
                                levels: previewLevels,
                                bassLevel: audio.isPlaying ? audio.bassLevel : 0.25,
                                style: settings.visualizerStyle,
                                color: previewColor,
                                innerRadius: 42,
                                maxBarLength: 32,
                                isOverlay: true
                            )
                            .frame(width: 180, height: 180)
                        }
                    }

                    // Styles grid
                    VStack(alignment: .leading, spacing: 12) {
                        Text("STYLE DU CERCLE RÉACTIF")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(VisualizerStyle.allCases) { style in
                                let active = settings.visualizerStyle == style
                                Button {
                                    settings.visualizerStyle = style
                                    HapticManager.selection()
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: style.icon)
                                            .font(.subheadline.weight(.bold))
                                        Text(style.rawValue)
                                            .font(.subheadline.weight(.bold))
                                        Spacer()
                                    }
                                    .foregroundStyle(active ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 12)
                                    .background(
                                        active ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated,
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(active ? Color.clear : AppTheme.border, lineWidth: 0.8)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text(settings.visualizerStyle.descriptionFR)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .pulseCard(elevated: true)

                    // Placement & Artwork Shape
                    VStack(alignment: .leading, spacing: 12) {
                        Text("POSITION & FORME DE L'IMAGE")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        Picker("Position", selection: $settings.visualizerPlacementRaw) {
                            ForEach(VisualizerPlacement.allCases) { p in
                                Text(p.rawValue).tag(p.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: settings.visualizerPlacementRaw) { _, _ in HapticManager.selection() }

                        Picker("Image", selection: $settings.visualizerShapeRaw) {
                            ForEach(VisualizerArtworkShape.allCases) { s in
                                Text(s.rawValue).tag(s.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: settings.visualizerShapeRaw) { _, _ in HapticManager.selection() }
                    }
                    .pulseCard(elevated: true)

                    // Color swatches + ColorPicker
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("COULEUR DU CERCLE")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(AppTheme.textSecondary)
                            Spacer()
                            if !settings.visualizerColorHex.isEmpty {
                                Button("Auto") {
                                    settings.visualizerColorHex = ""
                                    HapticManager.selection()
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.accent)
                            }
                        }

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                            ForEach(colorSwatches, id: \.self) { hex in
                                let selected = settings.visualizerColorHex.uppercased() == hex.uppercased()
                                Button {
                                    settings.visualizerColorHex = hex
                                    customColor = Color(hex: hex)
                                    HapticManager.selection()
                                } label: {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 34, height: 34)
                                        .overlay(Circle().strokeBorder(AppTheme.border, lineWidth: 1))
                                        .overlay(
                                            Circle().strokeBorder(AppTheme.accent, lineWidth: selected ? 2.5 : 0)
                                                .padding(-3)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        ColorPicker("Couleur libre", selection: $customColor, supportsOpacity: false)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.textPrimary)
                            .onChange(of: customColor) { _, newColor in
                                settings.visualizerColorHex = newColor.toHex
                            }
                    }
                    .pulseCard(elevated: true)
                }
                .padding(16)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Cercle audio réactif")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                        .fontWeight(.bold)
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear {
                if settings.visualizerColorHex.count >= 6 {
                    customColor = Color(hex: settings.visualizerColorHex)
                } else {
                    customColor = previewColor
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }
}
