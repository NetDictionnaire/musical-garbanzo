import SwiftData
import SwiftUI

struct MixConsoleView: View {
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.addedAt, order: .reverse) private var allTracks: [Track]

    @State private var showMixPicker = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Speed Adjuster Card
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Label("Vitesse audio", systemImage: "speedometer")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Text(String(format: "%.2gx", audio.playbackSpeed))
                                .font(.title3.weight(.bold).monospacedDigit())
                                .foregroundStyle(AppTheme.accent)
                        }

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                            ForEach(SpeedPreset.allCases) { preset in
                                let selected = abs(audio.playbackSpeed - preset.rawValue) < 0.01
                                Button {
                                    audio.applySpeedAndPitch(speed: preset.rawValue)
                                    HapticManager.selection()
                                } label: {
                                    VStack(spacing: 2) {
                                        Text(preset.label)
                                            .font(.subheadline.weight(.bold))
                                        Text(preset.subtitle)
                                            .font(.caption2)
                                            .opacity(0.8)
                                    }
                                    .foregroundStyle(selected ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(selected ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .strokeBorder(selected ? Color.clear : AppTheme.border, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Slider(
                            value: Binding(
                                get: { audio.playbackSpeed },
                                set: { audio.applySpeedAndPitch(speed: ($0 * 20).rounded() / 20) }
                            ),
                            in: 0.5...2.0
                        )
                        .tint(AppTheme.accent)

                        Toggle(isOn: Binding(
                            get: { !audio.preservePitch },
                            set: { vinyl in
                                audio.applySpeedAndPitch(speed: audio.playbackSpeed, preservePitch: !vinyl)
                                HapticManager.selection()
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Pitch lié à la vitesse (vinyle)")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("Active pour un vrai effet Slowed ou Nightcore")
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                        }
                        .tint(AppTheme.accent)
                    }
                    .pulseCard(elevated: true)

                    // Dual-Deck DJ Crossfader Mixer ("Mix with another song")
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Label("Mixer deux sons (DJ)", systemImage: "slider.horizontal.2.square.on.square")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            if audio.mixTrack != nil {
                                Button("Retirer Deck B") {
                                    audio.stopAndClearMix()
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.danger)
                            }
                        }

                        HStack(spacing: 10) {
                            deckCard(
                                label: "DECK A",
                                track: audio.currentTrack,
                                isPlaying: audio.isPlaying,
                                tint: AppTheme.accent,
                                onToggle: { audio.togglePlayPause() },
                                onPick: nil
                            )
                            deckCard(
                                label: "DECK B",
                                track: audio.mixTrack,
                                isPlaying: audio.isMixPlaying,
                                tint: AppTheme.accentSecondary,
                                onToggle: { audio.toggleMixPlayPause() },
                                onPick: { showMixPicker = true }
                            )
                        }

                        if audio.mixTrack != nil {
                            VStack(spacing: 6) {
                                HStack {
                                    Text("A  \(Int((1 - audio.crossfader) * 100))%")
                                        .font(.caption.weight(.bold).monospacedDigit())
                                        .foregroundStyle(AppTheme.accent)
                                    Spacer()
                                    Text("CROSSFADER")
                                        .font(.system(size: 10, weight: .bold))
                                        .tracking(0.8)
                                        .foregroundStyle(AppTheme.textSecondary)
                                    Spacer()
                                    Text("\(Int(audio.crossfader * 100))%  B")
                                        .font(.caption.weight(.bold).monospacedDigit())
                                        .foregroundStyle(AppTheme.accentSecondary)
                                }

                                Slider(
                                    value: Binding(
                                        get: { audio.crossfader },
                                        set: {
                                            audio.crossfader = $0
                                            audio.applyCrossfader()
                                        }
                                    ),
                                    in: 0...1
                                )
                                .tint(AppTheme.accent)
                            }

                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Vol. A")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                    Slider(
                                        value: Binding(
                                            get: { Double(audio.deckAVolume) },
                                            set: { audio.deckAVolume = Float($0); audio.applyCrossfader() }
                                        ),
                                        in: 0...1
                                    )
                                    .tint(AppTheme.accent)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Vol. B")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                    Slider(
                                        value: Binding(
                                            get: { Double(audio.deckBVolume) },
                                            set: { audio.deckBVolume = Float($0); audio.applyCrossfader() }
                                        ),
                                        in: 0...1
                                    )
                                    .tint(AppTheme.accentSecondary)
                                }
                            }

                            // Auto-DJ smooth transition button (Deck A -> Deck B)
                            VStack(spacing: 8) {
                                HStack {
                                    Text("Transition Auto-DJ : \(Int(PlayerSettings.shared.autoDJTransitionDuration)) s")
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                    Spacer()
                                    if audio.isAutoDJRunning {
                                        Text("\(Int(audio.autoDJProgress * 100))%")
                                            .font(.caption.monospacedDigit().weight(.bold))
                                            .foregroundStyle(AppTheme.accent)
                                    }
                                }

                                Slider(
                                    value: Binding(
                                        get: { PlayerSettings.shared.autoDJTransitionDuration },
                                        set: { PlayerSettings.shared.autoDJTransitionDuration = $0 }
                                    ),
                                    in: 2...16,
                                    step: 1
                                )
                                .tint(AppTheme.accent)

                                Button {
                                    if audio.isAutoDJRunning {
                                        audio.cancelAutoDJTransition()
                                    } else {
                                        audio.triggerAutoDJTransition()
                                    }
                                } label: {
                                    Label(
                                        audio.isAutoDJRunning ? "Annuler la transition Auto-DJ" : "Lancer Auto-DJ (A → B)",
                                        systemImage: audio.isAutoDJRunning ? "stop.circle.fill" : "waveform.path.ecg"
                                    )
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(audio.isAutoDJRunning ? .white : AppTheme.buttonPrimaryFg)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(
                                        audio.isAutoDJRunning ? AppTheme.danger : AppTheme.buttonPrimaryBg,
                                        in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.top, 4)
                        }

                        // Auto-crossfade between queued songs
                        Divider().overlay(AppTheme.border)
                        Toggle(isOn: Binding(
                            get: { PlayerSettings.shared.autoCrossfadeEnabled },
                            set: { PlayerSettings.shared.autoCrossfadeEnabled = $0; HapticManager.selection() }
                        )) {
                            Text("Enchaînement auto (file d'attente)")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppTheme.textPrimary)
                        }
                        .tint(AppTheme.accent)

                        if PlayerSettings.shared.autoCrossfadeEnabled {
                            HStack {
                                Text("Durée : \(Int(PlayerSettings.shared.crossfadeDuration)) s")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(AppTheme.textSecondary)
                                Slider(
                                    value: Binding(
                                        get: { PlayerSettings.shared.crossfadeDuration },
                                        set: { PlayerSettings.shared.crossfadeDuration = $0 }
                                    ),
                                    in: 1...12,
                                    step: 1
                                )
                                .tint(AppTheme.accent)
                            }
                        }
                    }
                    .pulseCard()

                    // 8D Spatial Audio Auto-Pan Card
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(isOn: Binding(
                            get: { audio.is8DEnabled },
                            set: { audio.set8DEnabled($0) }
                        )) {
                            HStack(spacing: 8) {
                                Image(systemName: "headphones")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(Color(hex: "#06B6D4"))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Mode Audio 8D (Auto-Pan)")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Text("Le son tourne autour de toi — écouteurs recommandés")
                                        .font(.caption2)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                            }
                        }
                        .tint(Color(hex: "#06B6D4"))

                        if audio.is8DEnabled {
                            // Live L <-> R stereo orbit indicator
                            GeometryReader { geo in
                                let w = max(1, geo.size.width)
                                let x = CGFloat((audio.current8DPan + 1.0) / 2.0) * (w - 14)
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(AppTheme.surfaceElevated)
                                        .frame(height: 8)
                                    HStack {
                                        Text("G").font(.system(size: 8, weight: .black)).foregroundStyle(AppTheme.textSecondary)
                                        Spacer()
                                        Text("D").font(.system(size: 8, weight: .black)).foregroundStyle(AppTheme.textSecondary)
                                    }
                                    .padding(.horizontal, 6)
                                    .offset(y: -12)
                                    Circle()
                                        .fill(Color(hex: "#06B6D4"))
                                        .frame(width: 14, height: 14)
                                        .shadow(color: Color(hex: "#06B6D4").opacity(0.7), radius: 5)
                                        .offset(x: x)
                                }
                            }
                            .frame(height: 20)
                            .padding(.top, 8)

                            VStack(spacing: 6) {
                                HStack {
                                    Text("Vitesse de rotation")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Spacer()
                                    Text(String(format: "%.2f Hz", audio.audio8DSpeed))
                                        .font(.caption.monospacedDigit().weight(.bold))
                                        .foregroundStyle(Color(hex: "#06B6D4"))
                                }
                                Slider(
                                    value: Binding(
                                        get: { audio.audio8DSpeed },
                                        set: { audio.set8DParameters(speed: $0) }
                                    ),
                                    in: 0.06...0.35
                                )
                                .tint(Color(hex: "#06B6D4"))

                                HStack {
                                    Text("Amplitude stéréo")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Spacer()
                                    Text("\(Int((audio.audio8DWidth * 100).rounded()))%")
                                        .font(.caption.monospacedDigit().weight(.bold))
                                        .foregroundStyle(Color(hex: "#06B6D4"))
                                }
                                Slider(
                                    value: Binding(
                                        get: { audio.audio8DWidth },
                                        set: { audio.set8DParameters(width: $0) }
                                    ),
                                    in: 0.2...1.0
                                )
                                .tint(Color(hex: "#06B6D4"))
                            }
                        }
                    }
                    .pulseCard(elevated: true)

                    // 10-band EQ + all presets + reverb
                    EqualizerSectionView()
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Mix & EQ")
            .sheet(isPresented: $showMixPicker) {
                TrackPickerSheet(
                    title: "Choisir le son Deck B",
                    tracks: allTracks.filter { $0.id != audio.currentTrack?.id }
                ) { selected in
                    audio.loadMixTrack(selected, autoPlay: true)
                }
            }
        }
    }

    private func deckCard(
        label: String,
        track: Track?,
        isPlaying: Bool,
        tint: Color,
        onToggle: @escaping () -> Void,
        onPick: (() -> Void)?
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(tint)

            if let track {
                HStack(spacing: 8) {
                    ArtworkView(track: track, size: 38, cornerRadius: 7)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(track.title)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                        Text(track.artist)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                HStack(spacing: 6) {
                    Button(action: onToggle) {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(tint.luminance < 0.52 ? .white : .black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(tint, in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)

                    if let onPick {
                        Button(action: onPick) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(width: 34, height: 28)
                                .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                Button {
                    onPick?()
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: onPick != nil ? "plus.circle.fill" : "music.note")
                            .font(.title3)
                            .foregroundStyle(tint)
                        Text(onPick != nil ? "Choisir un son" : "Aucun son")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                }
                .buttonStyle(.plain)
                .disabled(onPick == nil)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1)
        )
    }
}
