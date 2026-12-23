import SwiftData
import SwiftUI

struct ListeningStatsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AudioEngineManager.self) private var audio
    @Query(sort: \Track.playCount, order: .reverse) private var tracks: [Track]
    @Query private var playlists: [Playlist]
    @State private var theme = ThemeManager.shared

    private var totalPlays: Int {
        tracks.reduce(0) { $0 + $1.playCount }
    }

    private var totalListenSeconds: Double {
        tracks.reduce(0) { $0 + $1.listenSeconds }
    }

    private var topTracks: [Track] {
        tracks.filter { $0.playCount > 0 }
            .sorted {
                if $0.playCount != $1.playCount { return $0.playCount > $1.playCount }
                return $0.listenSeconds > $1.listenSeconds
            }
            .prefix(5)
            .map { $0 }
    }

    private var sourceBreakdown: [(source: ImportSource, count: Int)] {
        var counts: [ImportSource: Int] = [:]
        for t in tracks { counts[t.source, default: 0] += 1 }
        return counts
            .map { (source: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }
    }

    private var tagBreakdown: [(tag: String, count: Int)] {
        var counts: [String: Int] = [:]
        for t in tracks {
            for tag in t.tags {
                counts[tag, default: 0] += 1
            }
        }
        return counts
            .map { (tag: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }
            .prefix(8)
            .map { $0 }
    }

    private var formattedTotalTime: String {
        let secs = Int(totalListenSeconds)
        let hours = secs / 3600
        let mins = (secs % 3600) / 60
        if hours > 0 { return "\(hours)h \(mins)m" }
        if mins > 0 { return "\(mins) min" }
        return "\(secs) s"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // KPI grid
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        kpiCard(title: "Temps d'écoute", value: formattedTotalTime, icon: "clock.fill", tint: AppTheme.accent)
                        kpiCard(title: "Écoutes totales", value: "\(totalPlays)", icon: "play.fill", tint: Color(hex: "#3B82F6"))
                        kpiCard(title: "Morceaux", value: "\(tracks.count)", icon: "music.note", tint: Color(hex: "#8B5CF6"))
                        kpiCard(title: "Playlists", value: "\(playlists.count)", icon: "music.note.list", tint: Color(hex: "#F59E0B"))
                    }

                    // Top 5 tracks
                    VStack(alignment: .leading, spacing: 12) {
                        Text("TOP 5 LES PLUS ÉCOUTÉS")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        if topTracks.isEmpty {
                            Text("Lance quelques sons pour voir ton classement personnel ici.")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.vertical, 8)
                        } else {
                            let maxPlays = max(1, topTracks.first?.playCount ?? 1)
                            ForEach(Array(topTracks.enumerated()), id: \.element.id) { idx, track in
                                Button {
                                    audio.play(track, contextTracks: topTracks)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 12) {
                                        Text(String(format: "%02d", idx + 1))
                                            .font(.subheadline.monospacedDigit().weight(.bold))
                                            .foregroundStyle(idx == 0 ? AppTheme.accent : AppTheme.textSecondary)
                                            .frame(width: 24)

                                        ArtworkView(track: track, size: 44, cornerRadius: 10)

                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack {
                                                Text(track.title)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(AppTheme.textPrimary)
                                                    .lineLimit(1)
                                                Spacer()
                                                Text("\(track.playCount)x")
                                                    .font(.caption.monospacedDigit().weight(.bold))
                                                    .foregroundStyle(AppTheme.accent)
                                            }
                                            GeometryReader { geo in
                                                ZStack(alignment: .leading) {
                                                    Capsule().fill(AppTheme.surfaceElevated)
                                                    Capsule()
                                                        .fill(AppTheme.accent)
                                                        .frame(width: max(8, geo.size.width * CGFloat(track.playCount) / CGFloat(maxPlays)))
                                                }
                                            }
                                            .frame(height: 5)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .pulseCard(elevated: true)

                    // Sources breakdown
                    if !sourceBreakdown.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("ORIGINE DES IMPORTS")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(AppTheme.textSecondary)

                            ForEach(sourceBreakdown, id: \.source.id) { item in
                                HStack {
                                    Image(systemName: item.source.icon)
                                        .foregroundStyle(Color(hex: item.source.accentHex))
                                        .frame(width: 22)
                                    Text(item.source.rawValue)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Spacer()
                                    Text("\(item.count) son\(item.count > 1 ? "s" : "")")
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                            }
                        }
                        .pulseCard(elevated: true)
                    }

                    // Top tags
                    if !tagBreakdown.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("AMBIANCES / TAGS")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(AppTheme.textSecondary)

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 8)], spacing: 8) {
                                ForEach(tagBreakdown, id: \.tag) { item in
                                    HStack(spacing: 4) {
                                        Text("#\(item.tag)")
                                            .font(.caption.weight(.bold))
                                        Text("(\(item.count))")
                                            .font(.caption2.monospacedDigit())
                                            .opacity(0.75)
                                    }
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .frame(maxWidth: .infinity)
                                    .background(AppTheme.surfaceElevated, in: Capsule())
                                }
                            }
                        }
                        .pulseCard(elevated: true)
                    }

                    Text("Toutes ces statistiques sont stockées 100 % localement sur ton iPhone.")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .padding(16)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Statistiques d'écoute")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    private func kpiCard(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(tint)
            Text(value)
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(AppTheme.textPrimary)
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pulseCard(elevated: true, padding: 14)
    }
}
