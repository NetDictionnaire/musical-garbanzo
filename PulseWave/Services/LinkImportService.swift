import Foundation
import UIKit

enum LinkImportError: LocalizedError {
    case invalidURL
    case missingCobaltURL(ImportSource)
    case extractorError(String)
    case downloadFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Le lien collé est invalide."
        case .missingCobaltURL(let source):
            return "Pour importer depuis \(source.rawValue), configure l'URL de ton serveur Cobalt v10 dans Réglages (icône engrenage). Les liens directs (.mp3, .m4a, .wav, .mp4) marchent déjà sans serveur."
        case .extractorError(let msg):
            return "Erreur d'extraction : \(msg)"
        case .downloadFailed(let msg):
            return "Échec du téléchargement : \(msg)"
        }
    }
}

struct ImportedLinkPayload: Sendable {
    let localAudioFileName: String
    let duration: Double
    let title: String
    let artist: String
    let source: ImportSource
    let artworkFileName: String?
    let dominantColorHex: String
}

enum LinkImportService {
    /// Tests reachability of a user-configured Cobalt v10/v11 instance.
    static func testCobaltInstance(baseURL: String) async throws -> String {
        guard let url = normalizedEndpoint(from: baseURL) else {
            throw LinkImportError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw LinkImportError.extractorError("Réponse HTTP \(code)")
        }
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let cobalt = json["cobalt"] as? [String: Any],
           let version = cobalt["version"] as? String {
            return "Cobalt v\(version) connecté !"
        }
        return "Serveur joignable (HTTP \(http.statusCode))"
    }

    static func importFromLink(
        rawURL: String,
        onStatus: @MainActor @escaping (String) -> Void
    ) async throws -> ImportedLinkPayload {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let originalURL = URL(string: trimmed),
              let scheme = originalURL.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            throw LinkImportError.invalidURL
        }

        let source = ImportSource.detect(from: trimmed)

        // Attempt public oEmbed metadata fetch in parallel for rich title/artist/cover!
        async let metaTask = fetchOEmbedMetadata(for: trimmed, source: source)

        let tempFile: URL
        var suggestedExt: String?
        var suggestedTitle: String?

        if source.requiresExtractorAPI {
            let base = PlayerSettings.shared.cobaltBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !base.isEmpty else {
                throw LinkImportError.missingCobaltURL(source)
            }
            await onStatus("Extraction audio \(source.rawValue)…")
            let cobaltResult = try await resolveWithCobalt(
                targetURL: trimmed,
                cobaltBaseURL: base,
                downloadMode: "audio",
                format: PlayerSettings.shared.importAudioFormat,
                bitrate: PlayerSettings.shared.importAudioBitrate
            )
            suggestedTitle = cobaltResult.filename
            suggestedExt = cobaltResult.ext

            await onStatus("Téléchargement haute qualité…")
            if let downloaded = try? await downloadToTempFile(from: cobaltResult.url, fallbackExt: suggestedExt ?? "mp3") {
                tempFile = downloaded
            } else {
                // Fallback for Cobalt v11 / Render containers where audio-only tunnel returns 0 bytes:
                // fetch video via downloadMode="auto" and extract AAC locally on the iPhone.
                await onStatus("Téléchargement vidéo & extraction locale…")
                let autoResult = try await resolveWithCobalt(
                    targetURL: trimmed,
                    cobaltBaseURL: base,
                    downloadMode: "auto",
                    format: PlayerSettings.shared.importAudioFormat,
                    bitrate: PlayerSettings.shared.importAudioBitrate
                )
                suggestedTitle = autoResult.filename ?? suggestedTitle
                suggestedExt = autoResult.ext
                tempFile = try await downloadToTempFile(from: autoResult.url, fallbackExt: suggestedExt ?? "mp4")
            }
        } else {
            suggestedExt = originalURL.pathExtension.isEmpty ? nil : originalURL.pathExtension.lowercased()
            await onStatus("Téléchargement haute qualité…")
            tempFile = try await downloadToTempFile(from: originalURL, fallbackExt: suggestedExt ?? "mp3")
        }
        defer { try? FileManager.default.removeItem(at: tempFile) }

        let finalAudio: (fileName: String, duration: Double)
        let ext = tempFile.pathExtension.lowercased()
        if MediaStorageManager.isVideoExtension(ext) {
            await onStatus("Extraction audio AAC 256 kbps…")
            finalAudio = try await MediaStorageManager.extractAudioAsM4A(from: tempFile)
        } else {
            finalAudio = try MediaStorageManager.saveAudioFile(from: tempFile, preferredExtension: suggestedExt ?? ext)
        }

        let oembed = await metaTask
        let fileMeta = await MediaStorageManager.readMetadata(from: MediaStorageManager.audioURL(for: finalAudio.fileName))

        let fallbackName = (suggestedTitle ?? originalURL.deletingPathExtension().lastPathComponent)
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let title = firstNonEmpty(oembed?.title, fileMeta.title, fallbackName, "Piste \(source.rawValue)")
        let artist = firstNonEmpty(oembed?.author, fileMeta.artist, source.rawValue)

        var artworkFileName: String?
        var dominantHex = source.accentHex

        if let thumbURLString = oembed?.thumbnailURL,
           let thumbURL = URL(string: thumbURLString),
           let (imgData, _) = try? await URLSession.shared.data(from: thumbURL),
           let saved = MediaStorageManager.saveCoverData(imgData) {
            artworkFileName = saved.fileName
            dominantHex = saved.dominantHex
        } else if let embeddedData = fileMeta.artworkData,
                  let saved = MediaStorageManager.saveCoverData(embeddedData) {
            artworkFileName = saved.fileName
            dominantHex = saved.dominantHex
        }

        return ImportedLinkPayload(
            localAudioFileName: finalAudio.fileName,
            duration: finalAudio.duration,
            title: title,
            artist: artist,
            source: source,
            artworkFileName: artworkFileName,
            dominantColorHex: dominantHex
        )
    }

    // MARK: - Cobalt v10/v11 REST API
    private static func resolveWithCobalt(
        targetURL: String,
        cobaltBaseURL: String,
        downloadMode: String = "audio",
        format: AudioExportFormat,
        bitrate: String
    ) async throws -> (url: URL, filename: String?, ext: String?) {
        guard let endpoint = normalizedEndpoint(from: cobaltBaseURL) else {
            throw LinkImportError.extractorError("URL Cobalt invalide.")
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 75
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = KeychainHelper.getCobaltToken(), !token.isEmpty {
            let value = token.lowercased().hasPrefix("bearer ") || token.lowercased().hasPrefix("api-key ")
                ? token
                : "Bearer \(token)"
            request.setValue(value, forHTTPHeaderField: "Authorization")
        }

        var payload: [String: Any] = [
            "url": targetURL,
            "downloadMode": downloadMode
        ]
        if downloadMode == "audio" {
            payload["audioFormat"] = format.rawValue
            payload["audioBitrate"] = bitrate
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw LinkImportError.extractorError("Réponse serveur invalide.")
        }

        let json = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        guard (200...299).contains(http.statusCode) else {
            let errObj = json["error"] as? [String: Any]
            let code = errObj?["code"] as? String ?? "HTTP \(http.statusCode)"
            throw LinkImportError.extractorError(code)
        }

        let status = json["status"] as? String ?? ""
        if status == "redirect" || status == "tunnel" {
            guard let urlStr = json["url"] as? String, let resolved = URL(string: urlStr) else {
                throw LinkImportError.extractorError("Lien audio absent de la réponse.")
            }
            let filename = json["filename"] as? String
            let ext = filename.flatMap { URL(fileURLWithPath: $0).pathExtension.lowercased() }
            let cleanName = filename.map { URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent }
            return (resolved, cleanName, (ext?.isEmpty == false ? ext : format.rawValue))
        }

        if status == "picker",
           let items = json["picker"] as? [[String: Any]],
           let first = items.first,
           let urlStr = first["url"] as? String,
           let resolved = URL(string: urlStr) {
            return (resolved, nil, format.rawValue)
        }

        if status == "error" {
            let errObj = json["error"] as? [String: Any]
            let code = errObj?["code"] as? String ?? "extraction impossible"
            throw LinkImportError.extractorError(code)
        }

        throw LinkImportError.extractorError("Statut Cobalt inattendu : \(status)")
    }

    private static func normalizedEndpoint(from raw: String) -> URL? {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.lowercased().hasPrefix("http://") && !trimmed.lowercased().hasPrefix("https://") {
            trimmed = "https://" + trimmed
        }
        return URL(string: trimmed)
    }

    // MARK: - Download Helper
    private static func downloadToTempFile(from url: URL, fallbackExt: String) async throws -> URL {
        var request = URLRequest(url: url)
        request.timeoutInterval = 90
        request.setValue("PulseWave/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        let (tempLocation, response) = try await URLSession.shared.download(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw LinkImportError.downloadFailed("HTTP \(code)")
        }

        let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
        let inferredExt: String
        if contentType.contains("audio/mpeg") || contentType.contains("mp3") {
            inferredExt = "mp3"
        } else if contentType.contains("audio/mp4") || contentType.contains("m4a") {
            inferredExt = "m4a"
        } else if contentType.contains("audio/wav") || contentType.contains("x-wav") {
            inferredExt = "wav"
        } else if contentType.contains("audio/ogg") || contentType.contains("opus") {
            inferredExt = "opus"
        } else if contentType.contains("video/mp4") {
            inferredExt = "mp4"
        } else if !url.pathExtension.isEmpty && url.pathExtension.count <= 5 {
            inferredExt = url.pathExtension.lowercased()
        } else {
            inferredExt = fallbackExt
        }

        let dest = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).\(inferredExt)")
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.moveItem(at: tempLocation, to: dest)
        let size = (try? FileManager.default.attributesOfItem(atPath: dest.path)[.size] as? NSNumber)?.int64Value ?? 0
        guard size > 0 else {
            try? FileManager.default.removeItem(at: dest)
            throw LinkImportError.downloadFailed("Le serveur a renvoyé un fichier vide (0 octet).")
        }
        return dest
    }

    // MARK: - Public oEmbed Metadata (YouTube & TikTok)
    private struct OEmbedInfo {
        let title: String?
        let author: String?
        let thumbnailURL: String?
    }

    private static func fetchOEmbedMetadata(for rawURL: String, source: ImportSource) async -> OEmbedInfo? {
        let encoded = rawURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? rawURL
        let endpointStr: String?
        switch source {
        case .youtube, .youtubeShorts:
            endpointStr = "https://www.youtube.com/oembed?url=\(encoded)&format=json"
        case .tiktok:
            endpointStr = "https://www.tiktok.com/oembed?url=\(encoded)"
        default:
            endpointStr = nil
        }
        guard let endpointStr, let url = URL(string: endpointStr) else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              http.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return OEmbedInfo(
            title: json["title"] as? String,
            author: json["author_name"] as? String,
            thumbnailURL: json["thumbnail_url"] as? String
        )
    }

    private static func firstNonEmpty(_ values: String?...) -> String {
        for v in values {
            if let t = v?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty {
                return t
            }
        }
        return "Sans titre"
    }
}
