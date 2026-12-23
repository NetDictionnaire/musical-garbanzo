import SwiftData
import SwiftUI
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

    var body: some View {
        NavigationStack {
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
                    ContentUnavailableView {
                        Label("Aucune parole", systemImage: "quote.bubble")
                    } description: {
                        Text("Ajoute des paroles en texte libre ou importe un fichier .lrc synchronisé.")
                    } actions: {
                        HStack(spacing: 12) {
                            Button("Écrire / Coller") {
                                draft = ""
                                isEditing = true
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppTheme.accent)

                            Button("Importer .lrc") {
                                showFileImporter = true
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 14) {
                                if isSyncedLRC {
                                    Text("Paroles synchronisées · Touche une ligne pour y aller")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(AppTheme.textSecondary)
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
                                                    .foregroundStyle(isActive ? AppTheme.accent : AppTheme.textSecondary.opacity(0.6))
                                                    .padding(.top, 4)
                                                    .frame(width: 34, alignment: .leading)
                                            }

                                            Text(line.text)
                                                .font(isActive ? .title3.weight(.bold) : .body.weight(isSyncedLRC ? .medium : .regular))
                                                .foregroundStyle(isActive ? AppTheme.textPrimary : (isSyncedLRC ? AppTheme.textSecondary : AppTheme.textPrimary))
                                                .multilineTextAlignment(.leading)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                        .padding(.vertical, 4)
                                        .id(line.id)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(line.time == nil)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 18)
                        }
                        .onChange(of: activeLineID) { _, newID in
                            if let newID {
                                withAnimation(.easeInOut(duration: 0.35)) {
                                    proxy.scrollTo(newID, anchor: .center)
                                }
                            }
                        }
                    }
                }
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Paroles")
            .navigationBarTitleDisplayMode(.inline)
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
                    .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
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
        .preferredColorScheme(theme.colorScheme)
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

            // Check for LRC timestamp `[mm:ss.xx]` or `[mm:ss]`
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
                    // Skip LRC metadata tags like [ar:...], [ti:...]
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
