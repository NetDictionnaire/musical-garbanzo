import AVFoundation
import Foundation
import ImageIO
import UIKit

enum MediaStorageManager {
    private static let fm = FileManager.default

    static var documentsURL: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var audioDir: URL { ensureDir("Audio") }
    static var coversDir: URL { ensureDir("Covers") }
    static var backgroundsDir: URL { ensureDir("Backgrounds") }

    private static func ensureDir(_ name: String) -> URL {
        let url = documentsURL.appendingPathComponent(name, isDirectory: true)
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    static func audioURL(for fileName: String) -> URL {
        audioDir.appendingPathComponent(fileName)
    }

    static func coverURL(for fileName: String) -> URL {
        coversDir.appendingPathComponent(fileName)
    }

    static func backgroundURL(for fileName: String) -> URL {
        backgroundsDir.appendingPathComponent(fileName)
    }

    static func sanitizeBaseName(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let str = String(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        return str.isEmpty ? "track" : String(str.prefix(40))
    }

    static func saveAudioFile(from sourceURL: URL, preferredExtension: String? = nil) throws -> (fileName: String, duration: Double) {
        let ext = (preferredExtension ?? sourceURL.pathExtension).lowercased()
        let finalExt = ext.isEmpty ? "m4a" : ext
        let fileName = "\(UUID().uuidString).\(finalExt)"
        let dest = audioURL(for: fileName)
        if fm.fileExists(atPath: dest.path) {
            try fm.removeItem(at: dest)
        }
        try fm.copyItem(at: sourceURL, to: dest)
        let duration = probeDuration(url: dest)
        return (fileName, duration)
    }

    /// Extracts high-quality stereo M4A audio (AAC 256 kbps) from a video or audio file,
    /// optionally trimmed to `[startTime, endTime]`.
    static func extractAudioAsM4A(
        from sourceURL: URL,
        startTime: Double? = nil,
        endTime: Double? = nil
    ) async throws -> (fileName: String, duration: Double) {
        let asset = AVURLAsset(url: sourceURL)
        let fileName = "\(UUID().uuidString).m4a"
        let dest = audioURL(for: fileName)
        if fm.fileExists(atPath: dest.path) {
            try? fm.removeItem(at: dest)
        }

        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        guard !audioTracks.isEmpty else {
            throw NSError(
                domain: "PulseWave",
                code: -10,
                userInfo: [NSLocalizedDescriptionKey: "Ce fichier vidéo ne contient aucune piste audio."]
            )
        }

        guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw NSError(
                domain: "PulseWave",
                code: -11,
                userInfo: [NSLocalizedDescriptionKey: "Impossible d'exporter l'audio depuis ce fichier."]
            )
        }

        exportSession.outputURL = dest
        exportSession.outputFileType = .m4a
        exportSession.shouldOptimizeForNetworkUse = true

        if let start = startTime, let end = endTime, end > start + 0.2 {
            let startCM = CMTime(seconds: max(0, start), preferredTimescale: 600)
            let durationCM = CMTime(seconds: max(0.2, end - max(0, start)), preferredTimescale: 600)
            exportSession.timeRange = CMTimeRange(start: startCM, duration: durationCM)
        }

        await exportSession.export()

        guard exportSession.status == .completed else {
            let reason = exportSession.error?.localizedDescription ?? "Erreur d'extraction audio."
            throw NSError(
                domain: "PulseWave",
                code: -12,
                userInfo: [NSLocalizedDescriptionKey: reason]
            )
        }

        let duration = probeDuration(url: dest)
        return (fileName, duration)
    }

    /// Exports a trimmed video segment as MP4 for the looping Spotify Canvas background.
    static func exportTrimmedVideo(
        from sourceURL: URL,
        startTime: Double,
        endTime: Double
    ) async throws -> String {
        let asset = AVURLAsset(url: sourceURL)
        let fileName = "\(UUID().uuidString).mp4"
        let dest = backgroundURL(for: fileName)
        if fm.fileExists(atPath: dest.path) {
            try? fm.removeItem(at: dest)
        }

        let preset = AVAssetExportSession.exportPresets(compatibleWith: asset).contains(AVAssetExportPreset1280x720)
            ? AVAssetExportPreset1280x720
            : AVAssetExportPresetHighestQuality

        guard let exportSession = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw NSError(
                domain: "PulseWave",
                code: -13,
                userInfo: [NSLocalizedDescriptionKey: "Impossible de découper cette vidéo."]
            )
        }

        exportSession.outputURL = dest
        exportSession.outputFileType = exportSession.supportedFileTypes.contains(.mp4) ? .mp4 : (exportSession.supportedFileTypes.first ?? .mov)
        exportSession.shouldOptimizeForNetworkUse = true

        let startCM = CMTime(seconds: max(0, startTime), preferredTimescale: 600)
        let durationCM = CMTime(seconds: max(0.2, endTime - max(0, startTime)), preferredTimescale: 600)
        exportSession.timeRange = CMTimeRange(start: startCM, duration: durationCM)

        await exportSession.export()

        guard exportSession.status == .completed else {
            let reason = exportSession.error?.localizedDescription ?? "Erreur lors de la découpe vidéo."
            throw NSError(
                domain: "PulseWave",
                code: -14,
                userInfo: [NSLocalizedDescriptionKey: reason]
            )
        }
        return fileName
    }

    static func saveCoverImage(_ image: UIImage) -> (fileName: String, dominantHex: String)? {
        let resized = resizeImage(image, maxDimension: 1000)
        guard let data = resized.jpegData(compressionQuality: 0.85) else { return nil }
        let fileName = "\(UUID().uuidString).jpg"
        let dest = coverURL(for: fileName)
        do {
            try data.write(to: dest, options: .atomic)
            let hex = extractDominantColorHex(from: resized) ?? "#1DB954"
            return (fileName, hex)
        } catch {
            return nil
        }
    }

    static func saveCoverData(_ data: Data) -> (fileName: String, dominantHex: String)? {
        guard let image = UIImage(data: data) else { return nil }
        return saveCoverImage(image)
    }

    static func saveBackgroundData(_ data: Data, fileExtension: String) throws -> String {
        let ext = fileExtension.lowercased().isEmpty ? "jpg" : fileExtension.lowercased()
        let fileName = "\(UUID().uuidString).\(ext)"
        let dest = backgroundURL(for: fileName)
        try data.write(to: dest, options: .atomic)
        return fileName
    }

    static func saveBackgroundFile(from sourceURL: URL, fileExtension: String? = nil) throws -> String {
        let ext = (fileExtension ?? sourceURL.pathExtension).lowercased()
        let finalExt = ext.isEmpty ? "mp4" : ext
        let fileName = "\(UUID().uuidString).\(finalExt)"
        let dest = backgroundURL(for: fileName)
        if fm.fileExists(atPath: dest.path) {
            try fm.removeItem(at: dest)
        }
        try fm.copyItem(at: sourceURL, to: dest)
        return fileName
    }

    /// Generates a crisp video thumbnail at a specific timestamp.
    static func generateThumbnail(
        from videoURL: URL,
        at seconds: Double = 0.5,
        maxDimension: CGFloat = 900
    ) async -> UIImage? {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxDimension, height: maxDimension)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.25, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.25, preferredTimescale: 600)
        let time = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        return await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { cgImage, _, _ in
                if let cgImage {
                    continuation.resume(returning: UIImage(cgImage: cgImage))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    /// Generates evenly-spaced thumbnail frames across a video for the import filmstrip trimmer.
    static func generateFilmstripFrames(
        from videoURL: URL,
        duration: Double,
        count: Int = 10
    ) async -> [UIImage] {
        guard duration > 0.1, count > 0 else { return [] }
        var frames: [UIImage] = []
        frames.reserveCapacity(count)
        let step = duration / Double(count)
        for i in 0..<count {
            let t = min(max(0, duration - 0.05), Double(i) * step + step * 0.35)
            if let img = await generateThumbnail(from: videoURL, at: t, maxDimension: 220) {
                frames.append(img)
            }
        }
        return frames
    }

    static func probeDurationAsync(url: URL) async -> Double {
        let asset = AVURLAsset(url: url)
        if let cm = try? await asset.load(.duration) {
            let secs = CMTimeGetSeconds(cm)
            if secs.isFinite && secs > 0 { return secs }
        }
        return probeDuration(url: url)
    }

    static func formatTimePrecise(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00.0" }
        let mins = Int(seconds) / 60
        let secs = seconds - Double(mins * 60)
        return String(format: "%d:%04.1f", mins, secs)
    }

    static func deleteTrackFiles(_ track: Track) {
        try? fm.removeItem(at: track.audioURL)
        if let art = track.artworkURL { try? fm.removeItem(at: art) }
        if let bg = track.backgroundMediaURL { try? fm.removeItem(at: bg) }
    }

    static func probeDuration(url: URL) -> Double {
        if let audioFile = try? AVAudioFile(forReading: url) {
            let sr = audioFile.processingFormat.sampleRate
            if sr > 0 {
                return Double(audioFile.length) / sr
            }
        }
        let asset = AVURLAsset(url: url)
        let secs = CMTimeGetSeconds(asset.duration)
        return secs.isFinite && secs > 0 ? secs : 0
    }

    static func resizeImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension else { return image }
        let scale = maxDimension / maxSide
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    /// Computes a vibrant Spotify-style dominant hex color from an image.
    static func extractDominantColorHex(from image: UIImage) -> String? {
        guard let cg = image.cgImage else { return nil }
        let w = 16, h = 16
        var raw = [UInt8](repeating: 0, count: w * h * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &raw,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

        var rSum: Double = 0, gSum: Double = 0, bSum: Double = 0, weightSum: Double = 0
        for i in stride(from: 0, to: raw.count, by: 4) {
            let r = Double(raw[i]) / 255.0
            let g = Double(raw[i + 1]) / 255.0
            let b = Double(raw[i + 2]) / 255.0
            let maxC = max(r, max(g, b))
            let minC = min(r, min(g, b))
            let sat = maxC > 0 ? (maxC - minC) / maxC : 0
            // Favor saturated, mid-bright colors like Spotify does
            let wgt = 0.2 + sat * 2.5 * (maxC > 0.12 && maxC < 0.94 ? 1.0 : 0.2)
            rSum += r * wgt
            gSum += g * wgt
            bSum += b * wgt
            weightSum += wgt
        }
        guard weightSum > 0 else { return nil }
        let r = Int(min(255, max(20, (rSum / weightSum) * 255)))
        let g = Int(min(255, max(20, (gSum / weightSum) * 255)))
        let b = Int(min(255, max(20, (bSum / weightSum) * 255)))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    static func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }

    static func readMetadata(from url: URL) async -> (title: String?, artist: String?, album: String?, artworkData: Data?) {
        let asset = AVURLAsset(url: url)
        var title: String?
        var artist: String?
        var album: String?
        var artworkData: Data?

        if let items = try? await asset.load(.commonMetadata) {
            for item in items {
                guard let key = item.commonKey else { continue }
                switch key {
                case .commonKeyTitle:
                    title = try? await item.load(.stringValue)
                case .commonKeyArtist:
                    artist = try? await item.load(.stringValue)
                case .commonKeyAlbumName:
                    album = try? await item.load(.stringValue)
                case .commonKeyArtwork:
                    artworkData = try? await item.load(.dataValue)
                default:
                    break
                }
            }
        }
        return (title, artist, album, artworkData)
    }

    static func isVideoExtension(_ ext: String) -> Bool {
        ["mp4", "mov", "m4v", "webm", "mkv", "avi"].contains(ext.lowercased())
    }

    static func isGIFData(_ data: Data) -> Bool {
        guard data.count >= 6 else { return false }
        let header = String(decoding: data.prefix(6), as: UTF8.self)
        return header == "GIF87a" || header == "GIF89a"
    }
}
