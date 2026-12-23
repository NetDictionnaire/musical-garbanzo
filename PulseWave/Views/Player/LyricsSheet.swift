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

    private var parsedLines: [LyricLine] {
        LyricsParser.parse(track.lyricsText ?? "")
    }

    private var isSyncedLRC: Bool {
        parsedLines.contains { $0.time != nil }
    }

    private var activeLineID: Int? {
        guard isSyncedLRC else { return nil }
        let now = audio.currentTime + 0.15
        var latest: LyricLine?
        for line in parsedLines {
            if let t = line.time, t <= now {
                latest = line
            }
        }
        return latest?.id
    }

    private var karaokeActive: Bool {
        settings.karaokePulseEnabled && !isEditing
    }

    var body: some View {
        let baseInk: Color = karaokeActive ? .white : AppTheme.textPrimary
        let mutedInk: Color = karaokeActive ? Color.white.opacity(0.45) : AppTheme.textSecondary
        let bass = CGFloat(audio.isPlaying ? audio.bassLevel : 0)

        NavigationStack {
            ZStack {
                if karaokeActive {
                    karaokeBackground(bass: bass)
                } else {
                    AppTheme.background.ignoresSafeArea()
                }

                Group {
                    if isEditing {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Colle tes paroles ou du format .lrc ([00:12.50] Ma ligne)")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                                Spacer()
                                Button {
                                    showFileImporter = true
                                } label: {
                                    Label(".lrc/.txt", systemImage: "folder.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }

                            TextEditor(text: $draft)
                                .font(.body)
                                .foregroundStyle(AppTheme.textPrimary)
                                .scrollContentBackground(.hidden)
                                .padding(12)
                                .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 16))
                                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(AppTheme.border, lineWidth: 1))

                            Button {
                                let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                                track.lyricsText = trimmed.isEmpty ? nil : draft
                                try? context.save()
                                isEditing = false
                                HapticManager.success()
                            } label: {
                                Text("Enregistrer les paroles")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(AppTheme.buttonPrimaryFg)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 15))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(16)
                    } else if parsedLines.isEmpty {
                        VStack(spacing: 16) {
                            Image(systemName: "quote.bubble.fill")
                                .font(.system(size: 48))
                                .foregroundStyle(karaokeActive ? .white.opacity(0.8) : AppTheme.textSecondary)
                            Text("Aucune parole")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(baseInk)
                            Text("Ajoute des paroles en texte libre ou importe un fichier .lrc synchronisé.")
                                .font(.subheadline)
                                .foregroundStyle(mutedInk)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 28)
                            HStack(spacing: 12) {
                                Button("Écrire / Coller") {
                                    draft = ""
                                    isEditing = true
                                }
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(karaokeActive ? Color(hex: "#151822") : AppTheme.buttonPrimaryFg)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 11)
                                .background(karaokeActive ? Color.white : AppTheme.buttonPrimaryBg, in: Capsule())
                                .buttonStyle(.plain)

                                Button("Importer .lrc") {
                                    showFileImporter = true
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(baseInk)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 11)
                                .background(karaokeActive ? Color.white.opacity(0.18) : AppTheme.surfaceElevated, in: Capsule())
                                .buttonStyle(.plain)
                            }
                        }
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 18) {
                                    if isSyncedLRC {
                                        Text("Paroles synchronisées · Touche une ligne pour y aller")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(mutedInk)
                                            .padding(.bottom, 4)
                                    }

                                    ForEach(parsedLines) { line in
                                        let isActive = line.id == activeLineID
                                        Button {
                                            if let t = line.time {
                                                audio.seek(to: t)
                                                HapticManager.light()
                                            }
                                        } label: {
                                            HStack(alignment: .top, spacing: 10) {
                                                if let t = line.time {
                                                    Text(MediaStorageManager.formatTime(t))
                                                        .font(.caption2.monospacedDigit())
                                                        .foregroundStyle(isActive ? Color.white : mutedInk.opacity(0.65))
                                                        .padding(.top, 5)
                                                        .frame(width: 34, alignment: .leading)
                                                }

                                                Text(line.text)
                                                    .font(isActive ? .title2.weight(.heavy) : .title3.weight(isSyncedLRC ? .semibold : .medium))
                                                    .foregroundStyle(isActive ? .white : (isSyncedLRC ? mutedInk : baseInk))
                                                    .shadow(
                                                        color: karaokeActive && isActive
                                                            ? Color(hex: track.backgroundColorHex).opacity(0.55 + Double(bass) * 0.45)
                                                            : .clear,
                                                        radius: isActive ? 10 + bass * 10 : 0
                                                    )
                                                    .scaleEffect(isActive ? 1.02 + bass * 0.03 : 1.0, anchor: .leading)
                                                    .multilineTextAlignment(.leading)
                                                    .frame(maxWidth: .infinity, alignment: .leading)
                                                    .animation(.easeOut(duration: 0.2), value: isActive)
                                            }
                                            .padding(.vertical, 3)
                                            .id(line.id)
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(line.time == nil)
                                    }
                                }
                                .padding(.horizontal, 22)
                                .padding(.vertical, 28)
                            }
                            .onChange(of: activeLineID) { _, newID in
                                if let newID {
                                    withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                                        proxy.scrollTo(newID, anchor: .center)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(track.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(karaokeActive ? .dark : nil, for: .navigationBar)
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
                    .foregroundStyle(karaokeActive ? .white.opacity(0.85) : AppTheme.textSecondary)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        settings.karaokePulseEnabled.toggle()
                        HapticManager.selection()
                    } label: {
                        Image(systemName: settings.karaokePulseEnabled ? "sparkles" : "sparkles.slash")
                            .foregroundStyle(karaokeActive ? .white : AppTheme.textPrimary)
                    }
                    Button("OK") { dismiss() }
                        .fontWeight(.bold)
                        .foregroundStyle(karaokeActive ? .white : AppTheme.accent)
                }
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
                        isEditing = false
                        HapticManager.success()
                    }
                }
            }
        }
        .preferredColorScheme(karaokeActive ? .dark : theme.colorScheme)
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

                // Bass-pulsing Apple Music style glowing ambient orbs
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
