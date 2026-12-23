import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct EditTrackSheet: View {
    @Bindable var track: Track
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var title: String = ""
    @State private var artist: String = ""
    @State private var album: String = ""
    @State private var backgroundMode: BackgroundMode = .autoColor
    @State private var selectedColor: Color = AppTheme.accent
    @State private var coverPickerItem: PhotosPickerItem?
    @State private var bgMediaPickerItem: PhotosPickerItem?
    @State private var showFileBGImporter = false
    @State private var showFileCoverImporter = false
    @State private var statusMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Live preview card
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(AppTheme.surface)
                            .overlay {
                                previewBackground
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }
                            .frame(height: 180)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(AppTheme.border, lineWidth: 1)
                            )

                        HStack(spacing: 14) {
                            ArtworkView(track: track, size: 84, cornerRadius: 14)
                                .shadow(color: .black.opacity(0.45), radius: 12)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(title.isEmpty ? "Sans titre" : title)
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(2)
                                Text(artist.isEmpty ? "Artiste inconnu" : artist)
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.75))
                                    .lineLimit(1)
                                Text("Fond : \(backgroundMode.rawValue)")
                                    .pulsePill(background: .black.opacity(0.45), foreground: .white)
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
                    .pulseCard()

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
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 12))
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
                    .pulseCard()

                    // Spotify-style dynamic background selector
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
                                        .foregroundStyle(active ? .black : AppTheme.textPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(active ? AppTheme.accent : AppTheme.surfaceElevated, in: Capsule())
                                        .overlay(
                                            Capsule().strokeBorder(active ? AppTheme.accent : AppTheme.border, lineWidth: 1)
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
                                            .frame(width: 38, height: 38)
                                            .overlay(
                                                Circle().strokeBorder(.white, lineWidth: selected ? 2.5 : 0)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            ColorPicker("Couleur personnalisée", selection: $selectedColor, supportsOpacity: false)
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
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 12))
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
                    .pulseCard()
                }
                .padding(16)
            }
            .background(AppTheme.background)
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
        .preferredColorScheme(.dark)
    }

    private var previewBackground: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: track.backgroundColorHex).opacity(0.8), Color.black.opacity(0.75)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if backgroundMode == .image || backgroundMode == .gif || backgroundMode == .video {
                TrackBackgroundView(track: track, dimmed: true)
            }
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
                .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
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
