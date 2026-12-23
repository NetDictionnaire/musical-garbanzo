import Foundation

struct LRCLibCandidate: Codable, Identifiable, Equatable {
    let id: Int
    let trackName: String?
    let artistName: String?
    let albumName: String?
    let duration: Double?
    let instrumental: Bool?
    let plainLyrics: String?
    let syncedLyrics: String?

    var bestLyrics: String? {
        if let synced = syncedLyrics?.trimmingCharacters(in: .whitespacesAndNewlines), !synced.isEmpty {
            return synced
        }
        if let plain = plainLyrics?.trimmingCharacters(in: .whitespacesAndNewlines), !plain.isEmpty {
            return plain
        }
        return nil
    }

    var isSynced: Bool {
        if let synced = syncedLyrics?.trimmingCharacters(in: .whitespacesAndNewlines), !synced.isEmpty {
            return true
        }
        return false
    }

    var displayTitle: String {
        trackName?.isEmpty == false ? trackName! : "Titre inconnu"
    }

    var displayArtist: String {
        artistName?.isEmpty == false ? artistName! : "Artiste inconnu"
    }
}

enum LyricsService {
    private static let genericArtists: Set<String> = [
        "artiste inconnu", "import photos", "fichiers", "photos",
        "tiktok", "instagram", "youtube", "youtube shorts", "lien direct", "inconnu"
    ]

    /// Builds a clean LRCLIB search query by removing noisy YouTube/TikTok suffixes and generic artists.
    static func defaultQuery(title: String, artist: String) -> String {
        let cleanedTitle = cleanTitle(title)
        let cleanedArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanedArtist.isEmpty && !genericArtists.contains(cleanedArtist.lowercased()) {
            return "\(cleanedArtist) \(cleanedTitle)".trimmingCharacters(in: .whitespaces)
        }
        return cleanedTitle
    }

    static func cleanTitle(_ raw: String) -> String {
        var s = raw
        let noisePatterns = [
            "\\([^)]*(slowed|reverb|sped\\s*up|nightcore|official|audio|video|clip|lyrics?|paroles|visualizer|edit|cut|bass\\s*boost|8d|hq|hd|4k)[^)]*\\)",
            "\\[[^\\]]*(slowed|reverb|sped\\s*up|nightcore|official|audio|video|clip|lyrics?|paroles|visualizer|edit|cut|bass\\s*boost|8d|hq|hd|4k)[^\\]]*\\]",
            "(?i)\\b(ft\\.|feat\\.|official video|official audio|lyrics?)\\b.*$"
        ]
        for pattern in noisePatterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(s.startIndex..., in: s)
                s = regex.stringByReplacingMatches(in: s, range: range, withTemplate: " ")
            }
        }
        return s
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Searches LRCLIB (free, public, open-source, no API key required) and ranks synced `.lrc` matches first.
    static func search(query: String, preferredDuration: Double? = nil) async throws -> [LRCLibCandidate] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        guard var comps = URLComponents(string: "https://lrclib.net/api/search") else {
            throw URLError(.badURL)
        }
        comps.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        guard let url = comps.url else { throw URLError(.badURL) }

        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("PulseWave/2.2.0 (https://github.com/NetDictionnaire/musical-garbanzo)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(
                domain: "PulseWave.Lyrics",
                code: code,
                userInfo: [NSLocalizedDescriptionKey: "Serveur paroles LRCLIB indisponible (code \(code))."]
            )
        }

        let decoded = try JSONDecoder().decode([LRCLibCandidate].self, from: data)
        let withLyrics = decoded.filter { $0.bestLyrics != nil }

        // Rank synced `.lrc` lyrics first, then closest duration
        return withLyrics.sorted { lhs, rhs in
            if lhs.isSynced != rhs.isSynced {
                return lhs.isSynced && !rhs.isSynced
            }
            if let target = preferredDuration, target > 5 {
                let dl = abs((lhs.duration ?? 9999) - target)
                let dr = abs((rhs.duration ?? 9999) - target)
                if abs(dl - dr) > 1.5 {
                    return dl < dr
                }
            }
            return false
        }
    }
}
