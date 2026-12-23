import AVFoundation
import Foundation
import MediaPlayer
import Observation
import SwiftData
import UIKit

@MainActor
@Observable
final class AudioEngineManager {
    // MARK: - Published Playback State (Deck A = Primary Player)
    var currentTrack: Track?
    var isPlaying: Bool = false
    var currentTime: Double = 0
    var duration: Double = 0
    var isPresentingNowPlaying: Bool = false
    var isShuffleEnabled: Bool = false
    var repeatMode: RepeatMode = .off

    // Queue & History
    var queue: [Track] = []
    var playedHistory: [Track] = []

    // Speed, Pitch, EQ & Reverb
    var playbackSpeed: Double = 1.0
    var preservePitch: Bool = true
    var activeEQPreset: EQPresetType = .flat
    var activeCustomPresetName: String?
    var eqGains: [Float] = Array(repeating: 0, count: 10)
    var reverbMix: Float = 0

    // Deck B (Live DJ Mixer: "Mix with another song")
    var mixTrack: Track?
    var isMixPlaying: Bool = false
    var mixCurrentTime: Double = 0
    var mixDuration: Double = 0
    var deckAVolume: Float = 1.0
    var deckBVolume: Float = 1.0
    /// `0.0` = 100% Deck A, `0.5` = 50/50 blend, `1.0` = 100% Deck B
    var crossfader: Double = 0.0

    // Live audio-reactive circular visualizer spectrum (64 normalized bins 0...1)
    var spectrumLevels: [Float] = Array(repeating: 0, count: 64)
    var bassLevel: Float = 0

    // A-B Loop markers on the waveform
    var loopA: Double?
    var loopB: Double?
    var isABLoopEnabled: Bool = false

    // Auto-DJ smooth transition state (Deck A -> Deck B)
    var isAutoDJRunning: Bool = false
    var autoDJProgress: Double = 0

    // 8D Spatial Audio Auto-Pan state
    var is8DEnabled: Bool = false
    var audio8DSpeed: Double = 0.14
    var audio8DWidth: Double = 0.92
    var current8DPan: Float = 0

    var errorMessage: String?

    var progress: Double {
        guard duration > 0 else { return 0 }
        return max(0, min(1, currentTime / duration))
    }

    var formattedCurrentTime: String { MediaStorageManager.formatTime(currentTime) }
    var formattedDuration: String { MediaStorageManager.formatTime(duration) }
    var formattedRemainingTime: String { "-\(MediaStorageManager.formatTime(max(0, duration - currentTime)))" }

    // MARK: - AVAudioEngine Graph
    private let engine = AVAudioEngine()
    private let playerA = AVAudioPlayerNode()
    private let playerB = AVAudioPlayerNode()
    private let mixerA = AVAudioMixerNode()
    private let mixerB = AVAudioMixerNode()
    private let blendMixer = AVAudioMixerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 10)
    private let reverbNode = AVAudioUnitReverb()
    private let spatialMixer = AVAudioMixerNode()

    private var fileA: AVAudioFile?
    private var fileB: AVAudioFile?
    private var seekOffsetA: Double = 0
    private var seekOffsetB: Double = 0
    private var scheduleTokenA: Int = 0
    private var scheduleTokenB: Int = 0
    private var isEngineConfigured = false
    private var isMeterTapInstalled = false
    private let meterThrottle = MeterThrottle()
    private var progressTask: Task<Void, Never>?
    private var autoDJTask: Task<Void, Never>?
    private var pan8DTask: Task<Void, Never>?
    private var pan8DPhase: Double = 0
    private var listenAccumulator: Double = 0
    private var isAutoCrossfading = false
    private var modelContextRef: ModelContext?

    init() {
        let settings = PlayerSettings.shared
        self.playbackSpeed = settings.playbackSpeed
        self.preservePitch = settings.preservePitch
        self.activeEQPreset = settings.selectedEQPreset
        self.reverbMix = settings.reverbMix
        self.eqGains = settings.selectedEQPreset == .custom ? settings.customEQGains : settings.selectedEQPreset.gains
        self.is8DEnabled = settings.audio8DEnabled
        self.audio8DSpeed = settings.audio8DSpeed
        self.audio8DWidth = settings.audio8DWidth
        configureAudioSession()
        configureEngineGraph()
        applyEQGains(eqGains, persist: false)
        applyReverb(mix: reverbMix, persist: false)
        applySpeedAndPitch(speed: playbackSpeed, preservePitch: preservePitch, persist: false)
        configureRemoteCommands()
        observeInterruptions()
    }

    func attachContext(_ context: ModelContext) {
        self.modelContextRef = context
    }

    // MARK: - Engine Setup
    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            print("AVAudioSession error: \(error.localizedDescription)")
        }
    }

    private func configureEngineGraph() {
        guard !isEngineConfigured else { return }
        isEngineConfigured = true

        // Configure 10 parametric peaking EQ bands
        for (i, freq) in EQFrequencies.bands.enumerated() {
            let band = eqNode.bands[i]
            band.filterType = i == 0 ? .lowShelf : (i == EQFrequencies.bands.count - 1 ? .highShelf : .parametric)
            band.frequency = freq
            band.bandwidth = 1.0
            band.gain = 0
            band.bypass = false
        }

        reverbNode.loadFactoryPreset(.largeHall)
        reverbNode.wetDryMix = 0

        engine.attach(playerA)
        engine.attach(playerB)
        engine.attach(mixerA)
        engine.attach(mixerB)
        engine.attach(blendMixer)
        engine.attach(timePitch)
        engine.attach(eqNode)
        engine.attach(reverbNode)
        engine.attach(spatialMixer)

        engine.connect(playerA, to: mixerA, format: nil)
        engine.connect(playerB, to: mixerB, format: nil)
        engine.connect(mixerA, to: blendMixer, format: nil)
        engine.connect(mixerB, to: blendMixer, format: nil)
        // Signal chain: Dual-deck mixer -> Time/Pitch -> 10-band EQ -> Reverb -> 8D Spatial Pan -> Main output
        engine.connect(blendMixer, to: timePitch, format: nil)
        engine.connect(timePitch, to: eqNode, format: nil)
        engine.connect(eqNode, to: reverbNode, format: nil)
        engine.connect(reverbNode, to: spatialMixer, format: nil)
        engine.connect(spatialMixer, to: engine.mainMixerNode, format: nil)

        applyCrossfader()
    }

    private func startEngineIfNeeded() {
        configureAudioSession()
        installSpectrumTapIfNeeded()
        guard !engine.isRunning else { return }
        do {
            try engine.start()
        } catch {
            errorMessage = "Erreur moteur audio : \(error.localizedDescription)"
        }
    }

    private func installSpectrumTapIfNeeded() {
        guard !isMeterTapInstalled else { return }
        let mixer = engine.mainMixerNode
        let format = mixer.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return }
        isMeterTapInstalled = true
        let throttle = meterThrottle
        mixer.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard throttle.shouldEmit(minInterval: 0.033) else { return }
            let result = AudioEngineManager.computeSpectrum(buffer: buffer, outputCount: 64)
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.applySpectrumFrame(bands: result.bands, bass: result.bass)
            }
        }
    }

    private func applySpectrumFrame(bands: [Float], bass: Float) {
        guard isPlaying || isMixPlaying else {
            decaySpectrumToZero()
            return
        }
        guard bands.count == 64 else { return }
        // Fast attack, smooth exponential decay for silky visualizer motion
        var updated = spectrumLevels
        if updated.count != 64 { updated = Array(repeating: 0, count: 64) }
        for i in 0..<64 {
            let target = bands[i]
            let prev = updated[i]
            updated[i] = target > prev ? prev * 0.28 + target * 0.72 : prev * 0.78 + target * 0.22
        }
        spectrumLevels = updated
        bassLevel = bass > bassLevel ? bassLevel * 0.35 + bass * 0.65 : bassLevel * 0.80 + bass * 0.20
    }

    private func decaySpectrumToZero() {
        if bassLevel > 0.005 {
            bassLevel *= 0.75
        } else {
            bassLevel = 0
        }
        var anyNonZero = false
        var updated = spectrumLevels
        for i in 0..<updated.count {
            updated[i] *= 0.78
            if updated[i] < 0.005 {
                updated[i] = 0
            } else {
                anyNonZero = true
            }
        }
        if anyNonZero || spectrumLevels.contains(where: { $0 > 0 }) {
            spectrumLevels = updated
        }
    }

    private final class MeterThrottle: @unchecked Sendable {
        private let lock = NSLock()
        private var lastTime: Double = 0

        func shouldEmit(minInterval: Double) -> Bool {
            let now = CFAbsoluteTimeGetCurrent()
            lock.lock()
            defer { lock.unlock() }
            if now - lastTime >= minInterval {
                lastTime = now
                return true
            }
            return false
        }
    }

    /// Safe pure-Swift 256-point radix-2 FFT producing 64 symmetrical normalized bars + bass energy.
    nonisolated private static func computeSpectrum(buffer: AVAudioPCMBuffer, outputCount: Int) -> (bands: [Float], bass: Float) {
        let frameLength = Int(buffer.frameLength)
        guard frameLength >= 64, let channels = buffer.floatChannelData else {
            return (Array(repeating: 0, count: outputCount), 0)
        }
        let ch0 = channels[0]
        let n = 256
        var real = [Float](repeating: 0, count: n)
        var imag = [Float](repeating: 0, count: n)
        let strideStep = max(1, frameLength / n)
        let twoPi = Float(2.0 * Double.pi)

        for i in 0..<n {
            let idx = min(frameLength - 1, i * strideStep)
            let hann = 0.5 * (1.0 - cos(twoPi * Float(i) / Float(n - 1)))
            real[i] = ch0[idx] * hann
        }

        // Bit-reversal permutation
        var j = 0
        for i in 1..<n {
            var bit = n >> 1
            while j & bit != 0 {
                j ^= bit
                bit >>= 1
            }
            j ^= bit
            if i < j {
                real.swapAt(i, j)
                imag.swapAt(i, j)
            }
        }

        // Iterative Cooley-Tukey FFT
        var len = 2
        while len <= n {
            let ang = -twoPi / Float(len)
            let wLenR = cos(ang)
            let wLenI = sin(ang)
            var i = 0
            while i < n {
                var wR: Float = 1.0
                var wI: Float = 0.0
                let half = len >> 1
                for k in 0..<half {
                    let uR = real[i + k]
                    let uI = imag[i + k]
                    let vR = real[i + k + half] * wR - imag[i + k + half] * wI
                    let vI = real[i + k + half] * wI + imag[i + k + half] * wR
                    real[i + k] = uR + vR
                    imag[i + k] = uI + vI
                    real[i + k + half] = uR - vR
                    imag[i + k + half] = uI - vI
                    let nextWR = wR * wLenR - wI * wLenI
                    wI = wR * wLenI + wI * wLenR
                    wR = nextWR
                }
                i += len
            }
            len <<= 1
        }

        let halfN = n / 2
        let halfOut = max(1, outputCount / 2)
        var halfBands = [Float](repeating: 0, count: halfOut)
        var bassSum: Float = 0
        let bassBins = 6

        for b in 0..<halfOut {
            // Log-spaced bin mapping so bass, mids and highs all look lively around the circle
            let f0 = Float(b) / Float(halfOut)
            let f1 = Float(b + 1) / Float(halfOut)
            let binStart = max(1, min(halfN - 1, Int(pow(Float(halfN - 1), f0))))
            let binEnd = max(binStart + 1, min(halfN, Int(pow(Float(halfN - 1), f1)) + 1))
            var peak: Float = 0
            for bin in binStart..<binEnd {
                let mag = sqrt(real[bin] * real[bin] + imag[bin] * imag[bin]) / Float(n / 4)
                if mag > peak { peak = mag }
            }
            // Gentle perceptual boost for upper frequencies
            let trebleTilt: Float = 1.0 + (Float(b) / Float(halfOut)) * 1.15
            let scaled = min(1.0, max(0.0, pow(peak * trebleTilt * 1.65, 0.72)))
            halfBands[b] = scaled
            if b < bassBins { bassSum += scaled }
        }

        // Mirror symmetrically around 360° (bass meets cleanly, classic circular visualizer look)
        var full = [Float](repeating: 0, count: outputCount)
        for i in 0..<halfOut {
            full[i] = halfBands[i]
            full[outputCount - 1 - i] = halfBands[i]
        }
        return (full, min(1.0, bassSum / Float(bassBins)))
    }

    // MARK: - Playback Controls (Deck A)
    func play(_ track: Track, contextTracks: [Track]? = nil, openPlayer: Bool = false) {
        if let current = currentTrack, current.id != track.id {
            playedHistory.append(current)
            if playedHistory.count > 50 { playedHistory.removeFirst() }
        }

        if let contextTracks {
            if let idx = contextTracks.firstIndex(where: { $0.id == track.id }) {
                var upcoming = Array(contextTracks[(idx + 1)...])
                if isShuffleEnabled { upcoming.shuffle() }
                queue = upcoming
            }
        }

        guard let url = ensureFileExists(track) else { return }

        do {
            let file = try AVAudioFile(forReading: url)
            scheduleTokenA += 1
            playerA.stop()
            fileA = file
            currentTrack = track
            seekOffsetA = 0
            currentTime = 0
            let sr = file.processingFormat.sampleRate
            duration = sr > 0 ? Double(file.length) / sr : track.durationSeconds
            if track.durationSeconds == 0 && duration > 0 {
                track.durationSeconds = duration
            }

            // Reconnect playerA with the file's native format for glitch-free HQ playback
            reconnectPlayer(playerA, to: mixerA, format: file.processingFormat)
            startEngineIfNeeded()

            // Load per-track audio profile if enabled, otherwise fall back to speed memory
            if PlayerSettings.shared.autoApplyTrackProfiles, track.perTrackProfileEnabled == true {
                let speed = track.preferredSpeed > 0 ? track.preferredSpeed : 1.0
                let pitchKeep = track.preferredPreservePitch ?? preservePitch
                applySpeedAndPitch(speed: speed, preservePitch: pitchKeep, persist: false)
                if let customGains = track.preferredEQGains {
                    activeEQPreset = .custom
                    activeCustomPresetName = "Profil du son"
                    applyEQGains(customGains, persist: false)
                } else if let presetRaw = track.preferredEQPresetRaw,
                          let preset = EQPresetType(rawValue: presetRaw) {
                    activeEQPreset = preset
                    activeCustomPresetName = nil
                    applyEQGains(preset.gains, persist: false)
                }
                if let rev = track.preferredReverbMix {
                    applyReverb(mix: rev, persist: false)
                }
                if let p8d = track.preferred8DEnabled {
                    set8DEnabled(p8d, persist: false)
                }
            } else if PlayerSettings.shared.rememberTrackSpeed, track.preferredSpeed > 0 {
                applySpeedAndPitch(speed: track.preferredSpeed, preservePitch: preservePitch, persist: false)
            }

            // Restore saved A-B loop markers for this track
            if let a = track.abLoopStart, let b = track.abLoopEnd, b > a + 0.3, b <= duration + 0.2 {
                loopA = a
                loopB = min(duration, b)
                isABLoopEnabled = false
            } else {
                loopA = track.abLoopStart
                loopB = track.abLoopEnd
                isABLoopEnabled = false
            }

            scheduleFrom(deck: .a, offsetSeconds: 0, file: file)
            playerA.play()
            isPlaying = true
            isAutoCrossfading = false

            track.playCount += 1
            track.lastPlayedAt = .now
            try? modelContextRef?.save()

            if openPlayer {
                isPresentingNowPlaying = true
            }
            updateNowPlayingInfo()
            startProgressLoop()
            update8DLoopState()
            HapticManager.tap()
        } catch {
            errorMessage = "Impossible de lire « \(track.title) » : \(error.localizedDescription)"
            HapticManager.error()
        }
    }

    func togglePlayPause() {
        guard currentTrack != nil else { return }
        if isPlaying {
            playerA.pause()
            isPlaying = false
            if !isMixPlaying {
                spectrumLevels = Array(repeating: 0, count: 64)
                bassLevel = 0
                stop8DLoop(resetPan: false)
            }
            HapticManager.light()
        } else {
            if fileA == nil, let track = currentTrack {
                play(track)
                return
            }
            startEngineIfNeeded()
            if currentTime >= max(0, duration - 0.15) {
                seek(to: 0)
            }
            playerA.play()
            isPlaying = true
            startProgressLoop()
            update8DLoopState()
            HapticManager.light()
        }
        updateNowPlayingInfo()
    }

    func seek(to seconds: Double) {
        guard let fileA else { return }
        let clamped = max(0, min(duration, seconds))
        scheduleTokenA += 1
        let wasPlaying = isPlaying
        playerA.stop()
        seekOffsetA = clamped
        currentTime = clamped
        scheduleFrom(deck: .a, offsetSeconds: clamped, file: fileA)
        if wasPlaying {
            startEngineIfNeeded()
            playerA.play()
        }
        updateNowPlayingInfo()
    }

    func playNext(automatic: Bool = false) {
        if repeatMode == .one, let current = currentTrack, automatic {
            seek(to: 0)
            if !isPlaying { togglePlayPause() }
            return
        }

        if let next = nextInQueue() {
            play(next)
            return
        }

        if repeatMode == .all, !playedHistory.isEmpty {
            let restartQueue = playedHistory
            playedHistory.removeAll()
            let first = restartQueue[0]
            queue = Array(restartQueue.dropFirst())
            play(first)
            return
        }

        if automatic {
            isPlaying = false
            currentTime = duration
            updateNowPlayingInfo()
        }
    }

    func playPrevious() {
        if currentTime > 3.0 {
            seek(to: 0)
            HapticManager.light()
            return
        }
        if let prev = playedHistory.popLast() {
            if let current = currentTrack {
                queue.insert(current, at: 0)
            }
            play(prev)
        } else {
            seek(to: 0)
        }
    }

    private func nextInQueue() -> Track? {
        guard !queue.isEmpty else { return nil }
        if isShuffleEnabled {
            let idx = Int.random(in: 0..<queue.count)
            return queue.remove(at: idx)
        }
        return queue.removeFirst()
    }

    // MARK: - Queue Management
    func addToQueue(_ track: Track) {
        queue.append(track)
        HapticManager.light()
    }

    func playNextInQueue(_ track: Track) {
        queue.insert(track, at: 0)
        HapticManager.light()
    }

    func removeFromQueue(at offsets: IndexSet) {
        queue.remove(atOffsets: offsets)
        HapticManager.warning()
    }

    func moveInQueue(from source: IndexSet, to destination: Int) {
        queue.move(fromOffsets: source, toOffset: destination)
    }

    func clearQueue() {
        queue.removeAll()
        HapticManager.warning()
    }

    func toggleShuffle() {
        isShuffleEnabled.toggle()
        HapticManager.selection()
    }

    func cycleRepeatMode() {
        repeatMode = repeatMode.next
        HapticManager.selection()
    }

    // MARK: - Speed, Pitch, EQ & Reverb Controls
    func applySpeedAndPitch(speed: Double, preservePitch: Bool? = nil, persist: Bool = true) {
        let clamped = max(0.5, min(2.0, speed))
        self.playbackSpeed = clamped
        if let preservePitch { self.preservePitch = preservePitch }

        timePitch.rate = Float(clamped)
        if self.preservePitch {
            timePitch.pitch = 0
        } else {
            // Exact vinyl/nightcore/slowed pitch shift: 1200 cents per octave
            timePitch.pitch = Float(1200.0 * log2(clamped))
        }

        if persist {
            PlayerSettings.shared.playbackSpeed = clamped
            PlayerSettings.shared.preservePitch = self.preservePitch
            currentTrack?.preferredSpeed = clamped
            try? modelContextRef?.save()
        }
        updateNowPlayingInfo()
    }

    func selectEQPreset(_ preset: EQPresetType) {
        activeEQPreset = preset
        activeCustomPresetName = nil
        let targetGains = preset == .custom ? PlayerSettings.shared.customEQGains : preset.gains
        applyEQGains(targetGains, persist: false)
        applyReverb(mix: preset == .custom ? PlayerSettings.shared.reverbMix : preset.defaultReverbMix, persist: true)
        PlayerSettings.shared.selectedEQPreset = preset

        // Nice touch: Slowed + Reverb Feel / Nightcore Bright gently inform speed only when tapped explicitly?
        // Keep speed decoupled so users control speed independently, just show a crisp hint in UI!
        HapticManager.selection()
    }

    func applyCustomPreset(_ preset: CustomEQPreset) {
        activeEQPreset = .custom
        activeCustomPresetName = preset.name
        applyEQGains(preset.gains, persist: true)
        applyReverb(mix: preset.reverbMix, persist: true)
        PlayerSettings.shared.selectedEQPreset = .custom
        HapticManager.selection()
    }

    func setEQBand(_ index: Int, gain: Float) {
        guard index >= 0 && index < 10 else { return }
        let clamped = max(EQFrequencies.minGain, min(EQFrequencies.maxGain, gain))
        eqGains[index] = clamped
        eqNode.bands[index].gain = clamped
        activeEQPreset = .custom
        activeCustomPresetName = nil
        PlayerSettings.shared.selectedEQPreset = .custom
        PlayerSettings.shared.customEQGains = eqGains
    }

    func applyEQGains(_ gains: [Float], persist: Bool = true) {
        guard gains.count == 10 else { return }
        for i in 0..<10 {
            let g = max(EQFrequencies.minGain, min(EQFrequencies.maxGain, gains[i]))
            eqGains[i] = g
            eqNode.bands[i].gain = g
        }
        if persist {
            PlayerSettings.shared.customEQGains = eqGains
        }
    }

    func applyReverb(mix: Float, persist: Bool = true) {
        let clamped = max(0, min(80, mix))
        reverbMix = clamped
        reverbNode.wetDryMix = clamped
        if persist {
            PlayerSettings.shared.reverbMix = clamped
        }
    }

    func setReverbRoom(_ preset: AVAudioUnitReverbPreset) {
        reverbNode.loadFactoryPreset(preset)
        HapticManager.selection()
    }

    // MARK: - Per-Track Audio Profile
    func saveCurrentAudioProfile(to track: Track) {
        track.perTrackProfileEnabled = true
        track.preferredSpeed = playbackSpeed
        track.preferredPreservePitch = preservePitch
        track.preferredEQPresetRaw = activeEQPreset.rawValue
        track.preferredEQGains = eqGains
        track.preferredReverbMix = reverbMix
        track.preferred8DEnabled = is8DEnabled
        try? modelContextRef?.save()
        HapticManager.success()
    }

    func clearAudioProfile(for track: Track) {
        track.perTrackProfileEnabled = false
        track.preferredPreservePitch = nil
        track.preferredEQPresetRaw = nil
        track.preferredEQGains = nil
        track.preferredReverbMix = nil
        track.preferred8DEnabled = nil
        try? modelContextRef?.save()
        HapticManager.warning()
    }

    // MARK: - 8D Spatial Auto-Pan Control
    func set8DEnabled(_ enabled: Bool, persist: Bool = true) {
        is8DEnabled = enabled
        if persist {
            PlayerSettings.shared.audio8DEnabled = enabled
        }
        if enabled {
            update8DLoopState()
        } else {
            stop8DLoop(resetPan: true)
        }
        HapticManager.selection()
    }

    func set8DParameters(speed: Double? = nil, width: Double? = nil) {
        if let speed {
            let clamped = max(0.06, min(0.35, speed))
            audio8DSpeed = clamped
            PlayerSettings.shared.audio8DSpeed = clamped
        }
        if let width {
            let clamped = max(0.2, min(1.0, width))
            audio8DWidth = clamped
            PlayerSettings.shared.audio8DWidth = clamped
        }
    }

    private func update8DLoopState() {
        guard is8DEnabled, (isPlaying || isMixPlaying) else {
            stop8DLoop(resetPan: !is8DEnabled)
            return
        }
        guard pan8DTask == nil else { return }
        pan8DTask = Task { @MainActor [weak self] in
            let stepSec = 0.033
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                guard let self, self.is8DEnabled, (self.isPlaying || self.isMixPlaying) else {
                    self?.pan8DTask = nil
                    return
                }
                self.pan8DPhase += 2.0 * Double.pi * self.audio8DSpeed * stepSec
                if self.pan8DPhase > 2.0 * Double.pi {
                    self.pan8DPhase -= 2.0 * Double.pi
                }
                let panValue = Float(sin(self.pan8DPhase) * self.audio8DWidth)
                self.spatialMixer.pan = panValue
                self.current8DPan = panValue
                // Subtle headphone depth feeling (gentle volume dip at extreme edges)
                let edgeDamp = Float(1.0 - abs(panValue) * 0.08)
                self.spatialMixer.outputVolume = edgeDamp
            }
        }
    }

    private func stop8DLoop(resetPan: Bool) {
        pan8DTask?.cancel()
        pan8DTask = nil
        if resetPan {
            spatialMixer.pan = 0
            spatialMixer.outputVolume = 1.0
            current8DPan = 0
        }
    }

    // MARK: - A-B Loop
    func setLoopA(at seconds: Double? = nil) {
        let t = max(0, min(duration, seconds ?? currentTime))
        loopA = t
        if let b = loopB, b <= t + 0.3 {
            loopB = nil
            isABLoopEnabled = false
        } else if loopB != nil {
            isABLoopEnabled = true
        }
        currentTrack?.abLoopStart = loopA
        currentTrack?.abLoopEnd = loopB
        try? modelContextRef?.save()
        HapticManager.selection()
    }

    func setLoopB(at seconds: Double? = nil) {
        let t = max(0, min(duration, seconds ?? currentTime))
        if let a = loopA, t > a + 0.3 {
            loopB = t
            isABLoopEnabled = true
        } else {
            loopA = 0
            loopB = max(0.5, t)
            isABLoopEnabled = true
        }
        currentTrack?.abLoopStart = loopA
        currentTrack?.abLoopEnd = loopB
        try? modelContextRef?.save()
        HapticManager.selection()
    }

    func toggleABLoop() {
        guard let a = loopA, let b = loopB, b > a + 0.3 else { return }
        isABLoopEnabled.toggle()
        if isABLoopEnabled && (currentTime < a || currentTime > b) {
            seek(to: a)
        }
        HapticManager.selection()
    }

    func clearABLoop() {
        loopA = nil
        loopB = nil
        isABLoopEnabled = false
        currentTrack?.abLoopStart = nil
        currentTrack?.abLoopEnd = nil
        try? modelContextRef?.save()
        HapticManager.light()
    }

    /// Reloads Deck A after replacing a track's audio file via re-trimming.
    func reloadIfCurrent(_ track: Track) {
        guard currentTrack?.id == track.id else { return }
        let wasPlaying = isPlaying
        play(track, openPlayer: false)
        if !wasPlaying {
            playerA.pause()
            isPlaying = false
        }
    }

    // MARK: - Auto-DJ Smooth Transition (Deck A -> Deck B)
    func triggerAutoDJTransition(duration transitionDuration: Double? = nil) {
        guard let deckBTrack = mixTrack, !isAutoDJRunning else { return }
        let totalDur = max(2.0, min(16.0, transitionDuration ?? PlayerSettings.shared.autoDJTransitionDuration))
        if !isMixPlaying {
            startEngineIfNeeded()
            if mixCurrentTime >= max(0, mixDuration - 0.15), let fileB {
                seekMix(to: 0, file: fileB)
            }
            playerB.play()
            isMixPlaying = true
            startProgressLoop()
        }
        crossfader = 0
        applyCrossfader()
        isAutoDJRunning = true
        autoDJProgress = 0
        HapticManager.medium()

        autoDJTask?.cancel()
        autoDJTask = Task { @MainActor [weak self] in
            let steps = max(20, Int(totalDur * 20))
            let stepMs = Int((totalDur / Double(steps)) * 1000)
            for step in 1...steps {
                try? await Task.sleep(for: .milliseconds(max(20, stepMs)))
                guard let self, !Task.isCancelled else { return }
                let t = Double(step) / Double(steps)
                self.autoDJProgress = t
                self.crossfader = t
                self.applyCrossfader()
            }
            guard let self else { return }
            self.isAutoDJRunning = false
            self.autoDJProgress = 1.0
            let resumeTime = self.mixCurrentTime
            self.stopAndClearMix()
            self.play(deckBTrack, openPlayer: false)
            if resumeTime > 0.2 {
                self.seek(to: resumeTime)
            }
            HapticManager.success()
        }
    }

    func cancelAutoDJTransition() {
        autoDJTask?.cancel()
        autoDJTask = nil
        isAutoDJRunning = false
        autoDJProgress = 0
    }

    // MARK: - Dual-Deck DJ Mixer ("Mix with another song")
    func loadMixTrack(_ track: Track, autoPlay: Bool = true) {
        guard let url = ensureFileExists(track) else { return }
        do {
            let file = try AVAudioFile(forReading: url)
            scheduleTokenB += 1
            playerB.stop()
            fileB = file
            mixTrack = track
            seekOffsetB = 0
            mixCurrentTime = 0
            let sr = file.processingFormat.sampleRate
            mixDuration = sr > 0 ? Double(file.length) / sr : track.durationSeconds

            reconnectPlayer(playerB, to: mixerB, format: file.processingFormat)
            startEngineIfNeeded()
            scheduleFrom(deck: .b, offsetSeconds: 0, file: file)

            if autoPlay {
                playerB.play()
                isMixPlaying = true
                if crossfader == 0 {
                    crossfader = 0.5
                    applyCrossfader()
                }
                startProgressLoop()
                update8DLoopState()
            }
            HapticManager.medium()
        } catch {
            errorMessage = "Impossible de charger le mix : \(error.localizedDescription)"
            HapticManager.error()
        }
    }

    func toggleMixPlayPause() {
        guard mixTrack != nil else { return }
        if isMixPlaying {
            playerB.pause()
            isMixPlaying = false
        } else {
            startEngineIfNeeded()
            if mixCurrentTime >= max(0, mixDuration - 0.15), let fileB {
                seekMix(to: 0, file: fileB)
            }
            playerB.play()
            isMixPlaying = true
            startProgressLoop()
        }
        HapticManager.light()
    }

    func seekMix(to seconds: Double) {
        guard let fileB else { return }
        seekMix(to: seconds, file: fileB)
    }

    private func seekMix(to seconds: Double, file: AVAudioFile) {
        let clamped = max(0, min(mixDuration, seconds))
        scheduleTokenB += 1
        let wasPlaying = isMixPlaying
        playerB.stop()
        seekOffsetB = clamped
        mixCurrentTime = clamped
        scheduleFrom(deck: .b, offsetSeconds: clamped, file: file)
        if wasPlaying {
            startEngineIfNeeded()
            playerB.play()
        }
    }

    func stopAndClearMix() {
        autoDJTask?.cancel()
        autoDJTask = nil
        isAutoDJRunning = false
        autoDJProgress = 0
        scheduleTokenB += 1
        playerB.stop()
        fileB = nil
        mixTrack = nil
        isMixPlaying = false
        mixCurrentTime = 0
        mixDuration = 0
        crossfader = 0
        applyCrossfader()
        HapticManager.warning()
    }

    func applyCrossfader() {
        let x = max(0, min(1, crossfader))
        // Equal-power crossfade curve for pro DJ smoothness
        let gainA = Float(cos(x * .pi / 2)) * deckAVolume
        let gainB = Float(sin(x * .pi / 2)) * deckBVolume
        mixerA.outputVolume = mixTrack == nil ? deckAVolume : gainA
        mixerB.outputVolume = mixTrack == nil ? 0 : gainB
    }

    // MARK: - Scheduling & Progress
    private enum Deck { case a, b }

    private func reconnectPlayer(_ player: AVAudioPlayerNode, to mixer: AVAudioMixerNode, format: AVAudioFormat) {
        engine.disconnectNodeOutput(player)
        engine.connect(player, to: mixer, format: format)
    }

    private func scheduleFrom(deck: Deck, offsetSeconds: Double, file: AVAudioFile) {
        let sr = file.processingFormat.sampleRate
        guard sr > 0 else { return }
        let startFrame = AVAudioFramePosition(max(0, offsetSeconds * sr))
        let totalFrames = file.length
        guard startFrame < totalFrames else { return }
        let frameCount = AVAudioFrameCount(totalFrames - startFrame)
        let token = deck == .a ? scheduleTokenA : scheduleTokenB
        let player = deck == .a ? playerA : playerB

        player.scheduleSegment(file, startingFrame: startFrame, frameCount: frameCount, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if deck == .a, self.scheduleTokenA == token, self.isPlaying {
                    self.playNext(automatic: true)
                } else if deck == .b, self.scheduleTokenB == token, self.isMixPlaying {
                    self.isMixPlaying = false
                    self.mixCurrentTime = self.mixDuration
                }
            }
        }
    }

    private func startProgressLoop() {
        progressTask?.cancel()
        progressTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard let self else { return }
                if self.isPlaying, let nodeTime = self.playerA.lastRenderTime, let playerTime = self.playerA.playerTime(forNodeTime: nodeTime) {
                    let elapsed = Double(playerTime.sampleTime) / playerTime.sampleRate
                    self.currentTime = max(0, min(self.duration, self.seekOffsetA + elapsed))

                    // Accumulate local listening stats (flush every ~5s to keep SwiftData super light)
                    self.listenAccumulator += 0.2
                    if self.listenAccumulator >= 5.0, let track = self.currentTrack {
                        track.totalListenSeconds = (track.totalListenSeconds ?? 0) + self.listenAccumulator
                        self.listenAccumulator = 0
                        try? self.modelContextRef?.save()
                    }

                    // A-B Loop enforcement
                    if self.isABLoopEnabled, let a = self.loopA, let b = self.loopB, b > a + 0.3 {
                        if self.currentTime >= b {
                            self.seek(to: a)
                            continue
                        }
                    }

                    self.checkAutoCrossfade()
                }
                if self.isMixPlaying, let nodeTime = self.playerB.lastRenderTime, let playerTime = self.playerB.playerTime(forNodeTime: nodeTime) {
                    let elapsed = Double(playerTime.sampleTime) / playerTime.sampleRate
                    self.mixCurrentTime = max(0, min(self.mixDuration, self.seekOffsetB + elapsed))
                }
                if !self.isPlaying && !self.isMixPlaying {
                    if self.listenAccumulator > 0.5, let track = self.currentTrack {
                        track.totalListenSeconds = (track.totalListenSeconds ?? 0) + self.listenAccumulator
                        self.listenAccumulator = 0
                        try? self.modelContextRef?.save()
                    }
                    return
                }
            }
        }
    }

    private func checkAutoCrossfade() {
        let settings = PlayerSettings.shared
        guard settings.autoCrossfadeEnabled,
              mixTrack == nil,
              !isAutoCrossfading,
              !queue.isEmpty,
              duration > settings.crossfadeDuration + 2 else { return }
        let remaining = duration - currentTime
        if remaining <= settings.crossfadeDuration && remaining > 0.2 {
            isAutoCrossfading = true
            playNext(automatic: true)
        }
    }

    private func ensureFileExists(_ track: Track) -> URL? {
        let url = track.audioURL
        if FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        errorMessage = "Fichier audio introuvable pour « \(track.title) »."
        HapticManager.error()
        return nil
    }

    // MARK: - Lock Screen & Control Center
    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if self?.isPlaying == false { self?.togglePlayPause() }
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if self?.isPlaying == true { self?.togglePlayPause() }
            }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playNext() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playPrevious() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: posEvent.positionTime) }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? playbackSpeed : 0.0
        ]
        if let artURL = track.artworkURL, let img = UIImage(contentsOfFile: artURL.path) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func observeInterruptions() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self,
                  let userInfo = notification.userInfo,
                  let typeVal = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeVal) else { return }
            Task { @MainActor in
                switch type {
                case .began:
                    if self.isPlaying { self.togglePlayPause() }
                case .ended:
                    if let optVal = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt,
                       AVAudioSession.InterruptionOptions(rawValue: optVal).contains(.shouldResume) {
                        if !self.isPlaying && self.currentTrack != nil {
                            self.togglePlayPause()
                        }
                    }
                @unknown default:
                    break
                }
            }
        }
    }
}
