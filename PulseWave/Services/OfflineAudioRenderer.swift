import AVFoundation
import Foundation

enum OfflineAudioRenderer {
    /// Renders a track completely offline with speed, pitch-lock/vinyl shift,
    /// 10-band EQ, reverb mix, and optional `[startTime, endTime]` trim into a high-quality `.m4a` file.
    static func renderModifiedTrack(
        sourceURL: URL,
        outputBaseName: String,
        speed: Double,
        preservePitch: Bool,
        eqGains: [Float],
        reverbMix: Float,
        startTime: Double? = nil,
        endTime: Double? = nil
    ) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            let inputFile = try AVAudioFile(forReading: sourceURL)
            let format = inputFile.processingFormat
            let sampleRate = format.sampleRate
            guard sampleRate > 0, inputFile.length > 0 else {
                throw NSError(
                    domain: "PulseWave",
                    code: -30,
                    userInfo: [NSLocalizedDescriptionKey: "Fichier audio vide ou illisible."]
                )
            }

            let clampedSpeed = max(0.5, min(2.0, speed))
            let startSec = max(0, startTime ?? 0)
            let startFrame = min(inputFile.length - 1, AVAudioFramePosition(startSec * sampleRate))
            let totalEndFrame: AVAudioFramePosition
            if let end = endTime, end > startSec + 0.1 {
                totalEndFrame = min(inputFile.length, AVAudioFramePosition(end * sampleRate))
            } else {
                totalEndFrame = inputFile.length
            }
            let rawFrameCount = max(1, totalEndFrame - startFrame)
            let frameCount = AVAudioFrameCount(rawFrameCount)

            let engine = AVAudioEngine()
            let player = AVAudioPlayerNode()
            let timePitch = AVAudioUnitTimePitch()
            let eqNode = AVAudioUnitEQ(numberOfBands: 10)
            let reverbNode = AVAudioUnitReverb()

            timePitch.rate = Float(clampedSpeed)
            timePitch.pitch = preservePitch ? 0 : Float(1200.0 * log2(clampedSpeed))

            for (i, freq) in EQFrequencies.bands.enumerated() {
                let band = eqNode.bands[i]
                band.filterType = i == 0 ? .lowShelf : (i == EQFrequencies.bands.count - 1 ? .highShelf : .parametric)
                band.frequency = freq
                band.bandwidth = 1.0
                band.gain = i < eqGains.count ? max(EQFrequencies.minGain, min(EQFrequencies.maxGain, eqGains[i])) : 0
                band.bypass = false
            }

            reverbNode.loadFactoryPreset(.largeHall)
            reverbNode.wetDryMix = max(0, min(80, reverbMix))

            engine.attach(player)
            engine.attach(timePitch)
            engine.attach(eqNode)
            engine.attach(reverbNode)

            engine.connect(player, to: timePitch, format: format)
            engine.connect(timePitch, to: eqNode, format: format)
            engine.connect(eqNode, to: reverbNode, format: format)
            engine.connect(reverbNode, to: engine.mainMixerNode, format: format)

            let maxFrames: AVAudioFrameCount = 4096
            try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: maxFrames)
            try engine.start()

            player.scheduleSegment(inputFile, startingFrame: startFrame, frameCount: frameCount, at: nil, completionHandler: nil)
            player.play()

            let safeName = MediaStorageManager.sanitizeBaseName(outputBaseName)
            let outURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(safeName)_pulsewave_\(Int(Date().timeIntervalSince1970)).m4a")
            if FileManager.default.fileExists(atPath: outURL.path) {
                try? FileManager.default.removeItem(at: outURL)
            }

            let outSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: Int(format.channelCount),
                AVEncoderBitRateKey: 256_000,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            let outputFile = try AVAudioFile(
                forWriting: outURL,
                settings: outSettings,
                commonFormat: format.commonFormat,
                interleaved: format.isInterleaved
            )

            guard let renderBuffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: maxFrames) else {
                engine.stop()
                engine.disableManualRenderingMode()
                throw NSError(
                    domain: "PulseWave",
                    code: -31,
                    userInfo: [NSLocalizedDescriptionKey: "Impossible d'allouer le tampon audio hors-ligne."]
                )
            }

            let tailFrames = reverbMix > 1.0 ? AVAudioFramePosition(sampleRate * 1.4) : 0
            let targetFrames = AVAudioFramePosition(Double(rawFrameCount) / clampedSpeed) + tailFrames

            while engine.manualRenderingSampleTime < targetFrames {
                let remaining = targetFrames - engine.manualRenderingSampleTime
                let framesToRender = AVAudioFrameCount(min(AVAudioFramePosition(maxFrames), remaining))
                if framesToRender == 0 { break }
                let status = try engine.renderOffline(framesToRender, to: renderBuffer)
                switch status {
                case .success:
                    try outputFile.write(from: renderBuffer)
                case .insufficientDataFromInputNode:
                    break
                case .cannotDoInCurrentContext:
                    try await Task.sleep(for: .milliseconds(5))
                case .error:
                    throw NSError(
                        domain: "PulseWave",
                        code: -32,
                        userInfo: [NSLocalizedDescriptionKey: "Erreur durant le rendu audio hors-ligne."]
                    )
                @unknown default:
                    break
                }
            }

            player.stop()
            engine.stop()
            engine.disableManualRenderingMode()
            return outURL
        }.value
    }
}
