import SwiftUI

struct ThemePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var theme = ThemeManager.shared
    @State private var customBgColor: Color = ThemeManager.shared.backgroundColor
    @State private var customAccentColor: Color = ThemeManager.shared.accentColor
    @State private var customTitleColor: Color = ThemeManager.shared.globalTitleColor ?? ThemeManager.shared.textPrimaryColor

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Live mini preview matching reference screenshot
                    VStack(spacing: 10) {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [theme.accentColor, theme.accentColor.opacity(0.45)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 58, height: 58)
                                .overlay(
                                    Image(systemName: "waveform")
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(theme.accentForegroundColor)
                                )

                            VStack(alignment: .leading, spacing: 3) {
                                Text("Aperçu du thème")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(theme.textSecondaryColor)
                                Text("Unsayable")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(theme.globalTitleColor ?? theme.textPrimaryColor)
                                Text("Brambles · 2:52")
                                    .font(.caption)
                                    .foregroundStyle(theme.textSecondaryColor)
                            }
                            Spacer()
                            Image(systemName: "play.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(theme.buttonPrimaryFg)
                                .frame(width: 44, height: 44)
                                .background(theme.buttonPrimaryBg, in: Circle())
                        }
                        .padding(14)
                        .background(theme.cardColor, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(theme.borderColor, lineWidth: 1)
                        )
                    }

                    // Mode Clair / Sombre
                    VStack(alignment: .leading, spacing: 10) {
                        Text("AMBIANCE")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        HStack(spacing: 10) {
                            ForEach(ThemeAppearanceMode.allCases) { mode in
                                let active = theme.appearanceMode == mode
                                Button {
                                    withAnimation(.easeInOut(duration: 0.22)) {
                                        theme.appearanceMode = mode
                                        customBgColor = theme.backgroundColor
                                        customAccentColor = theme.accentColor
                                    }
                                    HapticManager.selection()
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: mode.icon)
                                            .font(.subheadline.weight(.bold))
                                        Text(mode.rawValue)
                                            .font(.subheadline.weight(.bold))
                                    }
                                    .foregroundStyle(active ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(
                                        active ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated,
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .pulseCard(elevated: true)

                    // Presets grid (Clair, Gris, Vert, Noir, Ardoise, Bordeaux...)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("COULEURS DE FOND")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                            ForEach(ThemeManager.presets) { preset in
                                let active = theme.backgroundHex.uppercased() == preset.hex.uppercased()
                                Button {
                                    withAnimation(.easeInOut(duration: 0.22)) {
                                        theme.applyPreset(preset)
                                        customBgColor = theme.backgroundColor
                                        customAccentColor = theme.accentColor
                                    }
                                    HapticManager.selection()
                                } label: {
                                    VStack(spacing: 6) {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(Color(hex: preset.hex))
                                            .frame(height: 46)
                                            .overlay(
                                                Circle()
                                                    .fill(Color(hex: preset.accentHex))
                                                    .frame(width: 16, height: 16)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .strokeBorder(active ? AppTheme.accent : AppTheme.border, lineWidth: active ? 2.5 : 1)
                                            )

                                        Text(preset.name)
                                            .font(.caption2.weight(active ? .bold : .medium))
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Divider().overlay(AppTheme.border)

                        ColorPicker("Couleur de fond libre", selection: $customBgColor, supportsOpacity: false)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.textPrimary)
                            .onChange(of: customBgColor) { _, newColor in
                                theme.setCustomBackground(newColor)
                            }

                        ColorPicker("Couleur d'accentuation", selection: $customAccentColor, supportsOpacity: false)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.textPrimary)
                            .onChange(of: customAccentColor) { _, newColor in
                                theme.accentHex = newColor.toHex
                            }
                    }
                    .pulseCard(elevated: true)

                    // Global title color
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("COULEUR DES TITRES (GLOBALE)")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(AppTheme.textSecondary)
                            Spacer()
                            if !theme.globalTitleHex.isEmpty {
                                Button("Auto") {
                                    theme.globalTitleHex = ""
                                    customTitleColor = theme.textPrimaryColor
                                    HapticManager.selection()
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.accent)
                            }
                        }

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                            ForEach(ThemeManager.titleColorSwatches, id: \.self) { hex in
                                let selected = theme.globalTitleHex.uppercased() == hex.uppercased()
                                Button {
                                    theme.globalTitleHex = hex
                                    customTitleColor = Color(hex: hex)
                                    HapticManager.selection()
                                } label: {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 34, height: 34)
                                        .overlay(
                                            Circle().strokeBorder(AppTheme.border, lineWidth: 1)
                                        )
                                        .overlay(
                                            Circle().strokeBorder(AppTheme.accent, lineWidth: selected ? 2.5 : 0)
                                                .padding(-3)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        ColorPicker("Couleur de titre libre", selection: $customTitleColor, supportsOpacity: false)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.textPrimary)
                            .onChange(of: customTitleColor) { _, newColor in
                                theme.globalTitleHex = newColor.toHex
                            }

                        Text("Astuce : tu peux aussi changer la couleur du titre d'une seule musique depuis « Éditer le son ».")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .pulseCard(elevated: true)

                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            theme.resetToReferenceLight()
                            customBgColor = theme.backgroundColor
                            customAccentColor = theme.accentColor
                            customTitleColor = theme.textPrimaryColor
                        }
                        HapticManager.selection()
                    } label: {
                        Text("Réinitialiser (Style clair épuré)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Thème & couleurs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { dismiss() }
                        .fontWeight(.bold)
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }
}
