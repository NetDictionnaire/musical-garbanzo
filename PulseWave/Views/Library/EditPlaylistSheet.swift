import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct EditPlaylistSheet: View {
    @Bindable var playlist: Playlist
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var theme = ThemeManager.shared

    @State private var name = ""
    @State private var notes = ""
    @State private var accentHex = "#1DB954"
    @State private var customAccent: Color = AppTheme.accent
    @State private var coverPickerItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var statusMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Live preview
                    VStack(spacing: 10) {
                        PlaylistCoverView(playlist: playlist, size: 132, cornerRadius: 26)
                            .shadow(color: Color(hex: accentHex).opacity(0.28), radius: 14, y: 8)

                        Text(name.isEmpty ? "Playlist" : name)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        if !notes.isEmpty {
                            Text(notes)
                                .font(.caption)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)

                    // Cover image actions
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("IMAGE DE LA PLAYLIST")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(AppTheme.textSecondary)
                            Spacer()
                            if playlist.coverFileName != nil {
                                Button("Retirer") {
                                    if let old = playlist.coverURL {
                                        try? FileManager.default.removeItem(at: old)
                                    }
                                    playlist.coverFileName = nil
                                    playlist.updatedAt = .now
                                    try? context.save()
                                    PulseWaveBackupManager.scheduleAutoBackup(context: context)
                                    statusMessage = "Image retirée."
                                    HapticManager.warning()
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.danger)
                            }
                        }

                        HStack(spacing: 10) {
                            PhotosPicker(selection: $coverPickerItem, matching: .images) {
                                Label("Galerie", systemImage: "photo.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.buttonPrimaryFg)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(AppTheme.buttonPrimaryBg, in: RoundedRectangle(cornerRadius: 13))
                            }

                            Button {
                                HapticManager.tap()
                                showFileImporter = true
                            } label: {
                                Label("Fichiers", systemImage: "folder.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 13))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13)
                                            .strokeBorder(AppTheme.border, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }

                        if let statusMessage {
                            Text(statusMessage)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                    .pulseCard(elevated: true)

                    // Name & notes
                    VStack(alignment: .leading, spacing: 12) {
                        Text("INFORMATIONS")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Nom")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                            TextField("Nom de la playlist", text: $name)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 11))
                                .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(AppTheme.border, lineWidth: 1))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Description (optionnel)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                            TextField("Ambiance, artiste, gym…", text: $notes)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(AppTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 11))
                                .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(AppTheme.border, lineWidth: 1))
                        }
                    }
                    .pulseCard(elevated: true)

                    // Accent color (used for gradient & shadow when no image is set)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("COULEUR DE LA PLAYLIST")
                            .font(.caption.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textSecondary)

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 10) {
                            ForEach(AppTheme.curatedBackgroundSwatches, id: \.self) { hex in
                                let selected = accentHex.uppercased() == hex.uppercased()
                                Button {
                                    accentHex = hex
                                    playlist.accentHex = hex
                                    customAccent = Color(hex: hex)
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

                        ColorPicker("Couleur libre", selection: $customAccent, supportsOpacity: false)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.textPrimary)
                            .onChange(of: customAccent) { _, newColor in
                                let hex = newColor.toHex
                                accentHex = hex
                                playlist.accentHex = hex
                            }
                    }
                    .pulseCard(elevated: true)
                }
                .padding(16)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Éditer la playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !cleanName.isEmpty { playlist.name = cleanName }
                        playlist.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
                        playlist.accentHex = accentHex
                        playlist.updatedAt = .now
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
                name = playlist.name
                notes = playlist.notes
                accentHex = playlist.accentHex
                customAccent = Color(hex: playlist.accentHex)
            }
            .onChange(of: coverPickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let saved = MediaStorageManager.saveCoverData(data) {
                        if let old = playlist.coverURL { try? FileManager.default.removeItem(at: old) }
                        playlist.coverFileName = saved.fileName
                        accentHex = saved.dominantHex
                        playlist.accentHex = saved.dominantHex
                        customAccent = Color(hex: saved.dominantHex)
                        playlist.updatedAt = .now
                        try? context.save()
                        PulseWaveBackupManager.scheduleAutoBackup(context: context)
                        statusMessage = "Image mise à jour !"
                        HapticManager.success()
                    }
                }
            }
            .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.image]) { result in
                if case .success(let url) = result {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url),
                       let saved = MediaStorageManager.saveCoverData(data) {
                        if let old = playlist.coverURL { try? FileManager.default.removeItem(at: old) }
                        playlist.coverFileName = saved.fileName
                        accentHex = saved.dominantHex
                        playlist.accentHex = saved.dominantHex
                        customAccent = Color(hex: saved.dominantHex)
                        playlist.updatedAt = .now
                        try? context.save()
                        PulseWaveBackupManager.scheduleAutoBackup(context: context)
                        statusMessage = "Image importée !"
                        HapticManager.success()
                    }
                }
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }
}
