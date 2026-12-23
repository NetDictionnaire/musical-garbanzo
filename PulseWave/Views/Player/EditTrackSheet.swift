import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct EditTrackSheet: View {
    @Bindable var track: Track
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var theme = ThemeManager.shared

    @State private var title: String = ""
    @State private var artist: String = ""
    @State private var album: String = ""
    @State private var backgroundMode: BackgroundMode = .autoColor
    @State private var selectedColor: Color = AppTheme.accent
    @State private var selectedTitleColor: Color = AppTheme.textPrimary
    @State private var customTitleColorHex: String?
    @State private var coverPickerItem: PhotosPickerItem?
    @State private var bgMediaPickerItem: PhotosPickerItem?
    @State private var showFileBGImporter = false
    @State private var showFileCoverImporter = false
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
                            .frame(height: 175)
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
                                        .overlay(
                                            Circle().strokeBorder(AppTheme.border, lineWidth: 1)
                                        )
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
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .strokeBorder(AppTheme.border, lineWidth: 1)
                                    )
                            }
                        }
                    }
                    .pulseCard(elevated: true)

                    // Spotify-style dynamic background selector (Color, Image, GIF, Video Canvas)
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
                                        .overlay(
                                            Capsule().strokeBorder(active ? .clear : AppTheme.border, lineWidth: 1)
                                        )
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
                                            .overlay(
                                                Circle().strokeBorder(AppTheme.border, lineWidth: 1)
                                            )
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
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .strokeBorder(AppTheme.border, lineWidth: 1)
                                        )
                                }
                            }

                            Text(backgroundMode == .gif
                                 ? "Astuce : importe un vrai fichier .gif animé depuis Fichiers ou Photos pour un fond fluide."
                                 : (backgroundMode == .video
                                    ? "La vidéo tourne en boucle sans le son (style Spotify Canvas)."
                                    : "Si aucune image de fond n'est choisie, la pochette floutée est utilisée."))
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textSecondary)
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
                        try? context.save()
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
                if let hex = track.titleColorHex {
                    selectedTitleColor = Color(hex: hex)
                }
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
                .overlay(
                    RoundedRectangle(cornerRadius: 11)
                        .strokeBorder(AppTheme.border, lineWidth: 1)
                )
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
