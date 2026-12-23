import AVFoundation
import SwiftUI

struct WaveformScrubberView: View {
    let audioURL: URL
    let trackID: UUID
    let currentTime: Double
    let duration: Double
    let playedColor: Color
    let unplayedColor: Color
    let textColor: Color
    var loopA: Double? = nil
    var loopB: Double? = nil
    var isLoopEnabled: Bool = false
    let onSeek: (Double) -> Void

    @State private var samples: [CGFloat] = []
    @State private var isDragging = false
    @State private var dragProgress: Double = 0
    @State private var lastHapticStep: Int = -1
    @State private var showRemaining = false

    private let barCount = 48

    private var effectiveProgress: Double {
        if isDragging { return dragProgress }
        guard duration > 0 else { return 0 }
        return max(0, min(1, currentTime / duration))
    }

    private var displayTime: Double {
        isDragging ? dragProgress * max(0, duration) : currentTime
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let activeSamples = samples.isEmpty ? Self.fallbackSamples(seed: trackID.uuidString, count: barCount) : samples
                let totalWidth = max(1, geo.size.width)
                let spacing: CGFloat = 2.5
                let barWidth = max(2, (totalWidth - spacing * CGFloat(activeSamples.count - 1)) / CGFloat(activeSamples.count))
                let maxBarHeight = geo.size.height

                ZStack(alignment: .leading) {
                    // Optional A-B loop highlight region behind the waveform
                    if let a = loopA, let b = loopB, duration > 0, b > a {
                        let startFrac = max(0, min(1, a / duration))
                        let endFrac = max(startFrac, min(1, b / duration))
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(AppTheme.accent.opacity(isLoopEnabled ? 0.22 : 0.10))
                            .frame(width: max(4, totalWidth * CGFloat(endFrac - startFrac)), height: maxBarHeight)
                            .offset(x: totalWidth * CGFloat(startFrac))
                    }

                    HStack(alignment: .center, spacing: spacing) {
                        ForEach(0..<activeSamples.count, id: \.self) { idx in
                            let barPos = Double(idx) / Double(max(1, activeSamples.count - 1))
                            let isPlayed = barPos <= effectiveProgress
                            let h = max(4, activeSamples[idx] * maxBarHeight)
                            Capsule()
                                .fill(isPlayed ? playedColor : unplayedColor)
                                .frame(width: barWidth, height: h)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

                    // A and B marker pins
                    if let a = loopA, duration > 0 {
                        let ax = totalWidth * CGFloat(max(0, min(1, a / duration)))
                        markerPin(label: "A", color: AppTheme.accent)
                            .offset(x: ax - 7)
                    }
                    if let b = loopB, duration > 0 {
                        let bx = totalWidth * CGFloat(max(0, min(1, b / duration)))
                        markerPin(label: "B", color: AppTheme.warning)
                            .offset(x: bx - 7)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let ratio = max(0, min(1, Double(value.location.x / totalWidth)))
                            isDragging = true
                            dragProgress = ratio
                            let step = Int(ratio * 20)
                            if step != lastHapticStep {
                                lastHapticStep = step
                                HapticManager.light()
                            }
                        }
                        .onEnded { value in
                            let ratio = max(0, min(1, Double(value.location.x / totalWidth)))
                            isDragging = false
                            lastHapticStep = -1
                            onSeek(ratio * max(0, duration))
                        }
                )
            }
            .frame(height: 46)

            HStack {
                Text(MediaStorageManager.formatTime(displayTime))
                Spacer()
                Button {
                    showRemaining.toggle()
                    HapticManager.light()
                } label: {
                    Text(
                        showRemaining
                            ? "-\(MediaStorageManager.formatTime(max(0, duration - displayTime)))"
                            : MediaStorageManager.formatTime(duration)
                    )
                }
                .buttonStyle(.plain)
            }
            .font(.caption.monospacedDigit().weight(.medium))
            .foregroundStyle(textColor)
        }
        .task(id: audioURL) {
            samples = await Self.extractWaveform(url: audioURL, count: barCount)
                ?? Self.fallbackSamples(seed: trackID.uuidString, count: barCount)
        }
    }

    private func markerPin(label: String, color: Color) -> some View {
        VStack(spacing: 1) {
            Text(label)
                .font(.system(size: 8, weight: .black))
                .foregroundStyle(color.luminance < 0.52 ? .white : .black)
                .frame(width: 14, height: 14)
                .background(color, in: Circle())
            Rectangle()
                .fill(color.opacity(0.9))
                .frame(width: 2, height: 32)
        }
        .allowsHitTesting(false)
    }

    static func fallbackSamples(seed: String, count: Int) -> [CGFloat] {
        var hash: UInt64 = 14695981039346656037
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }
        var vals: [CGFloat] = []
        vals.reserveCapacity(count)
        for i in 0..<count {
            hash ^= hash >> 12
            hash ^= hash << 25
            hash ^= hash >> 27
            let raw = Double((hash &* 2685821657736338717) % 1000) / 1000.0
            let envelope = sin(Double(i) / Double(max(1, count - 1)) * .pi)
            let shaped = 0.16 + (0.28 + 0.56 * envelope) * (0.35 + 0.65 * raw)
            vals.append(CGFloat(min(1.0, max(0.12, shaped))))
        }
        return vals
    }

    static func extractWaveform(url: URL, count: Int) async -> [CGFloat]? {
        await Task.detached(priority: .utility) {
            guard FileManager.default.fileExists(atPath: url.path),
                  let file = try? AVAudioFile(forReading: url) else {
                return nil
            }
            let totalFrames = file.length
            guard totalFrames > 0, count > 0 else { return nil }

            let framesPerBucket = max(1, totalFrames / Int64(count))
            let sampleChunk: AVAudioFrameCount = 1024
            guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: sampleChunk) else {
                return nil
            }

            var peaks: [Float] = []
            peaks.reserveCapacity(count)

            for i in 0..<count {
                let startFrame = min(totalFrames - 1, Int64(i) * framesPerBucket + framesPerBucket / 3)
                file.framePosition = startFrame
                let toRead = AVAudioFrameCount(min(Int64(sampleChunk), totalFrames - startFrame))
                if toRead == 0 {
                    peaks.append(0.15)
                    continue
                }
                do {
                    try file.read(into: buffer, frameCount: toRead)
                    var sumSq: Float = 0
                    let frameLen = Int(buffer.frameLength)
                    if let ch = buffer.floatChannelData?[0], frameLen > 0 {
                        for j in 0..<frameLen {
                            let s = ch[j]
                            sumSq += s * s
                        }
                        let rms = sqrt(sumSq / Float(frameLen))
                        peaks.append(rms)
                    } else {
                        peaks.append(0.15)
                    }
                } catch {
                    peaks.append(0.15)
                }
            }

            let maxPeak = peaks.max() ?? 1
            guard maxPeak > 0.0001 else { return nil }
            return peaks.map { p in
                let normalized = CGFloat(p / maxPeak)
                return min(1.0, max(0.14, pow(normalized, 0.72)))
            }
        }.value
    }
}
