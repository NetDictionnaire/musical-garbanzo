import SwiftData
import SwiftUI

struct NowPlayingView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.addedAt, order: .reverse) private var allTracks: [Track]
    @State private var theme = ThemeManager.shared

    @State private var showQueue = false
    @State private var showEdit = false
    @State private var showSpeedSheet = false
    @State private var showEQSheet = false
    @State private var showMixPicker = false
    @State private var showThemePicker = false
    @State private var showVisualizerSheet = false
    @State private var showLyricsSheet = false
    @State private var showExportSheet = false
    @State private var settings = PlayerSettings.shared
    @State private var dragOffsetY: CGFloat = 0

    private func closePlayer() {
        HapticManager.light()
        audio.isPresentingNowPlaying = false
        dismiss()
    }

    var body: some View {
        if let track = audio.currentTrack {
            let hasFullMediaBG = track.backgroundMode == .video || track.backgroundMode == .gif || track.backgroundMode == .image
            let hasCustomColorBG = track.backgroundMode == .customColor
            let useLightInk = hasFullMediaBG || (hasCustomColorBG && Color(hex: track.backgroundColorHex).luminance < 0.52)

            let primaryInk: Color = useLightInk ? .white : AppTheme.textPrimary
            let secondaryInk: Color = useLightInk ? Color.white.opacity(0.72) : AppTheme.textSecondary
            let titleInk: Color = theme.resolvedTitleColor(for: track, onMediaBackground: useLightInk)
            let playBg: Color = useLightInk ? .white : AppTheme.buttonPrimaryBg
            let playFg: Color = useLightInk ? Color(hex: "#151822") : AppTheme.buttonPrimaryFg
            let controlIconBg: Color = useLightInk ? Color.black.opacity(0.36) : AppTheme.surfaceElevated
            let waveformPlayed: Color = useLightInk ? .white : (theme.isDarkBackground ? AppTheme.accent : Color(hex: "#151822"))
            let waveformUnplayed: Color = useLightInk ? Color.white.opacity(0.28) : primaryInk.opacity(0.18)

            GeometryReader { screenGeo in
                VStack(spacing: 12) {
                    // Drag indicator grabber (visual cue for swipe-down to dismiss)
                    Capsule()
                        .fill(primaryInk.opacity(useLightInk ? 0.45 : 0.22))
                        .frame(width: 40, height: 4.5)
                        .padding(.top, 8)

                    // Top bar (clearly visible inside safe area: ⌄ left, Now Playing center, × right)
                    HStack {
                        Button {
                            closePlayer()
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(primaryInk)
                                .frame(width: 40, height: 40)
                                .background(controlIconBg, in: Circle())
                        }
                        .accessibilityLabel("Réduire le lecteur")

                        Spacer()

                        Text("Now Playing")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(primaryInk)

                        Spacer()

                        Button {
                            closePlayer()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(primaryInk)
                                .frame(width: 40, height: 40)
                                .background(controlIconBg, in: Circle())
                        }
                        .accessibilityLabel("Fermer le lecteur")
                    }
                    .padding(.horizontal, 18)

                    Spacer(minLength: 4)

                    // Hero artwork + live audio-reactive circular visualizer (per-track or global!)
                    let effVis = EffectiveVisualizerConfig.resolve(for: track)
                    let visStyle = effVis.style
                    let visColor: Color = {
                        let hex = effVis.colorHex.trimmingCharacters(in: .whitespacesAndNewlines)
                        if hex.count >= 6 { return Color(hex: hex) }
                        return useLightInk ? .white : (theme.isDarkBackground ? AppTheme.accent : Color(hex: "#151822"))
                    }()
                    let isVideoOrGIF = track.backgroundMode == .video || track.backgroundMode == .gif
                    let isCircleArt = effVis.shape == .circle && visStyle != .off
                    let maxVisBox = isVideoOrGIF ? min(240, screenGeo.size.width - 60) : min(306, screenGeo.size.width - 36)
                    let computedArtSize: CGFloat = {
                        if isVideoOrGIF { return visStyle == .off ? 116 : 126 }
                        if visStyle != .off && effVis.placement == .around { return maxVisBox * 0.58 }
                        return min(280, max(196, screenGeo.size.width - 78))
                    }()
                    let artRadius: CGFloat = isCircleArt ? computedArtSize / 2 : (isVideoOrGIF ? 22 : 30)

                    VStack(spacing: 8) {
                        ZStack {
                            if visStyle != .off && effVis.placement == .around {
                                CircularVisualizerView(
                                    levels: audio.spectrumLevels,
                                    bassLevel: audio.bassLevel,
                                    style: visStyle,
                                    color: visColor,
                                    innerRadius: computedArtSize * 0.5 + 6,
                                    maxBarLength: max(22, (maxVisBox - computedArtSize) * 0.44),
                                    sensitivity: effVis.sensitivity,
                                    thickness: effVis.thickness,
                                    glow: effVis.glow,
                                    isOverlay: false
                                )
                                .frame(width: maxVisBox, height: maxVisBox)
                            }

                            ArtworkView(track: track, size: computedArtSize, cornerRadius: artRadius)
                                .shadow(
                                    color: (useLightInk ? Color.black : Color(hex: track.backgroundColorHex))
                                        .opacity(useLightInk ? 0.40 : 0.20),
                                    radius: 22,
                                    x: 0,
                                    y: 12
                                )
                                .scaleEffect(audio.isPlaying ? 1.0 + CGFloat(audio.bassLevel) * 0.045 : 0.94)
                                .animation(.spring(response: 0.25, dampingFraction: 0.72), value: audio.isPlaying)

                            if visStyle != .off && effVis.placement == .overlay {
                                CircularVisualizerView(
                                    levels: audio.spectrumLevels,
                                    bassLevel: audio.bassLevel,
                                    style: visStyle,
                                    color: visColor,
                                    innerRadius: computedArtSize * 0.34,
                                    maxBarLength: computedArtSize * 0.16,
                                    sensitivity: effVis.sensitivity,
                                    thickness: effVis.thickness,
                                    glow: effVis.glow,
                                    isOverlay: true
                                )
                                .frame(width: computedArtSize + 20, height: computedArtSize + 20)
                            }
                        }
                        .frame(width: maxVisBox, height: visStyle == .off ? computedArtSize : maxVisBox)

                        if isVideoOrGIF {
                            HStack(spacing: 5) {
                                Image(systemName: track.backgroundMode.icon)
                                    .font(.caption2)
                                Text("Fond \(track.backgroundMode.rawValue) actif")
                                    .font(.caption2.weight(.semibold))
                            }
                            .foregroundStyle(.white.opacity(0.9))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4)
                            .background(.black.opacity(0.42), in: Capsule())
                        }
                    }

                    Spacer(minLength: 4)

                    // Centered Title + Artist flanked by Heart (left) & Ellipsis (right)
                    HStack(alignment: .center, spacing: 10) {
                        Button {
                            track.isFavorite.toggle()
                            try? context.save()
                            PulseWaveBackupManager.scheduleAutoBackup(context: context)
                            HapticManager.selection()
                        } label: {
                            Image(systemName: track.isFavorite ? "heart.fill" : "heart")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(track.isFavorite ? AppTheme.accent : secondaryInk)
                                .frame(width: 42, height: 42)
                        }

                        VStack(spacing: 4) {
                            Text(track.title)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(titleInk)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)

                            Text(track.artist)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(secondaryInk)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)

                        Menu {
                            Button {
                                showEdit = true
                            } label: {
                                Label("Éditer, tags, recouper & fond", systemImage: "pencil")
                            }

                            Button {
                                showLyricsSheet = true
                            } label: {
                                Label("Paroles / .lrc", systemImage: "quote.bubble")
                            }

                            Button {
                                showExportSheet = true
                            } label: {
                                Label("Exporter avec effets (.m4a)", systemImage: "square.and.arrow.up")
                            }

                            Button {
                                audio.saveCurrentAudioProfile(to: track)
                            } label: {
                                Label("Sauver ce profil audio sur le son", systemImage: "bookmark.fill")
                            }

                            Button {
                                showThemePicker = true
                            } label: {
                                Label("Thème & couleur de fond global", systemImage: "paintpalette.fill")
                            }

                            Button {
                                audio.set8DEnabled(!audio.is8DEnabled)
                            } label: {
                                Label(
                                    audio.is8DEnabled ? "Audio 8D : Activé" : "Audio 8D : Désactivé",
                                    systemImage: "headphones"
                                )
                            }

                            Button {
                                showVisualizerSheet = true
                            } label: {
                                Label("Cercle audio réactif", systemImage: "sun.max")
                            }

                            Divider()

                            Button {
                                showSpeedSheet = true
                            } label: {
                                Label("Vitesse (\(String(format: "%.2gx", audio.playbackSpeed)))", systemImage: "speedometer")
                            }

                            Button {
                                showEQSheet = true
                            } label: {
                                Label("Equalizer & Reverb", systemImage: "slider.vertical.3")
                            }

                            Button {
                                showMixPicker = true
                            } label: {
                                Label("Mixer avec un autre son", systemImage: "square.2.layers.3d")
                            }

                            Button {
                                showQueue = true
                            } label: {
                                Label("File d'attente (\(audio.queue.count))", systemImage: "list.bullet")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(secondaryInk)
                                .frame(width: 42, height: 42)
                        }
                    }
                    .padding(.horizontal, 18)

                    // Signature Waveform Scrubber with live A-B Loop markers!
                    WaveformScrubberView(
                        audioURL: track.audioURL,
                        trackID: track.id,
                        currentTime: audio.currentTime,
                        duration: audio.duration,
                        playedColor: waveformPlayed,
                        unplayedColor: waveformUnplayed,
                        textColor: secondaryInk,
                        loopA: audio.loopA,
                        loopB: audio.loopB,
                        isLoopEnabled: audio.isABLoopEnabled
                    ) { targetSeconds in
                        audio.seek(to: targetSeconds)
                    }
                    .padding(.horizontal, 26)
                    .padding(.top, 2)

                    // Compact A-B Loop, 8D & Lyrics strip
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            abChip(
                                title: audio.loopA.map { "A \(MediaStorageManager.formatTime($0))" } ?? "A",
                                active: audio.loopA != nil,
                                tint: AppTheme.accent,
                                useLightInk: useLightInk
                            ) { audio.setLoopA() }

                            abChip(
                                title: audio.loopB.map { "B \(MediaStorageManager.formatTime($0))" } ?? "B",
                                active: audio.loopB != nil,
                                tint: AppTheme.warning,
                                useLightInk: useLightInk
                            ) { audio.setLoopB() }

                            if audio.loopA != nil && audio.loopB != nil {
                                abChip(
                                    title: audio.isABLoopEnabled ? "Boucle ON" : "Boucle OFF",
                                    active: audio.isABLoopEnabled,
                                    tint: AppTheme.accent,
                                    useLightInk: useLightInk
                                ) { audio.toggleABLoop() }
                            }

                            if audio.loopA != nil || audio.loopB != nil {
                                Button {
                                    audio.clearABLoop()
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(secondaryInk)
                                }
                                .buttonStyle(.plain)
                            }

                            abChip(
                                title: audio.is8DEnabled ? "8D ON" : "8D",
                                active: audio.is8DEnabled,
                                tint: Color(hex: "#06B6D4"),
                                useLightInk: useLightInk
                            ) { audio.set8DEnabled(!audio.is8DEnabled) }

                            Button {
                                HapticManager.tap()
                                showLyricsSheet = true
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "quote.bubble")
                                        .font(.system(size: 11, weight: .semibold))
                                    Text("Paroles")
                                        .font(.system(size: 11, weight: .bold))
                                }
                                .foregroundStyle(track.lyricsText != nil ? (useLightInk ? .white : AppTheme.accent) : secondaryInk)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(controlIconBg, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 24)
                    }

                    // Playback controls (shuffle, prev, big filled circle play, next, repeat)
                    HStack(spacing: 0) {
                        Button {
                            audio.toggleShuffle()
                        } label: {
                            Image(systemName: "shuffle")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(audio.isShuffleEnabled ? (useLightInk ? .white : AppTheme.accent) : secondaryInk.opacity(0.75))
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }

                        Button {
                            audio.playPrevious()
                        } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(primaryInk)
                                .frame(maxWidth: .infinity, minHeight: 54)
                        }

                        Button {
                            audio.togglePlayPause()
                        } label: {
                            Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(playFg)
                                .frame(width: 68, height: 68)
                                .background(playBg, in: Circle())
                                .shadow(color: .black.opacity(useLightInk ? 0.30 : 0.16), radius: 14, x: 0, y: 6)
                        }

                        Button {
                            audio.playNext()
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(primaryInk)
                                .frame(maxWidth: .infinity, minHeight: 54)
                        }

                        Button {
                            audio.cycleRepeatMode()
                        } label: {
                            Image(systemName: audio.repeatMode.icon)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(audio.repeatMode != .off ? (useLightInk ? .white : AppTheme.accent) : secondaryInk.opacity(0.75))
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 2)

                    // Active Mix Deck B strip
                    if let mix = audio.mixTrack {
                        HStack(spacing: 10) {
                            Image(systemName: "slider.horizontal.2.square.on.square")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(useLightInk ? .white : AppTheme.accent)
                            Text("Mix : \(mix.title)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(primaryInk)
                                .lineLimit(1)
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
                            .tint(useLightInk ? .white : AppTheme.accent)
                            .frame(width: 72)

                            Button {
                                if audio.isAutoDJRunning {
                                    audio.cancelAutoDJTransition()
                                } else {
                                    audio.triggerAutoDJTransition()
                                }
                            } label: {
                                Text(audio.isAutoDJRunning ? "\(Int(audio.autoDJProgress * 100))%" : "DJ")
                                    .font(.system(size: 10, weight: .black))
                                    .foregroundStyle(AppTheme.accentForeground)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 4)
                                    .background(audio.isAutoDJRunning ? AppTheme.warning : AppTheme.accent, in: Capsule())
                            }
                            Button {
                                audio.toggleMixPlayPause()
                            } label: {
                                Image(systemName: audio.isMixPlaying ? "pause.fill" : "play.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(primaryInk)
                            }
                            Button {
                                audio.stopAndClearMix()
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(secondaryInk)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(controlIconBg, in: Capsule())
                        .padding(.horizontal, 20)
                    }

                    // Minimalist quick tools row (keeps ALL PulseWave options 1 tap away!)
                    HStack(spacing: 6) {
                        quickPill(
                            title: String(format: "%.2gx", audio.playbackSpeed),
                            icon: "speedometer",
                            active: abs(audio.playbackSpeed - 1.0) > 0.01,
                            useLightInk: useLightInk
                        ) { showSpeedSheet = true }

                        quickPill(
                            title: "EQ",
                            icon: "slider.vertical.3",
                            active: audio.activeEQPreset != .flat || audio.reverbMix > 0,
                            useLightInk: useLightInk
                        ) { showEQSheet = true }

                        quickPill(
                            title: "Cercle",
                            icon: "sun.max",
                            active: settings.visualizerStyle != .off,
                            useLightInk: useLightInk
                        ) { showVisualizerSheet = true }

                        quickPill(
                            title: "Mix",
                            icon: "square.2.layers.3d",
                            active: audio.mixTrack != nil,
                            useLightInk: useLightInk
                        ) { showMixPicker = true }

                        quickPill(
                            title: "File",
                            icon: "list.bullet",
                            active: !audio.queue.isEmpty,
                            useLightInk: useLightInk
                        ) { showQueue = true }

                        quickPill(
                            title: "Fond",
                            icon: "paintpalette",
                            active: track.backgroundMode != .autoColor || track.titleColorHex != nil,
                            useLightInk: useLightInk
                        ) { showEdit = true }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 16)
                }
                .frame(width: screenGeo.size.width, height: screenGeo.size.height)
                .background {
                    TrackBackgroundView(track: track, dimmed: true)
                }
                .clipShape(RoundedRectangle(cornerRadius: dragOffsetY > 4 ? 28 : 0, style: .continuous))
                .offset(y: dragOffsetY)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 16, coordinateSpace: .local)
                        .onChanged { value in
                            let dy = value.translation.height
                            let dx = abs(value.translation.width)
                            // Only intercept clear downward vertical swipes (never block horizontal waveform scrubbing!)
                            guard dy > 0 && dy > dx * 1.4 else { return }
                            dragOffsetY = dy
                        }
                        .onEnded { value in
                            let dy = value.translation.height
                            let predicted = value.predictedEndTranslation.height
                            if dragOffsetY > 110 || (dy > 40 && predicted > 240) {
                                withAnimation(.easeOut(duration: 0.22)) {
                                    dragOffsetY = screenGeo.size.height
                                }
                                closePlayer()
                            } else {
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                    dragOffsetY = 0
                                }
                            }
                        }
                )
            }
            .onAppear { dragOffsetY = 0 }
            .sheet(isPresented: $showQueue) {
                QueueSheet()
            }
            .sheet(isPresented: $showEdit) {
                EditTrackSheet(track: track)
            }
            .sheet(isPresented: $showThemePicker) {
                ThemePickerSheet()
            }
            .sheet(isPresented: $showVisualizerSheet) {
                VisualizerSettingsSheet(track: track)
            }
            .sheet(isPresented: $showLyricsSheet) {
                LyricsSheet(track: track)
            }
            .sheet(isPresented: $showExportSheet) {
                ExportAudioSheet(track: track)
            }
            .sheet(isPresented: $showSpeedSheet) {
                QuickSpeedSheet()
                    .presentationDetents([.height(320)])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showEQSheet) {
                NavigationStack {
                    ScrollView {
                        EqualizerSectionView()
                            .padding(16)
                    }
                    .background(AppTheme.background.ignoresSafeArea())
                    .navigationTitle("Equalizer & Reverb")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("OK") { showEQSheet = false }
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                }
                .preferredColorScheme(theme.colorScheme)
            }
            .sheet(isPresented: $showMixPicker) {
                TrackPickerSheet(
                    title: "Mixer avec un autre son (Deck B)",
                    tracks: allTracks.filter { $0.id != track.id }
                ) { selected in
                    audio.loadMixTrack(selected, autoPlay: true)
                }
            }
        } else {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                VStack(spacing: 16) {
                    Text("Aucune lecture en cours")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textSecondary)
                    Button("Fermer") { closePlayer() }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.buttonPrimaryFg)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(AppTheme.buttonPrimaryBg, in: Capsule())
                }
            }
        }
    }

    private func quickPill(title: String, icon: String, active: Bool, useLightInk: Bool, action: @escaping () -> Void) -> some View {
        let activeBg: Color = useLightInk ? .white : AppTheme.buttonPrimaryBg
        let activeFg: Color = useLightInk ? Color(hex: "#151822") : AppTheme.buttonPrimaryFg
        let idleBg: Color = useLightInk ? Color.black.opacity(0.32) : AppTheme.surfaceElevated
        let idleFg: Color = useLightInk ? Color.white.opacity(0.88) : AppTheme.textSecondary
        let borderCol: Color = useLightInk ? Color.white.opacity(active ? 0 : 0.16) : (active ? .clear : AppTheme.border)

        return Button {
            HapticManager.tap()
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(active ? activeFg : idleFg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(active ? activeBg : idleBg, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(borderCol, lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
    }

    private func abChip(title: String, active: Bool, tint: Color, useLightInk: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
        } label: {
            Text(title)
                .font(.system(size: 10, weight: .bold).monospacedDigit())
                .foregroundStyle(active ? (tint.luminance < 0.52 ? .white : .black) : (useLightInk ? .white.opacity(0.8) : AppTheme.textSecondary))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(active ? tint : (useLightInk ? Color.black.opacity(0.32) : AppTheme.surfaceElevated), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct QuickSpeedSheet: View {
    @Environment(AudioEngineManager.self) private var audio
    @Environment(\.dismiss) private var dismiss
    @State private var theme = ThemeManager.shared

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text(String(format: "%.2gx", audio.playbackSpeed))
                    .font(.system(size: 38, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(AppTheme.accent)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(SpeedPreset.allCases) { preset in
                        let selected = abs(audio.playbackSpeed - preset.rawValue) < 0.01
                        Button {
                            audio.applySpeedAndPitch(speed: preset.rawValue)
                            HapticManager.selection()
                        } label: {
                            VStack(spacing: 2) {
                                Text(preset.label)
                                    .font(.headline.weight(.bold))
                                Text(preset.subtitle)
                                    .font(.caption2)
                                    .opacity(0.8)
                            }
                            .foregroundStyle(selected ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                selected ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated,
                                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(selected ? .clear : AppTheme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Toggle(isOn: Binding(
                    get: { !audio.preservePitch },
                    set: { vinyl in
                        audio.applySpeedAndPitch(speed: audio.playbackSpeed, preservePitch: !vinyl)
                        HapticManager.selection()
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Effet vinyle / pitch lié à la vitesse")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Vrai rendu Slowed ou Nightcore quand activé")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .tint(AppTheme.accent)

                Spacer(minLength: 0)
            }
            .padding(18)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Vitesse audio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }
}

struct TrackPickerSheet: View {
    let title: String
    let tracks: [Track]
    let onSelect: (Track) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var theme = ThemeManager.shared
    @State private var query = ""

    private var filtered: [Track] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return tracks }
        return tracks.filter {
            $0.title.lowercased().contains(q) || $0.artist.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered) { track in
                    Button {
                        HapticManager.selection()
                        onSelect(track)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkView(track: track, size: 46, cornerRadius: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .lineLimit(1)
                                Text("\(track.artist) · \(track.formattedDuration)")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(AppTheme.accent)
                        }
                        .padding(.vertical, 3)
                    }
                    .listRowBackground(AppTheme.background)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(AppTheme.background.ignoresSafeArea())
            .searchable(text: $query, prompt: "Rechercher un son...")
            .overlay {
                if filtered.isEmpty {
                    ContentUnavailableView("Aucun son disponible", systemImage: "music.note", description: Text("Importe d'abord des sons dans l'onglet Importer."))
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }
}
