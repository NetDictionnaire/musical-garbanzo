import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct LyricLine: Identifiable {
    let id: Int
    let time: Double?
    let text: String
}

struct LyricsSheet: View {
    @Bindable var track: Track
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @State private var theme = ThemeManager.shared
    @State private var settings = PlayerSettings.shared

    @State private var isEditing = false
    @State private var draft = ""
    @State private var showFileImporter = false
    @State private var showStyleSheet = false

    // Automatic LRCLIB search state
    @State private var searchQuery = ""
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var candidates: [LRCLibCandidate] = []
    @State private var showCandidatesSheet = false
    @State private var hasAutoSearched = false
    @State private var syncBanner: String?

    private var parsedLines: [LyricLine] {
        LyricsParser.parse(track.lyricsText ?? "")
    }

    private var isSyncedLRC: Bool {
        parsedLines.contains { $0.time != nil }
    }

    private var effectiveOffset: Double {
        track.lyricsOffsetSeconds ?? 0
    }

    private var activeLineID: Int? {
        guard isSyncedLRC else { return nil }
        let adjusted = audio.currentTime + effectiveOffset + 0.15
        var latest: LyricLine?
        for line in parsedLines {
            if let t = line.time, t <= adjusted {
                latest = line
            }
        }
        return latest?.id
    }

    private var effectiveStyle: EffectiveLyricsStyle {
        EffectiveLyricsStyle.resolve(for: track)
    }

    private var useLightInk: Bool {
        switch effectiveStyle.background {
        case .karaokePulse, .oledBlack:
            return true
        case .trackColor:
            return Color(hex: track.backgroundColorHex).luminance < 0.56
        case .appTheme:
            return theme.isDarkBackground
        }
    }

    private var baseInk: Color {
        useLightInk ? .white : AppTheme.textPrimary
    }

    private var mutedInk: Color {
        useLightInk ? Color.white.opacity(0.42) : AppTheme.textSecondary.opacity(0.55)
    }

    private var pastInk: Color {
        useLightInk ? Color.white.opacity(0.60) : AppTheme.textSecondary
    }

    var body: some View {
        let bass = CGFloat(audio.isPlaying ? audio.bassLevel : 0)
        let style = effectiveStyle

        NavigationStack {
            ZStack {
                lyricsBackground(style: style.background, bass: bass)

                VStack(spacing: 0) {
                    if isEditing {
                        editorContent
                    } else if parsedLines.isEmpty {
                        emptyAndSearchContent
                    } else {
                        syncedLyricsContent(style: style, bass: bass)
                    }

                    // Compact Spotify-style bottom playback + sync controls bar
                    if !isEditing {
                        miniControlFooter(style: style)
                    }
                }
            }
            .navigationTitle(track.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(useLightInk ? .dark : .light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(isEditing ? "Annuler" : "Éditer") {
                        if isEditing {
                            isEditing = false
                        } else {
                            draft = track.lyricsText ?? ""
                            isEditing = true
                        }
                    }
                    .foregroundStyle(baseInk.opacity(0.85))
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        HapticManager.tap()
                        showStyleSheet = true
                    } label: {
                        Text("Aa")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(baseInk)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(baseInk.opacity(0.14), in: Capsule())
                    }
                    .accessibilityLabel("Police et fond des paroles")

                    Button("OK") { dismiss() }
                        .fontWeight(.bold)
                        .foregroundStyle(useLightInk ? .white : AppTheme.accent)
                }
            }
            .onAppear {
                searchQuery = LyricsService.defaultQuery(title: track.title, artist: track.artist)
                if parsedLines.isEmpty && !hasAutoSearched {
                    hasAutoSearched = true
                    Task { await fetchLyrics(autoApplyFirst: true) }
                }
            }
            .sheet(isPresented: $showStyleSheet) {
                LyricsStyleSheet(track: track)
            }
            .sheet(isPresented: $showCandidatesSheet) {
                LyricsCandidatesSheet(
                    trackTitle: track.title,
                    candidates: candidates,
                    onSelect: { chosen in
                        applyCandidate(chosen)
                    }
                )
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.plainText, .text]
            ) { result in
                if case .success(let url) = result {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    if let content = try? String(contentsOf: url, encoding: .utf8) ?? String(contentsOf: url, encoding: .isoLatin1) {
                        track.lyricsText = content
                        draft = content
                        try? context.save()
                        PulseWaveBackupManager.scheduleAutoBackup(context: context)
                        isEditing = false
                        syncBanner = "Fichier paroles importé !"
                        HapticManager.success()
                    }
                }
            }
        }
        .preferredColorScheme(useLightInk ? .dark : theme.colorScheme)
    }

    // MARK: - Subviews
    private var editorContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Colle tes paroles ou du format .lrc ([00:12.50] Ma ligne)")
                    .font(.caption)
                    .foregroundStyle(baseInk.opacity(0.7))
                Spacer()
                Button {
                    showFileImporter = true
                } label: {
                    Label(".lrc/.txt", systemImage: "folder.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(useLightInk ? .white : AppTheme.accent)
                }
            }

            // Quick search bar right inside editor too
            HStack(spacing: 8) {
                TextField("Artiste Titre…", text: $searchQuery)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10))
                Button {
                    Task { await fetchLyrics(autoApplyFirst: false) }
                } label: {
                    if isSearching {
                        ProgressView().frame(width: 24, height: 24)
                    } else {
                        Label("Chercher", systemImage: "magnifyingglass")
                            .font(.caption.weight(.bold))
                    }
                }
                .foregroundStyle(useLightInk ? .white : AppTheme.accent)
                .buttonStyle(.plain)
            }

            TextEditor(text: $draft)
                .font(.body)
                .foregroundStyle(AppTheme.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(12)
                .background(AppTheme.surfaceElevated.opacity(0.95), in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(AppTheme.border, lineWidth: 1))

            Button {
                let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                track.lyricsText = trimmed.isEmpty ? nil : draft
                try? context.save()
                PulseWaveBackupManager.scheduleAutoBackup(context: context)
                isEditing = false
                HapticManager.success()
            } label: {
                Text("Enregistrer les paroles")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(useLightInk ? Color(hex: "#151822") : AppTheme.buttonPrimaryFg)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(useLightInk ? Color.white : AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 15))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
    }

    private var emptyAndSearchContent: some View {
        ScrollView {
            VStack(spacing: 16) {
                Spacer(minLength: 26)
                Image(systemName: isSearching ? "waveform" : "quote.bubble.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(baseInk.opacity(0.85))

                Text(isSearching ? "Recherche des paroles…" : "Trouver les paroles")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(baseInk)

                Text("Recherche automatique gratuite (LRCLIB) de paroles synchronisées .lrc — enregistrées ensuite hors-ligne sur ton iPhone.")
                    .font(.caption)
                    .foregroundStyle(baseInk.opacity(0.68))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)

                if isSearching {
                    ProgressView()
                        .tint(baseInk)
                        .padding(.vertical, 8)
                }

                // Editable search field
                HStack(spacing: 8) {
                    TextField("Artiste et titre…", text: $searchQuery)
                        .font(.subheadline)
                        .foregroundStyle(baseInk)
                        .submitLabel(.search)
                        .onSubmit {
                            Task { await fetchLyrics(autoApplyFirst: false) }
                        }
                    if !searchQuery.isEmpty {
                        Button { searchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(baseInk.opacity(0.5))
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(baseInk.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 18)

                Button {
                    Task { await fetchLyrics(autoApplyFirst: false) }
                } label: {
                    Label("Rechercher automatiquement", systemImage: "magnifyingglass")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(useLightInk ? Color(hex: "#151822") : AppTheme.buttonPrimaryFg)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(useLightInk ? Color.white : AppTheme.buttonPrimaryBg, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isSearching || searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .padding(.horizontal, 18)

                if let err = searchError {
                    Text(err)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color(hex: "#FCA5A5"))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 22)
                }

                if !candidates.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("RÉSULTATS TROUVÉS (\(candidates.count))")
                            .font(.caption2.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(baseInk.opacity(0.65))
                            .padding(.horizontal, 18)

                        ForEach(candidates.prefix(8)) { cand in
                            candidateRow(cand)
                                .padding(.horizontal, 18)
                        }
                    }
                    .padding(.top, 6)
                }

                HStack(spacing: 12) {
                    Button {
                        draft = ""
                        isEditing = true
                    } label: {
                        Text("Coller texte")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(baseInk)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(baseInk.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        showFileImporter = true
                    } label: {
                        Text("Importer .lrc")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(baseInk)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(baseInk.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 6)
            }
            .padding(.bottom, 24)
        }
    }

    private func syncedLyricsContent(style: EffectiveLyricsStyle, bass: CGFloat) -> some View {
        let baseFontSize: CGFloat = 23.0 * CGFloat(style.scale)
        let activeFontSize: CGFloat = 27.0 * CGFloat(style.scale)
        let align: TextAlignment = style.centered ? .center : .leading
        let frameAlign: Alignment = style.centered ? .center : .leading

        return ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: style.centered ? .center : .leading, spacing: 18) {
                    // Compact status & auto-search chip bar
                    HStack(spacing: 8) {
                        if isSyncedLRC {
                            Text("SYNC .LRC")
                                .font(.system(size: 9, weight: .black))
                                .tracking(0.6)
                                .foregroundStyle(useLightInk ? Color(hex: "#151822") : .white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(useLightInk ? Color.white : AppTheme.accent, in: Capsule())
                        }
                        if let banner = syncBanner {
                            Text(banner)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(baseInk.opacity(0.8))
                                .lineLimit(1)
                        }
                        Spacer()
                        Button {
                            Task { await fetchLyrics(autoApplyFirst: false) }
                        } label: {
                            HStack(spacing: 4) {
                                if isSearching {
                                    ProgressView().scaleEffect(0.7).tint(baseInk)
                                } else {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                Text(candidates.count > 1 ? "Autres (\(candidates.count))" : "Rechercher")
                                    .font(.caption2.weight(.bold))
                            }
                            .foregroundStyle(baseInk)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(baseInk.opacity(0.14), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.bottom, 6)

                    // Top breathing spacer so line #1 can center cleanly Spotify-style
                    Color.clear.frame(height: 60)

                    ForEach(parsedLines) { line in
                        let isActive = line.id == activeLineID
                        let isPast: Bool = {
                            guard let t = line.time, isSyncedLRC else { return false }
                            return t < (audio.currentTime + effectiveOffset) && !isActive
                        }()
                        let lineColor: Color = {
                            if !isSyncedLRC { return baseInk }
                            if isActive { return baseInk }
                            return isPast ? pastInk : mutedInk
                        }()

                        Button {
                            if let t = line.time {
                                audio.seek(to: max(0, t - effectiveOffset))
                                HapticManager.light()
                            }
                        } label: {
                            Text(line.text)
                                .font(style.font.swiftUIFont(size: isActive ? activeFontSize : baseFontSize, isActive: isActive || !isSyncedLRC))
                                .foregroundStyle(lineColor)
                                .multilineTextAlignment(align)
                                .frame(maxWidth: .infinity, alignment: frameAlign)
                                .shadow(
                                    color: style.background == .karaokePulse && isActive
                                        ? Color(hex: track.backgroundColorHex).opacity(0.65 + Double(bass) * 0.35)
                                        : .clear,
                                    radius: isActive ? 10 + bass * 10 : 0
                                )
                                .scaleEffect(isActive ? 1.03 + bass * 0.025 : 1.0, anchor: style.centered ? .center : .leading)
                                .padding(.vertical, 2)
                                .id(line.id)
                                .animation(.spring(response: 0.32, dampingFraction: 0.82), value: isActive)
                        }
                        .buttonStyle(.plain)
                        .disabled(line.time == nil)
                    }

                    Color.clear.frame(height: 110)
                }
                .padding(.horizontal, 24)
                .padding(.top, 10)
            }
            .onChange(of: activeLineID) { _, newID in
                if let newID {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
                        proxy.scrollTo(newID, anchor: .center)
                    }
                }
            }
        }
    }

    private func miniControlFooter(style: EffectiveLyricsStyle) -> some View {
        VStack(spacing: 8) {
            if isSyncedLRC {
                HStack(spacing: 10) {
                    Text("Synchro :")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(baseInk.opacity(0.65))
                    Button("-0.5s") {
                        track.lyricsOffsetSeconds = (track.lyricsOffsetSeconds ?? 0) - 0.5
                        try? context.save()
                        PulseWaveBackupManager.scheduleAutoBackup(context: context)
                        HapticManager.light()
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(baseInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(baseInk.opacity(0.14), in: Capsule())

                    Text(String(format: "%+.1fs", effectiveOffset))
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .foregroundStyle(baseInk)
                        .frame(width: 44)

                    Button("+0.5s") {
                        track.lyricsOffsetSeconds = (track.lyricsOffsetSeconds ?? 0) + 0.5
                        try? context.save()
                        PulseWaveBackupManager.scheduleAutoBackup(context: context)
                        HapticManager.light()
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(baseInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(baseInk.opacity(0.14), in: Capsule())

                    Spacer()

                    if abs(effectiveOffset) > 0.01 {
                        Button("0s") {
                            track.lyricsOffsetSeconds = nil
                            try? context.save()
                            PulseWaveBackupManager.scheduleAutoBackup(context: context)
                            HapticManager.light()
                        }
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(baseInk.opacity(0.75))
                    }
                }
            }

            HStack(spacing: 14) {
                Button {
                    audio.playPrevious()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(baseInk)
                }

                Button {
                    audio.togglePlayPause()
                } label: {
                    Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(useLightInk ? Color(hex: "#151822") : AppTheme.buttonPrimaryFg)
                        .frame(width: 44, height: 44)
                        .background(useLightInk ? Color.white : AppTheme.buttonPrimaryBg, in: Circle())
                }

                Button {
                    audio.playNext()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(baseInk)
                }

                Spacer()

                Text("\(MediaStorageManager.formatTime(audio.currentTime)) / \(MediaStorageManager.formatTime(audio.duration))")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(baseInk.opacity(0.75))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(
            (useLightInk ? Color.black.opacity(0.28) : AppTheme.card.opacity(0.95))
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func candidateRow(_ cand: LRCLibCandidate) -> some View {
        Button {
            applyCandidate(cand)
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(cand.displayTitle)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(baseInk)
                        .lineLimit(1)
                    Text("\(cand.displayArtist) · \(MediaStorageManager.formatTime(cand.duration ?? 0))")
                        .font(.caption)
                        .foregroundStyle(baseInk.opacity(0.68))
                        .lineLimit(1)
                }
                Spacer()
                if cand.isSynced {
                    Text("SYNC")
                        .font(.system(size: 9, weight: .black))
                        .foregroundStyle(useLightInk ? Color(hex: "#151822") : .white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(useLightInk ? Color.white : AppTheme.accent, in: Capsule())
                }
            }
            .padding(12)
            .background(baseInk.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Background Styles
    @ViewBuilder
    private func lyricsBackground(style: LyricsBackgroundStyle, bass: CGFloat) -> some View {
        switch style {
        case .appTheme:
            AppTheme.background.ignoresSafeArea()
        case .oledBlack:
            Color.black.ignoresSafeArea()
        case .trackColor:
            let c = Color(hex: track.backgroundColorHex)
            LinearGradient(
                colors: [c, c.blended(with: .black, amount: 0.35)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        case .karaokePulse:
            karaokeBackground(bass: bass)
        }
    }

    @ViewBuilder
    private func karaokeBackground(bass: CGFloat) -> some View {
        let base = Color(hex: track.backgroundColorHex)
        let secondary = base.blended(with: Color(hex: "#8B5CF6"), amount: 0.35)

        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)

            ZStack {
                Color(hex: "#0A0B10")

                if let url = track.artworkURL, let img = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: w, height: h)
                        .scaleEffect(1.12 + bass * 0.08)
                        .blur(radius: 44)
                        .opacity(0.42 + Double(bass) * 0.25)
                        .clipped()
                }

                Circle()
                    .fill(base.opacity(0.40 + Double(bass) * 0.38))
                    .frame(width: w * (0.95 + bass * 0.22), height: w * (0.95 + bass * 0.22))
                    .blur(radius: 70)
                    .offset(x: -w * 0.22, y: -h * 0.24)

                Circle()
                    .fill(secondary.opacity(0.32 + Double(bass) * 0.34))
                    .frame(width: w * (0.85 + bass * 0.26), height: w * (0.85 + bass * 0.26))
                    .blur(radius: 80)
                    .offset(x: w * 0.26, y: h * 0.22)

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.28),
                        Color.black.opacity(0.18),
                        Color.black.opacity(0.55)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .ignoresSafeArea()
        .animation(.easeOut(duration: 0.14), value: bass)
    }

    // MARK: - Actions
    @MainActor
    private func fetchLyrics(autoApplyFirst: Bool) async {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        isSearching = true
        searchError = nil
        defer { isSearching = false }

        do {
            let results = try await LyricsService.search(query: q, preferredDuration: track.durationSeconds)
            candidates = results
            if results.isEmpty {
                searchError = "Aucune parole trouvée pour « \(q) ». Essaie d'ajuster le titre ou l'artiste."
            } else if autoApplyFirst, let first = results.first {
                applyCandidate(first)
            } else if !parsedLines.isEmpty {
                showCandidatesSheet = true
            }
        } catch {
            searchError = error.localizedDescription
        }
    }

    private func applyCandidate(_ cand: LRCLibCandidate) {
        guard let lyrics = cand.bestLyrics else { return }
        track.lyricsText = lyrics
        track.lyricsOffsetSeconds = nil
        try? context.save()
        PulseWaveBackupManager.scheduleAutoBackup(context: context)
        syncBanner = cand.isSynced ? "Synchro chargée depuis LRCLIB" : "Paroles chargées (texte simple)"
        HapticManager.success()
    }
}

// MARK: - Candidates Picker Sheet
private struct LyricsCandidatesSheet: View {
    let trackTitle: String
    let candidates: [LRCLibCandidate]
    let onSelect: (LRCLibCandidate) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var theme = ThemeManager.shared

    var body: some View {
        NavigationStack {
            List {
                ForEach(candidates) { cand in
                    Button {
                        onSelect(cand)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(cand.displayTitle)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("\(cand.displayArtist) · \(MediaStorageManager.formatTime(cand.duration ?? 0))")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            if cand.isSynced {
                                Text("SYNC")
                                    .pulsePill(background: AppTheme.accent.opacity(0.18), foreground: AppTheme.accent)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                    .listRowBackground(AppTheme.background)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Choisir une version")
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

// MARK: - Per-Track & Global Lyrics Font + Background Customizer (`Aa`)
struct LyricsStyleSheet: View {
    @Bindable var track: Track
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var settings = PlayerSettings.shared
    @State private var theme = ThemeManager.shared

    /// `0` = Global, `1` = Only this track
    @State private var scope: Int = 0
    @State private var selectedFont: LyricsFontStyle = .modern
    @State private var fontScale: Double = 1.0
    @State private var selectedBG: LyricsBackgroundStyle = .karaokePulse
    @State private var centered: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 8) {
                        Picker("Portée", selection: $scope) {
                            Text("Toute l'app").tag(0)
                            Text("Ce son seulement").tag(1)
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: scope) { _, newScope in
                            loadState(forScope: newScope)
                            HapticManager.selection()
                        }

                        if scope == 1 && track.hasCustomLyricsStyle {
                            Button("Revenir aux réglages globaux") {
                                track.lyricsFontStyleRaw = nil
                                track.lyricsFontScale = nil
                                track.lyricsBackgroundRaw = nil
                                track.lyricsCentered = nil
                                try? context.save()
                                PulseWaveBackupManager.scheduleAutoBackup(context: context)
                                scope = 0
                                loadState(forScope: 0)
                                HapticManager.warning()
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.danger)
                        }
                    }

                    // Live font preview
                    Text("Je trace ma route dans la nuit…")
                        .font(selectedFont.swiftUIFont(size: 23 * CGFloat(fontScale), isActive: true))
                        .foregroundStyle(AppTheme.textPrimary)
                        .multilineTextAlignment(centered ? .center : .leading)
                        .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
                        .padding(18)
                        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(AppTheme.border, lineWidth: 1))

                    // Font picker (police)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("POLICE D'ÉCRITURE")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(LyricsFontStyle.allCases) { font in
                                let active = selectedFont == font
                                Button {
                                    selectedFont = font
                                    saveState()
                                    HapticManager.selection()
                                } label: {
                                    Text(font.rawValue)
                                        .font(font.swiftUIFont(size: 15, isActive: active))
                                        .foregroundStyle(active ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(
                                            active ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated,
                                            in: RoundedRectangle(cornerRadius: 13)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        VStack(spacing: 6) {
                            HStack {
                                Text("Taille du texte")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                Text("\(Int((fontScale * 100).rounded()))%")
                                    .font(.caption.monospacedDigit().weight(.bold))
                                    .foregroundStyle(AppTheme.accent)
                            }
                            Slider(value: $fontScale, in: 0.8...1.45)
                                .tint(AppTheme.accent)
                                .onChange(of: fontScale) { _, _ in saveState() }
                        }

                        Toggle("Centrer les paroles", isOn: $centered)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .tint(AppTheme.accent)
                            .onChange(of: centered) { _, _ in saveState() }
                    }
                    .pulseCard(elevated: true)

                    // Background picker (fond)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("FOND DES PAROLES")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(LyricsBackgroundStyle.allCases) { bg in
                                let active = selectedBG == bg
                                Button {
                                    selectedBG = bg
                                    saveState()
                                    HapticManager.selection()
                                } label: {
                                    HStack(spacing: 7) {
                                        Image(systemName: bg.icon)
                                            .font(.caption.weight(.bold))
                                        Text(bg.rawValue)
                                            .font(.caption.weight(.bold))
                                            .lineLimit(1)
                                    }
                                    .foregroundStyle(active ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(
                                        active ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated,
                                        in: RoundedRectangle(cornerRadius: 13)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .pulseCard(elevated: true)
                }
                .padding(16)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Style des paroles (Aa)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") {
                        saveState()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear {
                scope = track.hasCustomLyricsStyle ? 1 : 0
                loadState(forScope: scope)
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    private func loadState(forScope targetScope: Int) {
        if targetScope == 1 {
            let eff = EffectiveLyricsStyle.resolve(for: track)
            selectedFont = eff.font
            fontScale = eff.scale
            selectedBG = eff.background
            centered = eff.centered
        } else {
            selectedFont = settings.lyricsFontStyle
            fontScale = settings.lyricsFontScale
            selectedBG = settings.lyricsBackgroundStyle
            centered = settings.lyricsCentered
        }
    }

    private func saveState() {
        if scope == 1 {
            track.lyricsFontStyleRaw = selectedFont.rawValue
            track.lyricsFontScale = fontScale
            track.lyricsBackgroundRaw = selectedBG.rawValue
            track.lyricsCentered = centered
            try? context.save()
            PulseWaveBackupManager.scheduleAutoBackup(context: context)
        } else {
            settings.lyricsFontStyle = selectedFont
            settings.lyricsFontScale = fontScale
            settings.lyricsBackgroundStyle = selectedBG
            settings.lyricsCentered = centered
        }
    }
}

enum LyricsParser {
    static func parse(_ raw: String) -> [LyricLine] {
        let rawLines = raw.components(separatedBy: .newlines)
        var results: [LyricLine] = []
        var idCounter = 0

        for line in rawLines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            if trimmed.hasPrefix("["), let closeIdx = trimmed.firstIndex(of: "]") {
                let tag = String(trimmed[trimmed.index(after: trimmed.startIndex)..<closeIdx])
                if let sec = parseTimestamp(tag) {
                    let text = String(trimmed[trimmed.index(after: closeIdx)...]).trimmingCharacters(in: .whitespaces)
                    if !text.isEmpty {
                        results.append(LyricLine(id: idCounter, time: sec, text: text))
                        idCounter += 1
                    }
                    continue
                } else {
                    let lower = tag.lowercased()
                    if lower.hasPrefix("ar:") || lower.hasPrefix("ti:") || lower.hasPrefix("al:") || lower.hasPrefix("by:") {
                        continue
                    }
                }
            }

            results.append(LyricLine(id: idCounter, time: nil, text: trimmed))
            idCounter += 1
        }
        if results.contains(where: { $0.time != nil }) {
            return results.sorted { ($0.time ?? .infinity) < ($1.time ?? .infinity) }
        }
        return results
    }

    private static func parseTimestamp(_ tag: String) -> Double? {
        let parts = tag.split(separator: ":")
        guard parts.count == 2,
              let mins = Double(parts[0]),
              let secs = Double(parts[1].replacingOccurrences(of: ",", with: ".")) else {
            return nil
        }
        return mins * 60.0 + secs
    }
}
