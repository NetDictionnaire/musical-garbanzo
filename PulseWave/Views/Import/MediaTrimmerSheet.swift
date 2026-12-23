import AVFoundation
import SwiftUI
import UIKit

struct TrimImportConfig {
    let title: String
    let artist: String
    let album: String
    let startTime: Double
    let endTime: Double
    let isTrimmed: Bool
    let keepVideoAsCanvas: Bool
}

struct PendingTrimItem: Identifiable {
    let id = UUID()
    let url: URL
    let isVideo: Bool
    let source: ImportSource
    let defaultTitle: String
    let defaultArtist: String
    let defaultAlbum: String
    let isTemporaryCopy: Bool
    let securityScopedURL: URL?
}

struct MediaTrimmerSheet: View {
    let item: PendingTrimItem
    let keepCanvasDefault: Bool
    let onConfirm: (TrimImportConfig) -> Void
    let onCancel: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var theme = ThemeManager.shared

    @State private var duration: Double = 0
    @State private var startTime: Double = 0
    @State private var endTime: Double = 0
    @State private var currentTime: Double = 0
    @State private var isPlayingPreview = false
    @State private var isLoading = true

    @State private var frames: [UIImage] = []
    @State private var waveformSamples: [CGFloat] = []

    @State private var titleText: String = ""
    @State private var artistText: String = ""
    @State private var keepVideoAsCanvas: Bool = true

    @State private var player: AVPlayer?
    @State private var timeObserver: Any?

    private let minSelectionDuration: Double = 0.5

    private var keptDuration: Double {
        max(0, endTime - startTime)
    }

    private var isTrimmed: Bool {
        startTime > 0.08 || (duration > 0 && endTime < duration - 0.08)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Live Video / Audio preview
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color.black)
                            .frame(height: item.isVideo ? 235 : 120)

                        if item.isVideo, let player {
                            TrimmerVideoPreview(player: player)
                                .frame(height: 235)
                                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        } else if !item.isVideo {
                            VStack(spacing: 8) {
                                Image(systemName: "waveform")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundStyle(.white)
                                Text(titleText.isEmpty ? item.defaultTitle : titleText)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.85))
                                    .lineLimit(1)
                                    .padding(.horizontal, 18)
                            }
                        } else {
                            ProgressView()
                                .tint(.white)
                        }

                        // Subtle play/pause overlay button
                        Button {
                            togglePreviewPlayback()
                        } label: {
                            Image(systemName: isPlayingPreview ? "pause.fill" : "play.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .background(.black.opacity(0.5), in: Circle())
                                .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(isLoading || duration <= 0)

                        // Kept duration badge top-right
                        VStack {
                            HStack {
                                Spacer()
                                Text(MediaStorageManager.formatTimePrecise(keptDuration))
                                    .font(.caption2.monospacedDigit().weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(.black.opacity(0.62), in: Capsule())
                            }
                            Spacer()
                        }
                        .padding(12)
                    }

                    // Filmstrip Timeline Trimmer ("fil / trame vidéo")
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label(
                                item.isVideo ? "Choisir le début & la fin sur la trame" : "Découper l'extrait audio",
                                systemImage: "scissors"
                            )
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.textSecondary)
                            Spacer()
                            if isTrimmed {
                                Button("Tout") {
                                    startTime = 0
                                    endTime = duration
                                    seekPreview(to: 0)
                                    HapticManager.selection()
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.accent)
                            }
                        }

                        if isLoading {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(AppTheme.surfaceElevated)
                                .frame(height: 68)
                                .overlay(ProgressView())
                        } else {
                            FilmstripTrimmerBar(
                                isVideo: item.isVideo,
                                frames: frames,
                                waveform: waveformSamples,
                                duration: max(0.5, duration),
                                startTime: $startTime,
                                endTime: $endTime,
                                currentTime: currentTime,
                                minDuration: minSelectionDuration,
                                onScrub: { targetTime in
                                    pausePreview()
                                    seekPreview(to: targetTime)
                                }
                            )
                            .frame(height: 68)
                        }

                        // Precise start/end timestamp readouts + nudge buttons
                        HStack(spacing: 12) {
                            nudgeControl(
                                label: "Début",
                                time: startTime,
                                onMinus: {
                                    let t = max(0, startTime - 0.5)
                                    startTime = t
                                    pausePreview()
                                    seekPreview(to: t)
                                    HapticManager.light()
                                },
                                onPlus: {
                                    let t = min(endTime - minSelectionDuration, startTime + 0.5)
                                    startTime = max(0, t)
                                    pausePreview()
                                    seekPreview(to: startTime)
                                    HapticManager.light()
                                }
                            )

                            nudgeControl(
                                label: "Fin",
                                time: endTime,
                                onMinus: {
                                    let t = max(startTime + minSelectionDuration, endTime - 0.5)
                                    endTime = min(duration, t)
                                    pausePreview()
                                    seekPreview(to: endTime)
                                    HapticManager.light()
                                },
                                onPlus: {
                                    let t = min(duration, endTime + 0.5)
                                    endTime = t
                                    pausePreview()
                                    seekPreview(to: t)
                                    HapticManager.light()
                                }
                            )
                        }
                    }
                    .pulseCard(elevated: true)

                    // Metadata quick edit
                    VStack(alignment: .leading, spacing: 10) {
                        Text("INFORMATIONS")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        TextField("Titre du son", text: $titleText)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 11))

                        TextField("Artiste", text: $artistText)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 11))

                        if item.isVideo {
                            Toggle(isOn: $keepVideoAsCanvas) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Garder ce passage en fond animé (Canvas)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Text("La vidéo coupée tourne en boucle derrière la lecture")
                                        .font(.caption2)
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                            }
                            .tint(AppTheme.accent)
                            .padding(.top, 4)
                        }
                    }
                    .pulseCard(elevated: true)

                    // Confirm buttons
                    VStack(spacing: 10) {
                        Button {
                            cleanupPlayer()
                            let cleanTitle = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
                            let cleanArtist = artistText.trimmingCharacters(in: .whitespacesAndNewlines)
                            onConfirm(
                                TrimImportConfig(
                                    title: cleanTitle.isEmpty ? item.defaultTitle : cleanTitle,
                                    artist: cleanArtist.isEmpty ? item.defaultArtist : cleanArtist,
                                    album: item.defaultAlbum,
                                    startTime: startTime,
                                    endTime: endTime,
                                    isTrimmed: isTrimmed,
                                    keepVideoAsCanvas: item.isVideo && keepVideoAsCanvas
                                )
                            )
                            dismiss()
                        } label: {
                            Label(
                                isTrimmed ? "Couper & importer (\(MediaStorageManager.formatTimePrecise(keptDuration)))" : "Importer ce son",
                                systemImage: isTrimmed ? "scissors" : "arrow.down.circle.fill"
                            )
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.buttonPrimaryFg)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(isLoading)

                        if isTrimmed {
                            Button {
                                cleanupPlayer()
                                let cleanTitle = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
                                let cleanArtist = artistText.trimmingCharacters(in: .whitespacesAndNewlines)
                                onConfirm(
                                    TrimImportConfig(
                                        title: cleanTitle.isEmpty ? item.defaultTitle : cleanTitle,
                                        artist: cleanArtist.isEmpty ? item.defaultArtist : cleanArtist,
                                        album: item.defaultAlbum,
                                        startTime: 0,
                                        endTime: duration,
                                        isTrimmed: false,
                                        keepVideoAsCanvas: item.isVideo && keepVideoAsCanvas
                                    )
                                )
                                dismiss()
                            } label: {
                                Text("Importer tout sans couper")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(item.isVideo ? "Couper la vidéo" : "Couper l'audio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") {
                        cleanupPlayer()
                        onCancel()
                        dismiss()
                    }
                    .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .task {
                await prepareMedia()
            }
            .onDisappear {
                cleanupPlayer()
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    private func nudgeControl(label: String, time: Double, onMinus: @escaping () -> Void, onPlus: @escaping () -> Void) -> some View {
        VStack(spacing: 5) {
            Text("\(label) : \(MediaStorageManager.formatTimePrecise(time))")
                .font(.caption.monospacedDigit().weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)

            HStack(spacing: 8) {
                Button(action: onMinus) {
                    Text("-0.5s")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)

                Button(action: onPlus) {
                    Text("+0.5s")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @MainActor
    private func prepareMedia() async {
        titleText = item.defaultTitle
        artistText = item.defaultArtist
        keepVideoAsCanvas = keepCanvasDefault

        let d = await MediaStorageManager.probeDurationAsync(url: item.url)
        let safeDuration = max(0.5, d)
        duration = safeDuration
        startTime = 0
        endTime = safeDuration
        currentTime = 0

        let avPlayer = AVPlayer(url: item.url)
        avPlayer.actionAtItemEnd = .pause
        self.player = avPlayer

        let interval = CMTime(seconds: 0.08, preferredTimescale: 600)
        timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { cmTime in
            let sec = CMTimeGetSeconds(cmTime)
            guard sec.isFinite else { return }
            Task { @MainActor in
                currentTime = sec
                if isPlayingPreview && sec >= endTime - 0.04 {
                    let startCM = CMTime(seconds: startTime, preferredTimescale: 600)
                    avPlayer.seek(to: startCM, toleranceBefore: .zero, toleranceAfter: .zero)
                    avPlayer.play()
                }
            }
        }

        if item.isVideo {
            frames = await MediaStorageManager.generateFilmstripFrames(from: item.url, duration: safeDuration, count: 10)
        } else {
            waveformSamples = await WaveformScrubberView.extractWaveform(url: item.url, count: 44)
                ?? WaveformScrubberView.fallbackSamples(seed: item.id.uuidString, count: 44)
        }

        isLoading = false
    }

    private func togglePreviewPlayback() {
        guard let player else { return }
        if isPlayingPreview {
            pausePreview()
        } else {
            if currentTime < startTime || currentTime >= endTime - 0.1 {
                seekPreview(to: startTime)
            }
            player.play()
            isPlayingPreview = true
            HapticManager.light()
        }
    }

    private func pausePreview() {
        player?.pause()
        isPlayingPreview = false
    }

    private func seekPreview(to seconds: Double) {
        let clamped = max(0, min(duration, seconds))
        currentTime = clamped
        let cm = CMTime(seconds: clamped, preferredTimescale: 600)
        player?.seek(to: cm, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func cleanupPlayer() {
        if let observer = timeObserver, let player {
            player.removeTimeObserver(observer)
        }
        timeObserver = nil
        player?.pause()
        isPlayingPreview = false
        player = nil
    }
}

// MARK: - Filmstrip & Dual-Handle Trimmer Bar
private struct FilmstripTrimmerBar: View {
    let isVideo: Bool
    let frames: [UIImage]
    let waveform: [CGFloat]
    let duration: Double
    @Binding var startTime: Double
    @Binding var endTime: Double
    let currentTime: Double
    let minDuration: Double
    let onScrub: (Double) -> Void

    private enum DragHandle { case start, end, playhead }
    @State private var activeHandle: DragHandle?
    @State private var lastHapticBucket: Int = -1

    private let handleWidth: CGFloat = 16

    var body: some View {
        GeometryReader { geo in
            let totalW = max(1, geo.size.width)
            let h = geo.size.height
            let startX = CGFloat(startTime / duration) * totalW
            let endX = CGFloat(endTime / duration) * totalW
            let playX = CGFloat(max(0, min(1, currentTime / duration))) * totalW

            ZStack(alignment: .leading) {
                // Background filmstrip / audio waveform + dimmed excluded zones cleanly clipped together
                ZStack(alignment: .leading) {
                    if isVideo && !frames.isEmpty {
                        HStack(spacing: 0) {
                            ForEach(Array(frames.enumerated()), id: \.offset) { _, img in
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: totalW / CGFloat(frames.count), height: h)
                                    .clipped()
                            }
                        }
                    } else {
                        let bars = waveform.isEmpty ? WaveformScrubberView.fallbackSamples(seed: "trim", count: 40) : waveform
                        HStack(spacing: 2) {
                            ForEach(0..<bars.count, id: \.self) { idx in
                                Capsule()
                                    .fill(AppTheme.accent.opacity(0.75))
                                    .frame(
                                        width: max(2, (totalW - CGFloat(bars.count - 1) * 2) / CGFloat(bars.count)),
                                        height: max(6, bars[idx] * (h - 14))
                                    )
                            }
                        }
                        .frame(width: totalW, height: h)
                        .background(AppTheme.surfaceElevated)
                    }

                    // Dimmed excluded left & right zones
                    if startX > 0 {
                        Rectangle()
                            .fill(Color.black.opacity(0.62))
                            .frame(width: startX, height: h)
                    }
                    if endX < totalW {
                        Rectangle()
                            .fill(Color.black.opacity(0.62))
                            .frame(width: max(0, totalW - endX), height: h)
                            .offset(x: endX)
                    }
                }
                .frame(width: totalW, height: h)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                // Active selection border
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(AppTheme.accent, lineWidth: 3)
                    .frame(width: max(handleWidth * 2, endX - startX), height: h)
                    .offset(x: startX)

                // Playhead indicator
                Rectangle()
                    .fill(Color.white)
                    .frame(width: 2.5, height: h + 4)
                    .shadow(color: .black.opacity(0.6), radius: 2)
                    .offset(x: playX - 1.25)

                // Start handle
                trimHandle(isLeft: true, height: h)
                    .offset(x: max(0, min(endX - handleWidth, startX)))

                // End handle
                trimHandle(isLeft: false, height: h)
                    .offset(x: max(startX + handleWidth, min(totalW - handleWidth, endX - handleWidth)))
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if activeHandle == nil {
                            let sx = value.startLocation.x
                            let dStart = abs(sx - startX)
                            let dEnd = abs(sx - endX)
                            if dStart <= 34 && dStart <= dEnd {
                                activeHandle = .start
                            } else if dEnd <= 34 {
                                activeHandle = .end
                            } else {
                                activeHandle = .playhead
                            }
                        }

                        let ratio = max(0, min(1, Double(value.location.x / totalW)))
                        let targetSec = ratio * duration

                        switch activeHandle {
                        case .start:
                            let clamped = max(0, min(endTime - minDuration, targetSec))
                            startTime = clamped
                            onScrub(clamped)
                            triggerHalfSecondHaptic(clamped)
                        case .end:
                            let clamped = min(duration, max(startTime + minDuration, targetSec))
                            endTime = clamped
                            onScrub(clamped)
                            triggerHalfSecondHaptic(clamped)
                        case .playhead:
                            let clamped = max(startTime, min(endTime, targetSec))
                            onScrub(clamped)
                        case .none:
                            break
                        }
                    }
                    .onEnded { _ in
                        activeHandle = nil
                        lastHapticBucket = -1
                    }
            )
        }
    }

    private func trimHandle(isLeft: Bool, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(AppTheme.accent)
            .frame(width: handleWidth, height: height)
            .overlay(
                Image(systemName: isLeft ? "chevron.compact.left" : "chevron.compact.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AppTheme.accentForeground)
            )
    }

    private func triggerHalfSecondHaptic(_ seconds: Double) {
        let bucket = Int(seconds * 2)
        if bucket != lastHapticBucket {
            lastHapticBucket = bucket
            HapticManager.light()
        }
    }
}

// MARK: - Native AVPlayerLayer preview
private struct TrimmerVideoPreview: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> VideoContainerView {
        let v = VideoContainerView()
        v.playerLayer.videoGravity = .resizeAspectFill
        v.playerLayer.player = player
        return v
    }

    func updateUIView(_ uiView: VideoContainerView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }

    final class VideoContainerView: UIView {
        let playerLayer = AVPlayerLayer()

        override init(frame: CGRect) {
            super.init(frame: frame)
            layer.addSublayer(playerLayer)
        }

        required init?(coder: NSCoder) {
            super.init(coder: coder)
            layer.addSublayer(playerLayer)
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            playerLayer.frame = bounds
        }
    }
}
