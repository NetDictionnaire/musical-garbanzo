import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct EditTrackSheet: View {
    @Bindable var track: Track
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AudioEngineManager.self) private var audio
    @State private var theme = ThemeManager.shared

    @State private var title: String = ""
    @State private var artist: String = ""
    @State private var album: String = ""
    @State private var backgroundMode: BackgroundMode = .autoColor
    @State private var selectedColor: Color = AppTheme.accent
    @State private var selectedTitleColor: Color = AppTheme.textPrimary
    @State private var customTitleColorHex: String?
    @State private var bgBlur: Double = 0
    @State private var bgDim: Double = 0.45
    @State private var selectedTags: [String] = []
    @State private var customTagDraft = ""

    @State private var coverPickerItem: PhotosPickerItem?
    @State private var bgMediaPickerItem: PhotosPickerItem?
    @State private var showFileBGImporter = false
    @State private var showFileCoverImporter = false
    @State private var showLyricsSheet = false
    @State private var showExportSheet = false
    @State private var showVisualizerSheet = false
    @State private var cropTarget: CropTarget?
    @State private var pendingTrimItem: PendingTrimItem?
    @State private var trimReplaceChoice: TrimImportConfig?
    @State private var showReplaceOrCopyDialog = false
    @State private var statusMessage: String?

    var body: some View {
        let previewOnDark = backgroundMode == .image || backgroundMode == .gif || backgroundMode == .video || (backgroundMode == .customColor && Color(hex: track.backgroundColorHex).luminance < 0.52) || (backgroundMode == .autoColor && theme.isDarkBackground)
        let previewTitleColor: Color = {
            if let hex = customTitleColorHex, hex.count >= 6 {
                return Color(hex: hex)
            }
            return theme.globalTitleColor ?? (previewOnDark ? .white : AppTheme.textPrimary)
        }()

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Live preview card
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(AppTheme.surface)
                            .overlay {
                                previewBackground
                                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            }
                            .frame(height: 170)
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(AppTheme.border, lineWidth: 1)
                            )

                        HStack(spacing: 14) {
                            ArtworkView(track: track, size: 84, cornerRadius: 18)
                                .shadow(color: .black.opacity(0.28), radius: 12)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(title.isEmpty ? "Sans titre" : title)
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(previewTitleColor)
                                    .lineLimit(2)
                                Text(artist.isEmpty ? "Artiste inconnu" : artist)
                                    .font(.subheadline)
                                    .foregroundStyle(previewOnDark ? .white.opacity(0.76) : AppTheme.textSecondary)
                                    .lineLimit(1)
                                Text("Fond : \(backgroundMode.rawValue)")
                                    .pulsePill(
                                        background: previewOnDark ? .black.opacity(0.42) : AppTheme.surfaceElevated,
                                        foreground: previewOnDark ? .white : AppTheme.textPrimary
                                    )
                            }
                            Spacer()
                        }
                        .padding(16)
                    }

                    // Quick Pro Actions: Re-trim, Export with FX, Lyrics, Visualizer
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        actionTile("Recouper (trame)", icon: "scissors", tint: AppTheme.accent) {
                            openReTrim()
                        }
                        actionTile("Exporter FX (.m4a)", icon: "square.and.arrow.up", tint: Color(hex: "#3B82F6")) {
                            showExportSheet = true
                        }
                        actionTile("Paroles / .lrc", icon: "quote.bubble", tint: Color(hex: "#8B5CF6")) {
                            showLyricsSheet = true
                        }
                        actionTile("Cercle réactif", icon: "sun.max", tint: Color(hex: "#F59E0B")) {
                            showVisualizerSheet = true
                        }
                    }

                    // Per-track audio profile card
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("PROFIL AUDIO DU SON")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(AppTheme.textSecondary)
                            Spacer()
                            if track.hasCustomAudioProfile {
                                Text("Actif")
                                    .pulsePill(background: AppTheme.accent.opacity(0.18), foreground: AppTheme.accent)
                            }
                        }

                        if track.hasCustomAudioProfile {
                            Text("Mémorisé : \(String(format: "%.2gx", track.preferredSpeed)) · EQ \(track.preferredEQPresetRaw ?? "Custom") · Reverb \(Int(track.preferredReverbMix ?? 0))%\(track.preferred8DEnabled == true ? " · 8D" : "")")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textPrimary)
                        } else {
                            Text("Suit les réglages globaux. Sauvegarde vitesse, pitch, EQ et reverb propres à ce titre.")
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        HStack(spacing: 10) {
                            Button {
                                audio.saveCurrentAudioProfile(to: track)
                                statusMessage = "Profil audio sauvegardé sur ce son !"
                            } label: {
                                Label("Sauver réglage actuel", systemImage: "bookmark.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(AppTheme.buttonPrimaryFg)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)

                            if track.hasCustomAudioProfile {
                                Button {
                                    audio.clearAudioProfile(for: track)
                                    statusMessage = "Profil réinitialisé (global)."
                                } label: {
                                    Text("Effacer")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(AppTheme.danger)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .pulseCard(elevated: true)

                    // Metadata editor
                    VStack(alignment: .leading, spacing: 12) {
                        Text("INFORMATIONS DU SON")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        fieldRow("Titre", text: $title)
                        fieldRow("Artiste", text: $artist)
                        fieldRow("Album", text: $album)
                    }
                    .pulseCard(elevated: true)

                    // Moods & Custom Tags
                    VStack(alignment: .leading, spacing: 12) {
                        Text("TAGS & AMBIANCES (MOODS)")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 82), spacing: 8)], spacing: 8) {
                            ForEach(PresetMoodTag.allCases) { mood in
                                let active = selectedTags.contains { $0.lowercased() == mood.rawValue.lowercased() }
                                Button {
                                    toggleTag(mood.rawValue)
                                    HapticManager.selection()
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: mood.icon)
                                            .font(.system(size: 10))
                                        Text(mood.rawValue)
                                            .font(.caption.weight(.bold))
                                    }
                                    .foregroundStyle(active ? .white : AppTheme.textPrimary)
                                    .padding(.vertical, 7)
                                    .frame(maxWidth: .infinity)
                                    .background(active ? Color(hex: mood.hex) : AppTheme.surfaceElevated, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        HStack(spacing: 8) {
                            TextField("Ajouter un tag perso…", text: $customTagDraft)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 11))
                            Button("Ajouter") {
                                let clean = customTagDraft.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "")
                                guard !clean.isEmpty else { return }
                                if !selectedTags.contains(where: { $0.lowercased() == clean.lowercased() }) {
                                    selectedTags.append(clean)
                                }
                                customTagDraft = ""
                                HapticManager.selection()
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.buttonPrimaryFg)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 11))
                            .buttonStyle(.plain)
                        }

                        let customOnly = selectedTags.filter { t in
                            !PresetMoodTag.allCases.contains { $0.rawValue.lowercased() == t.lowercased() }
                        }
                        if !customOnly.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(customOnly, id: \.self) { tag in
                                        HStack(spacing: 4) {
                                            Text("#\(tag)")
                                                .font(.caption.weight(.semibold))
                                            Button {
                                                selectedTags.removeAll { $0 == tag }
                                            } label: {
                                                Image(systemName: "xmark")
                                                    .font(.system(size: 9, weight: .bold))
                                            }
                                        }
                                        .foregroundStyle(AppTheme.accent)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(AppTheme.accent.opacity(0.14), in: Capsule())
                                    }
                                }
                            }
                        }
                    }
                    .pulseCard(elevated: true)

                    // Per-track Title Color picker
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("COULEUR DU TITRE")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(AppTheme.textSecondary)
                            Spacer()
                            if customTitleColorHex != nil {
                                Button("Auto") {
                                    customTitleColorHex = nil
                                    track.titleColorHex = nil
                                    HapticManager.selection()
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.accent)
                            }
                        }

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                            ForEach(ThemeManager.titleColorSwatches, id: \.self) { hex in
                                let selected = customTitleColorHex?.uppercased() == hex.uppercased()
                                Button {
                                    customTitleColorHex = hex
                                    track.titleColorHex = hex
                                    selectedTitleColor = Color(hex: hex)
                                    HapticManager.selection()
                                } label: {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 34, height: 34)
                                        .overlay(Circle().strokeBorder(AppTheme.border, lineWidth: 1))
                                        .overlay(
                                            Circle().strokeBorder(AppTheme.accent, lineWidth: selected ? 2.5 : 0)
                                                .padding(-3)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        ColorPicker("Couleur personnalisée du titre", selection: $selectedTitleColor, supportsOpacity: false)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.textPrimary)
                            .onChange(of: selectedTitleColor) { _, newColor in
                                let hex = newColor.toHex
                                customTitleColorHex = hex
                                track.titleColorHex = hex
                            }
                    }
                    .pulseCard(elevated: true)

                    // Cover Artwork picker
                    VStack(alignment: .leading, spacing: 12) {
                        Text("IMAGE DE COUVERTURE")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        HStack(spacing: 10) {
                            PhotosPicker(selection: $coverPickerItem, matching: .images) {
                                Label("Galerie", systemImage: "photo.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.buttonPrimaryFg)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 12))
                            }

                            Button {
                                HapticManager.tap()
                                showFileCoverImporter = true
                            } label: {
                                Label("Fichiers", systemImage: "folder.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(AppTheme.border, lineWidth: 1))
                            }
                        }

                        if track.artworkURL != nil {
                            Button {
                                HapticManager.tap()
                                cropTarget = .artwork
                            } label: {
                                Label(
                                    track.hasCustomArtworkCrop ? "Recadrer la pochette (modifié)" : "Recadrer la pochette (zoom / déplacer)",
                                    systemImage: "crop"
                                )
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.accent)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(AppTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .pulseCard(elevated: true)

                    // Dynamic background selector + Opacity/Dim & Blur controls
                    VStack(alignment: .leading, spacing: 12) {
                        Text("ARRIÈRE-PLAN DU LECTEUR")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(BackgroundMode.allCases) { mode in
                                    let active = backgroundMode == mode
                                    Button {
                                        backgroundMode = mode
                                        track.backgroundMode = mode
                                        HapticManager.selection()
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: mode.icon)
                                                .font(.caption)
                                            Text(mode.rawValue)
                                                .font(.caption.weight(.bold))
                                        }
                                        .foregroundStyle(active ? AppTheme.buttonPrimaryFg : AppTheme.textPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(active ? AppTheme.buttonPrimaryBg : AppTheme.surfaceElevated, in: Capsule())
                                        .overlay(Capsule().strokeBorder(active ? .clear : AppTheme.border, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        if backgroundMode == .customColor || backgroundMode == .autoColor {
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 10) {
                                ForEach(AppTheme.curatedBackgroundSwatches, id: \.self) { hex in
                                    let selected = track.backgroundColorHex.uppercased() == hex.uppercased()
                                    Button {
                                        backgroundMode = .customColor
                                        track.backgroundMode = .customColor
                                        track.backgroundColorHex = hex
                                        selectedColor = Color(hex: hex)
                                        HapticManager.selection()
                                    } label: {
                                        Circle()
                                            .fill(Color(hex: hex))
                                            .frame(width: 36, height: 36)
                                            .overlay(Circle().strokeBorder(AppTheme.border, lineWidth: 1))
                                            .overlay(
                                                Circle().strokeBorder(AppTheme.accent, lineWidth: selected ? 2.5 : 0)
                                                    .padding(-3)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            ColorPicker("Couleur de fond personnalisée", selection: $selectedColor, supportsOpacity: false)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AppTheme.textPrimary)
                                .onChange(of: selectedColor) { _, newColor in
                                    backgroundMode = .customColor
                                    track.backgroundMode = .customColor
                                    track.backgroundColorHex = newColor.toHex
                                }
                        }

                        if backgroundMode == .image || backgroundMode == .gif || backgroundMode == .video {
                            HStack(spacing: 10) {
                                PhotosPicker(
                                    selection: $bgMediaPickerItem,
                                    matching: backgroundMode == .video ? .videos : .images
                                ) {
                                    Label(
                                        backgroundMode == .video ? "Choisir vidéo" : (backgroundMode == .gif ? "Choisir GIF" : "Choisir image"),
                                        systemImage: backgroundMode.icon
                                    )
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.buttonPrimaryFg)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 12))
                                }

                                Button {
                                    HapticManager.tap()
                                    showFileBGImporter = true
                                } label: {
                                    Label("Fichiers", systemImage: "folder.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 11)
                                        .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12))
                                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(AppTheme.border, lineWidth: 1))
                                }
                            }

                            if track.backgroundMediaURL != nil || track.artworkURL != nil {
                                Button {
                                    HapticManager.tap()
                                    cropTarget = .background
                                } label: {
                                    Label(
                                        track.hasCustomBackgroundCrop ? "Recadrer le fond (modifié)" : "Recadrer le fond (zoom / déplacer)",
                                        systemImage: "crop"
                                    )
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(AppTheme.accent)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(AppTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if backgroundMode != .autoColor {
                            Divider().overlay(AppTheme.border)
                            VStack(spacing: 8) {
                                HStack {
                                    Text("Opacité / Assombrissement")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Spacer()
                                    Text("\(Int((bgDim * 100).rounded()))%")
                                        .font(.caption.monospacedDigit().weight(.bold))
                                        .foregroundStyle(AppTheme.accent)
                                }
                                Slider(value: $bgDim, in: 0...0.85)
                                    .tint(AppTheme.accent)
                                    .onChange(of: bgDim) { _, newVal in
                                        track.backgroundDim = newVal
                                    }

                                if backgroundMode == .image || backgroundMode == .gif || backgroundMode == .video {
                                    HStack {
                                        Text("Flou du fond")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(AppTheme.textPrimary)
                                        Spacer()
                                        Text("\(Int(bgBlur.rounded())) px")
                                            .font(.caption.monospacedDigit().weight(.bold))
                                            .foregroundStyle(AppTheme.accent)
                                    }
                                    Slider(value: $bgBlur, in: 0...30)
                                        .tint(AppTheme.accent)
                                        .onChange(of: bgBlur) { _, newVal in
                                            track.backgroundBlur = newVal
                                        }
                                }
                            }
                        }

                        if let statusMessage {
                            Text(statusMessage)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                    .pulseCard(elevated: true)
                }
                .padding(16)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Éditer le son")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        track.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? track.title : title.trimmingCharacters(in: .whitespacesAndNewlines)
                        track.artist = artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Artiste inconnu" : artist.trimmingCharacters(in: .whitespacesAndNewlines)
                        track.album = album.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Importé" : album.trimmingCharacters(in: .whitespacesAndNewlines)
                        track.backgroundMode = backgroundMode
                        track.titleColorHex = customTitleColorHex
                        track.tags = selectedTags
                        try? context.save()
                        PulseWaveBackupManager.scheduleAutoBackup(context: context)
                        HapticManager.success()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear {
                title = track.title
                artist = track.artist
                album = track.album
                backgroundMode = track.backgroundMode
                selectedColor = Color(hex: track.backgroundColorHex)
                customTitleColorHex = track.titleColorHex
                if let hex = track.titleColorHex { selectedTitleColor = Color(hex: hex) }
                bgBlur = track.backgroundBlur ?? (track.backgroundMode == .image && track.backgroundMediaURL == nil ? 28 : 0)
                bgDim = track.backgroundDim ?? 0.45
                selectedTags = track.tags
            }
            .sheet(isPresented: $showLyricsSheet) {
                LyricsSheet(track: track)
            }
            .sheet(isPresented: $showExportSheet) {
                ExportAudioSheet(track: track)
            }
            .sheet(isPresented: $showVisualizerSheet) {
                VisualizerSettingsSheet(track: track)
            }
            .sheet(isPresented: Binding(
                get: { cropTarget != nil },
                set: { if !$0 { cropTarget = nil } }
            )) {
                if let target = cropTarget {
                    MediaCropSheet(track: track, target: target)
                }
            }
            .sheet(item: $pendingTrimItem) { item in
                MediaTrimmerSheet(
                    item: item,
                    keepCanvasDefault: item.isVideo,
                    onConfirm: { config in
                        trimReplaceChoice = config
                        showReplaceOrCopyDialog = true
                    },
                    onCancel: {
                        pendingTrimItem = nil
                    }
                )
            }
            .confirmationDialog(
                "Appliquer cette découpe",
                isPresented: $showReplaceOrCopyDialog,
                titleVisibility: .visible
            ) {
                Button("Remplacer ce son") {
                    if let config = trimReplaceChoice {
                        Task { await applyReTrim(config: config, replaceOriginal: true) }
                    }
                }
                Button("Créer une copie coupée") {
                    if let config = trimReplaceChoice {
                        Task { await applyReTrim(config: config, replaceOriginal: false) }
                    }
                }
                Button("Annuler", role: .cancel) {}
            }
            .onChange(of: coverPickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let saved = MediaStorageManager.saveCoverData(data) {
                        track.artworkFileName = saved.fileName
                        if backgroundMode == .autoColor {
                            track.backgroundColorHex = saved.dominantHex
                            selectedColor = Color(hex: saved.dominantHex)
                        }
                        statusMessage = "Pochette mise à jour !"
                        HapticManager.success()
                    }
                }
            }
            .onChange(of: bgMediaPickerItem) { _, item in
                guard let item else { return }
                Task {
                    if backgroundMode == .video {
                        if let movie = try? await item.loadTransferable(type: VideoTransferFile.self),
                           let saved = try? MediaStorageManager.saveBackgroundFile(from: movie.url, fileExtension: movie.url.pathExtension) {
                            track.backgroundMediaFileName = saved
                            statusMessage = "Vidéo de fond ajoutée !"
                            HapticManager.success()
                        }
                    } else if let data = try? await item.loadTransferable(type: Data.self) {
                        let isGIF = MediaStorageManager.isGIFData(data)
                        let ext = isGIF ? "gif" : "jpg"
                        if let saved = try? MediaStorageManager.saveBackgroundData(data, fileExtension: ext) {
                            track.backgroundMediaFileName = saved
                            if isGIF {
                                backgroundMode = .gif
                                track.backgroundMode = .gif
                            }
                            statusMessage = isGIF ? "GIF animé ajouté !" : "Image de fond ajoutée !"
                            HapticManager.success()
                        }
                    }
                }
            }
            .fileImporter(isPresented: $showFileCoverImporter, allowedContentTypes: [.image]) { result in
                if case .success(let url) = result {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url),
                       let saved = MediaStorageManager.saveCoverData(data) {
                        track.artworkFileName = saved.fileName
                        if backgroundMode == .autoColor {
                            track.backgroundColorHex = saved.dominantHex
                            selectedColor = Color(hex: saved.dominantHex)
                        }
                        statusMessage = "Pochette importée !"
                        HapticManager.success()
                    }
                }
            }
            .fileImporter(isPresented: $showFileBGImporter, allowedContentTypes: [.image, .gif, .movie, .mpeg4Movie]) { result in
                if case .success(let url) = result {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    let ext = url.pathExtension.lowercased()
                    if let saved = try? MediaStorageManager.saveBackgroundFile(from: url, fileExtension: ext) {
                        track.backgroundMediaFileName = saved
                        if MediaStorageManager.isVideoExtension(ext) {
                            backgroundMode = .video
                            track.backgroundMode = .video
                        } else if ext == "gif" {
                            backgroundMode = .gif
                            track.backgroundMode = .gif
                        } else {
                            backgroundMode = .image
                            track.backgroundMode = .image
                        }
                        statusMessage = "Arrière-plan \(backgroundMode.rawValue) importé !"
                        HapticManager.success()
                    }
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    private func openReTrim() {
        HapticManager.tap()
        pendingTrimItem = PendingTrimItem(
            url: track.audioURL,
            isVideo: false,
            source: track.source,
            defaultTitle: track.title,
            defaultArtist: track.artist,
            defaultAlbum: track.album,
            isTemporaryCopy: false,
            securityScopedURL: nil
        )
    }

    @MainActor
    private func applyReTrim(config: TrimImportConfig, replaceOriginal: Bool) async {
        do {
            let saved = try await MediaStorageManager.extractAudioAsM4A(
                from: track.audioURL,
                startTime: config.startTime,
                endTime: config.endTime
            )
            if replaceOriginal {
                try? FileManager.default.removeItem(at: track.audioURL)
                track.audioFileName = saved.fileName
                track.durationSeconds = saved.duration
                track.title = config.title
                track.artist = config.artist
                track.abLoopStart = nil
                track.abLoopEnd = nil
                try? context.save()
                PulseWaveBackupManager.scheduleAutoBackup(context: context)
                audio.reloadIfCurrent(track)
                statusMessage = "Son recoupé (\(track.formattedDuration)) !"
            } else {
                var artCopy: String?
                if let artURL = track.artworkURL, let img = UIImage(contentsOfFile: artURL.path) {
                    artCopy = MediaStorageManager.saveCoverImage(img)?.fileName
                }
                let copyTrack = Track(
                    title: config.title + " (Cut)",
                    artist: config.artist,
                    album: track.album,
                    audioFileName: saved.fileName,
                    durationSeconds: saved.duration,
                    artworkFileName: artCopy,
                    backgroundMode: track.backgroundMode == .video ? .autoColor : track.backgroundMode,
                    backgroundColorHex: track.backgroundColorHex,
                    titleColorHex: track.titleColorHex,
                    source: track.source
                )
                copyTrack.tags = selectedTags
                context.insert(copyTrack)
                try? context.save()
                PulseWaveBackupManager.scheduleAutoBackup(context: context)
                statusMessage = "Copie coupée ajoutée (\(copyTrack.formattedDuration)) !"
            }
            HapticManager.success()
        } catch {
            statusMessage = "Erreur découpe : \(error.localizedDescription)"
            HapticManager.error()
        }
        trimReplaceChoice = nil
    }

    private func toggleTag(_ tag: String) {
        if let idx = selectedTags.firstIndex(where: { $0.lowercased() == tag.lowercased() }) {
            selectedTags.remove(at: idx)
        } else {
            selectedTags.append(tag)
        }
    }

    private func actionTile(_ label: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(AppTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var previewBackground: some View {
        switch backgroundMode {
        case .autoColor:
            ZStack {
                theme.backgroundColor
                RadialGradient(
                    colors: [Color(hex: track.backgroundColorHex).opacity(theme.isDarkBackground ? 0.3 : 0.14), .clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 220
                )
            }
        case .customColor:
            LinearGradient(
                colors: [Color(hex: track.backgroundColorHex).opacity(0.85), Color(hex: track.backgroundColorHex).opacity(0.45)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .overlay(Color.black.opacity(bgDim))
        case .image, .gif, .video:
            TrackBackgroundView(track: track, dimmed: true)
        }
    }

    private func fieldRow(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            TextField(label, text: text)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(AppTheme.border, lineWidth: 1))
        }
    }
}

struct VideoTransferFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { file in
            SentTransferredFile(file.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mp4" : received.file.pathExtension
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).\(ext)")
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: received.file, to: dest)
            return VideoTransferFile(url: dest)
        }
    }
}
