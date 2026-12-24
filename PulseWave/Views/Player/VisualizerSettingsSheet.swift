import SwiftData
import SwiftUI

struct VisualizerSettingsSheet: View {
    let track: Track?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @State private var settings = PlayerSettings.shared
    @State private var theme = ThemeManager.shared

    /// `0` = Global (all tracks), `1` = Only this track
    @State private var scope: Int = 0
    @State private var style: VisualizerStyle = .radialBars
    @State private var placement: VisualizerPlacement = .around
    @State private var shape: VisualizerArtworkShape = .circle
    @State private var colorHex: String = ""
    @State private var customColor: Color = Color(hex: "#1DB954")
    @State private var sensitivity: Double = 1.0
    @State private var thickness: Double = 1.0
    @State private var glow: Double = 0.35

    private let colorSwatches: [String] = [
        "#151822", "#FFFFFF", "#1DB954", "#22C55E",
        "#06B6D4", "#3B82F6", "#8B5CF6", "#EC4899",
        "#F43F5E", "#F59E0B", "#EAB308", "#94A3B8"
    ]

    private var previewColor: Color {
        if colorHex.count >= 6 { return Color(hex: colorHex) }
        if let track { return Color(hex: track.backgroundColorHex) }
        return AppTheme.isDark ? .white : Color(hex: "#151822")
    }

    private var previewLevels: [Float] {
        if audio.isPlaying && audio.spectrumLevels.contains(where: { $0 > 0.05 }) {
            return audio.spectrumLevels
        }
        return (0..<64).map { i in
            let t = Float(i) / 64.0 * Float.pi * 2
            let wave = 0.42 + 0.32 * sin(t * 3.0) + 0.18 * cos(t * 7.0)
            return max(0.08, min(0.95, wave))
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let track {
                        VStack(spacing: 8) {
                            Picker("Portée", selection: $scope) {
                                Text("Toute l'app").tag(0)
                                Text("Ce son seulement").tag(1)
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: scope) { _, newScope in
                                loadState(forScope: newScope)
                                HapticManager.selection()
                            }

                            if scope == 1 && track.hasCustomVisualizer {
                                Button("Revenir aux réglages globaux") {
                                    track.preferredVisualizerStyleRaw = nil
                                    track.preferredVisualizerPlacementRaw = nil
                                    track.preferredVisualizerShapeRaw = nil
                                    track.preferredVisualizerColorHex = nil
                                    track.preferredVisualizerSensitivity = nil
                                    track.preferredVisualizerThickness = nil
                                    track.preferredVisualizerGlow = nil
                                    try? context.save()
                                    PulseWaveBackupManager.scheduleAutoBackup(context: context)
                                    scope = 0
                                    loadState(forScope: 0)
                                    HapticManager.warning()
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.danger)
                            }
                        }
                    }

                    // Live preview
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(AppTheme.surfaceElevated)
                            .frame(height: 225)
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(AppTheme.border, lineWidth: 1)
                            )

                        if placement == .around {
                            CircularVisualizerView(
                                levels: previewLevels,
                                bassLevel: audio.isPlaying ? audio.bassLevel : 0.25,
                                style: style,
                                color: previewColor,
                                innerRadius: 56,
                                maxBarLength: 38,
                                sensitivity: sensitivity,
                                thickness: thickness,
                                glow: glow,
                                isOverlay: false
                            )
                            .frame(width: 215, height: 215)
                        }

                        if let track {
                            ArtworkView(
                                track: track,
                                size: shape == .circle ? 104 : 96,
                                cornerRadius: shape == .circle ? 52 : 20
                            )
                            .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
                        } else {
                            Circle()
                                .fill(AppTheme.card)
                                .frame(width: 100, height: 100)
                                .overlay(Image(systemName: "music.note").font(.title).foregroundStyle(AppTheme.textSecondary))
                        }

                        if placement == .overlay {
                            CircularVisualizerView(
                                levels: previewLevels,
                                bassLevel: audio.isPlaying ? audio.bassLevel : 0.25,
                                style: style,
                                color: previewColor,
                                innerRadius: 42,
                                maxBarLength: 30,
                                sensitivity: sensitivity,
                                thickness: thickness,
                                glow: glow,
                                isOverlay: true
                            )
                            .frame(width: 185, height: 185)
                        }
                    }

                    // Styles grid
                    VStack(alignment: .leading, spacing: 12) {
                        Text("STYLE DU CERCLE RÉACTIF")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(VisualizerStyle.allCases) { item in
                                let active = style == item
                                Button {
                                    style = item
                                    applyChanges()
                                    HapticManager.selection()
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: item.icon)
                                            .font(.subheadline.weight(.bold))
                                        Text(item.rawValue)
                                            .font(.subheadline.weight(.bold))
                                        Spacer()
                                    }
                                    .foregroundStyle(active ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 11)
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

                        Text(style.descriptionFR)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .pulseCard(elevated: true)

                    // Reactivity sliders: Sensitivity, Thickness, Glow
                    VStack(alignment: .leading, spacing: 14) {
                        Text("FINITIONS & RÉACTIVITÉ")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        sliderRow(
                            title: "Sensibilité",
                            valueText: String(format: "%.1fx", sensitivity),
                            value: $sensitivity,
                            range: 0.4...2.5
                        )

                        sliderRow(
                            title: "Épaisseur",
                            valueText: String(format: "%.1fx", thickness),
                            value: $thickness,
                            range: 0.5...2.2
                        )

                        sliderRow(
                            title: "Intensité du glow",
                            valueText: "\(Int((glow * 100).rounded()))%",
                            value: $glow,
                            range: 0.0...1.0
                        )
                    }
                    .pulseCard(elevated: true)

                    // Placement & Artwork Shape
                    VStack(alignment: .leading, spacing: 12) {
                        Text("POSITION & FORME DE L'IMAGE")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        Picker("Position", selection: $placement) {
                            ForEach(VisualizerPlacement.allCases) { p in
                                Text(p.rawValue).tag(p)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: placement) { _, _ in
                            applyChanges()
                            HapticManager.selection()
                        }

                        Picker("Image", selection: $shape) {
                            ForEach(VisualizerArtworkShape.allCases) { s in
                                Text(s.rawValue).tag(s)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: shape) { _, _ in
                            applyChanges()
                            HapticManager.selection()
                        }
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
                            if !colorHex.isEmpty {
                                Button("Auto") {
                                    colorHex = ""
                                    applyChanges()
                                    HapticManager.selection()
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.accent)
                            }
                        }

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                            ForEach(colorSwatches, id: \.self) { hex in
                                let selected = colorHex.uppercased() == hex.uppercased()
                                Button {
                                    colorHex = hex
                                    customColor = Color(hex: hex)
                                    applyChanges()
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
                                colorHex = newColor.toHex
                                applyChanges()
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
                    Button("OK") {
                        applyChanges()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear {
                if let track, track.hasCustomVisualizer {
                    scope = 1
                } else {
                    scope = 0
                }
                loadState(forScope: scope)
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    private func sliderRow(title: String, valueText: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text(valueText)
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(AppTheme.accent)
            }
            Slider(value: value, in: range)
                .tint(AppTheme.accent)
                .onChange(of: value.wrappedValue) { _, _ in
                    applyChanges()
                }
        }
    }

    private func loadState(forScope targetScope: Int) {
        if targetScope == 1, let track {
            let eff = EffectiveVisualizerConfig.resolve(for: track)
            style = eff.style
            placement = eff.placement
            shape = eff.shape
            colorHex = eff.colorHex
            sensitivity = eff.sensitivity
            thickness = eff.thickness
            glow = eff.glow
        } else {
            style = settings.visualizerStyle
            placement = settings.visualizerPlacement
            shape = settings.visualizerShape
            colorHex = settings.visualizerColorHex
            sensitivity = settings.visualizerSensitivity
            thickness = settings.visualizerThickness
            glow = settings.visualizerGlow
        }
        customColor = previewColor
    }

    private func applyChanges() {
        if scope == 1, let track {
            track.preferredVisualizerStyleRaw = style.rawValue
            track.preferredVisualizerPlacementRaw = placement.rawValue
            track.preferredVisualizerShapeRaw = shape.rawValue
            track.preferredVisualizerColorHex = colorHex
            track.preferredVisualizerSensitivity = sensitivity
            track.preferredVisualizerThickness = thickness
            track.preferredVisualizerGlow = glow
            try? context.save()
            PulseWaveBackupManager.scheduleAutoBackup(context: context)
        } else {
            settings.visualizerStyle = style
            settings.visualizerPlacement = placement
            settings.visualizerShape = shape
            settings.visualizerColorHex = colorHex
            settings.visualizerSensitivity = sensitivity
            settings.visualizerThickness = thickness
            settings.visualizerGlow = glow
        }
    }
}
