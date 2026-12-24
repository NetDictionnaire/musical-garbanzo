import AVFoundation
import SwiftData
import SwiftUI

struct EqualizerSectionView: View {
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \CustomEQPreset.createdAt, order: .reverse) private var savedPresets: [CustomEQPreset]

    @State private var showSaveCustomAlert = false
    @State private var newPresetName = ""
    @State private var selectedRoom = 1 // 0: Small, 1: Large Hall, 2: Cathedral

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Presets horizontal chips
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("PRÉRÉGLAGES EQ")
                        .font(.caption.weight(.bold))
                        .tracking(0.8)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Button("Sauver Custom") {
                        HapticManager.tap()
                        newPresetName = ""
                        showSaveCustomAlert = true
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.accent)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(EQPresetType.allCases) { preset in
                            let selected = audio.activeEQPreset == preset && audio.activeCustomPresetName == nil
                            let tint = Color(hex: preset.accentHex)
                            Button {
                                audio.selectEQPreset(preset)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: preset.icon)
                                        .font(.caption2.weight(.bold))
                                    Text(preset.rawValue)
                                        .font(.caption.weight(.bold))
                                }
                                .foregroundStyle(selected ? (tint.luminance < 0.52 ? .white : .black) : AppTheme.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(selected ? tint : AppTheme.surfaceElevated, in: Capsule())
                                .overlay(
                                    Capsule().strokeBorder(selected ? tint : AppTheme.border, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !savedPresets.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(savedPresets) { preset in
                                let selected = audio.activeCustomPresetName == preset.name
                                HStack(spacing: 6) {
                                    Button {
                                        audio.applyCustomPreset(preset)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "star.fill")
                                                .font(.system(size: 9))
                                            Text(preset.name)
                                                .font(.caption.weight(.bold))
                                        }
                                        .foregroundStyle(selected ? .black : AppTheme.warning)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        context.delete(preset)
                                        try? context.save()
                                        PulseWaveBackupManager.scheduleAutoBackup(context: context)
                                        HapticManager.warning()
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundStyle(selected ? .black.opacity(0.7) : AppTheme.textSecondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(selected ? AppTheme.warning : AppTheme.warning.opacity(0.14), in: Capsule())
                            }
                        }
                    }
                }

                Text(audio.activeCustomPresetName.map { "Profil personnalisé : \($0)" } ?? audio.activeEQPreset.descriptionFR)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .pulseCard()

            // Interactive 10-band draggable EQ bars ("les lignes")
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("EQUALIZER 10 BANDES")
                        .font(.caption.weight(.bold))
                        .tracking(0.8)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    Button("À plat (0 dB)") {
                        audio.selectEQPreset(.flat)
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(AppTheme.textSecondary)
                }

                HStack(spacing: 4) {
                    ForEach(0..<10, id: \.self) { index in
                        EQBandSlider(
                            label: EQFrequencies.labels[index],
                            gain: audio.eqGains[index],
                            accent: Color(hex: audio.activeEQPreset.accentHex)
                        ) { newGain in
                            audio.setEQBand(index, gain: newGain)
                        }
                    }
                }
                .frame(height: 196)
            }
            .pulseCard()

            // Reverb control (for true Slowed + Reverb feel!)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Réverbération", systemImage: "moon.stars.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Text("\(Int(audio.reverbMix))%")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color(hex: "#6366F1"))
                }

                Slider(
                    value: Binding(
                        get: { Double(audio.reverbMix) },
                        set: { audio.applyReverb(mix: Float($0)) }
                    ),
                    in: 0...80
                )
                .tint(Color(hex: "#6366F1"))

                Picker("Salle", selection: $selectedRoom) {
                    Text("Studio").tag(0)
                    Text("Grande salle").tag(1)
                    Text("Cathédrale").tag(2)
                }
                .pickerStyle(.segmented)
                .onChange(of: selectedRoom) { _, newValue in
                    let room: AVAudioUnitReverbPreset = newValue == 0 ? .smallRoom : (newValue == 2 ? .cathedral : .largeHall)
                    audio.setReverbRoom(room)
                }
            }
            .pulseCard()
        }
        .alert("Enregistrer ce profil EQ", isPresented: $showSaveCustomAlert) {
            TextField("Nom (ex: Gym Bass)", text: $newPresetName)
            Button("Annuler", role: .cancel) {}
            Button("Sauver") {
                let clean = newPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty else { return }
                let preset = CustomEQPreset(name: clean, gains: audio.eqGains, reverbMix: audio.reverbMix)
                context.insert(preset)
                try? context.save()
                PulseWaveBackupManager.scheduleAutoBackup(context: context)
                audio.activeCustomPresetName = clean
                HapticManager.success()
            }
        }
    }
}

private struct EQBandSlider: View {
    let label: String
    let gain: Float
    let accent: Color
    let onChange: (Float) -> Void

    @State private var lastTickBucket: Int = 0

    var body: some View {
        VStack(spacing: 6) {
            Text(gain >= 0 ? String(format: "+%.0f", gain) : String(format: "%.0f", gain))
                .font(.system(size: 9, weight: .bold).monospacedDigit())
                .foregroundStyle(abs(gain) > 0.2 ? accent : AppTheme.textSecondary)

            GeometryReader { geo in
                let h = max(1, geo.size.height)
                let normalized = CGFloat((gain - EQFrequencies.minGain) / (EQFrequencies.maxGain - EQFrequencies.minGain))
                let knobY = h * (1 - normalized)
                let centerY = h * 0.5

                ZStack {
                    // Track
                    Capsule()
                        .fill(AppTheme.border.opacity(0.65))
                        .frame(width: 5)

                    // Center 0 dB tick
                    Rectangle()
                        .fill(AppTheme.textSecondary.opacity(0.45))
                        .frame(width: 14, height: 1)
                        .position(x: geo.size.width / 2, y: centerY)

                    // Active fill from center to knob
                    RoundedRectangle(cornerRadius: 3)
                        .fill(accent)
                        .frame(width: 5, height: abs(knobY - centerY))
                        .position(x: geo.size.width / 2, y: (knobY + centerY) / 2)

                    // Draggable thumb
                    Circle()
                        .fill(AppTheme.isDark ? Color.white : AppTheme.buttonPrimaryBg)
                        .frame(width: 16, height: 16)
                        .overlay(
                            Circle().strokeBorder(AppTheme.isDark ? Color.black.opacity(0.15) : Color.white, lineWidth: 1.5)
                        )
                        .shadow(color: accent.opacity(0.45), radius: 5)
                        .position(x: geo.size.width / 2, y: knobY)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let clampedY = max(0, min(h, value.location.y))
                            let ratio = 1 - Float(clampedY / h)
                            let rawGain = EQFrequencies.minGain + ratio * (EQFrequencies.maxGain - EQFrequencies.minGain)
                            let snapped = (rawGain * 2).rounded() / 2
                            onChange(snapped)
                            let bucket = Int(snapped)
                            if bucket != lastTickBucket {
                                lastTickBucket = bucket
                                HapticManager.selection()
                            }
                        }
                )
            }

            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}
