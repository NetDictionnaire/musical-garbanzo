import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var settings = PlayerSettings.shared
    @State private var theme = ThemeManager.shared
    @State private var cobaltToken = ""
    @State private var showToken = false
    @State private var testStatus: (isError: Bool, text: String)?
    @State private var isTesting = false
    @State private var showThemePicker = false
    @State private var showVisualizerSheet = false
    @State private var showStatsSheet = false

    // Data Protection & Backup UI State
    @State private var exportDocument: PulseWaveBackupDocument?
    @State private var showBackupExporter = false
    @State private var showBackupImporter = false
    @State private var showExternalFolderPicker = false
    @State private var localBackups: [PulseWaveLocalBackupInfo] = []
    @State private var externalFolderName: String? = nil
    @State private var backupStatus: (isError: Bool, text: String)? = nil
    @State private var lastBackupDisplay: String = "En attente"
    @State private var isScanningOrphans = false

    private var appVersionLabel: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.3.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "8"
        return "PulseWave v\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Apparence & Couleurs") {
                    Button {
                        HapticManager.tap()
                        showThemePicker = true
                    } label: {
                        HStack {
                            Image(systemName: "paintpalette.fill")
                                .foregroundStyle(AppTheme.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Thème, mode & couleur de fond")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("\(theme.appearanceMode.rawValue) · Fond \(theme.backgroundHex)")
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            Circle()
                                .fill(theme.backgroundColor)
                                .frame(width: 24, height: 24)
                                .overlay(Circle().strokeBorder(AppTheme.border, lineWidth: 1))
                        }
                    }

                    Button {
                        HapticManager.tap()
                        showVisualizerSheet = true
                    } label: {
                        HStack {
                            Image(systemName: "sun.max.fill")
                                .foregroundStyle(AppTheme.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Cercle audio réactif")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("Style : \(settings.visualizerStyle.rawValue) · \(settings.visualizerPlacement.rawValue)")
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                }

                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("URL de ton serveur Cobalt v10")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                        TextField("https://cobalt.mon-serveur.com", text: $settings.cobaltBaseURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                    }

                    HStack {
                        if showToken {
                            TextField("Clé API / Bearer (optionnel)", text: $cobaltToken)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } else {
                            SecureField("Clé API / Bearer (optionnel)", text: $cobaltToken)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                        Button {
                            showToken.toggle()
                            HapticManager.light()
                        } label: {
                            Image(systemName: showToken ? "eye.slash" : "eye")
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        KeychainHelper.saveCobaltToken(cobaltToken)
                        Task { await testConnection() }
                    } label: {
                        HStack {
                            if isTesting { ProgressView() }
                            Text("Enregistrer & tester la connexion")
                                .fontWeight(.semibold)
                        }
                        .foregroundStyle(AppTheme.accent)
                    }
                    .disabled(isTesting || settings.cobaltBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if let status = testStatus {
                        Text(status.text)
                            .font(.caption)
                            .foregroundStyle(status.isError ? AppTheme.danger : AppTheme.accent)
                    }
                } header: {
                    Text("Import TikTok / Instagram / YouTube")
                } footer: {
                    Text("Le token est stocké localement dans le Keychain iOS. Les liens directs (.mp3, .m4a, .wav, .mp4), Fichiers et Photos fonctionnent sans aucun serveur.")
                }

                Section("Qualité d'import audio") {
                    Picker("Format", selection: $settings.importAudioFormatRaw) {
                        ForEach(AudioExportFormat.allCases) { f in
                            Text(f.label).tag(f.rawValue)
                        }
                    }

                    Picker("Bitrate", selection: $settings.importAudioBitrate) {
                        Text("320 kbps (HQ max)").tag("320")
                        Text("256 kbps (Très bon)").tag("256")
                        Text("128 kbps (Léger)").tag("128")
                    }
                }

                Section("Lecture") {
                    Toggle("Appliquer le profil audio par morceau", isOn: $settings.autoApplyTrackProfiles)
                        .tint(AppTheme.accent)

                    Toggle("Détecter les liens copiés à l'ouverture", isOn: $settings.clipboardDetectionEnabled)
                        .tint(AppTheme.accent)

                    Toggle("Mémoriser la vitesse par morceau", isOn: $settings.rememberTrackSpeed)
                        .tint(AppTheme.accent)

                    Toggle("Enchaînement auto (file d'attente)", isOn: $settings.autoCrossfadeEnabled)
                        .tint(AppTheme.accent)

                    if settings.autoCrossfadeEnabled {
                        Stepper("Durée crossfade : \(Int(settings.crossfadeDuration)) s", value: $settings.crossfadeDuration, in: 1...12)
                    }
                }

                Section("Statistiques") {
                    Button {
                        HapticManager.tap()
                        showStatsSheet = true
                    } label: {
                        HStack {
                            Image(systemName: "chart.bar.fill")
                                .foregroundStyle(AppTheme.accent)
                            Text("Statistiques d'écoute locales")
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }
                }

                Section {
                    HStack {
                        Image(systemName: "externaldrive.fill.badge.checkmark")
                            .foregroundStyle(AppTheme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Stockage isolé : PulseWaveData")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Dernière sauvegarde : \(lastBackupDisplay)")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        Spacer()
                        Text("Actif")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(AppTheme.accent)
                    }

                    Button {
                        HapticManager.tap()
                        showExternalFolderPicker = true
                    } label: {
                        HStack {
                            Image(systemName: externalFolderName != nil ? "icloud.fill" : "icloud.and.arrow.up")
                                .foregroundStyle(externalFolderName != nil ? AppTheme.accent : AppTheme.warning)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(externalFolderName != nil ? "Miroir externe : \(externalFolderName!)" : "Activer la sauvegarde auto iCloud Drive")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Text("Sauvegarde métadonnées, playlists, paroles, EQ et thème hors du sandbox")
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    }

                    if externalFolderName != nil {
                        Button(role: .destructive) {
                            PulseWaveBackupManager.clearExternalBackupFolder()
                            refreshBackupInfo()
                            backupStatus = (false, "Dossier externe retiré (les sauvegardes locales restent actives).")
                            HapticManager.light()
                        } label: {
                            Label("Retirer le dossier externe", systemImage: "folder.badge.minus")
                                .font(.caption.weight(.semibold))
                        }
                    }

                    Button {
                        HapticManager.tap()
                        if let data = PulseWaveBackupManager.exportBackupData(context: modelContext) {
                            exportDocument = PulseWaveBackupDocument(data: data)
                            showBackupExporter = true
                        } else {
                            backupStatus = (true, "Impossible de générer la sauvegarde JSON.")
                            HapticManager.error()
                        }
                    } label: {
                        Label("Exporter une sauvegarde (.json)", systemImage: "square.and.arrow.up")
                            .foregroundStyle(AppTheme.accent)
                            .fontWeight(.semibold)
                    }

                    Button {
                        HapticManager.tap()
                        showBackupImporter = true
                    } label: {
                        Label("Importer / Restaurer (.json)", systemImage: "square.and.arrow.down")
                            .foregroundStyle(AppTheme.textPrimary)
                    }

                    Button {
                        PulseWaveBackupManager.saveAutoBackup(context: modelContext, forceDailyCheck: true)
                        refreshBackupInfo()
                        backupStatus = (false, "Sauvegarde locale immédiate enregistrée.")
                        HapticManager.success()
                    } label: {
                        Label("Sauvegarder maintenant", systemImage: "arrow.triangle.2.circlepath")
                            .foregroundStyle(AppTheme.textPrimary)
                    }

                    Button {
                        Task { await runOrphanScan() }
                    } label: {
                        HStack {
                            if isScanningOrphans { ProgressView() }
                            Label("Récupérer les fichiers audio non indexés", systemImage: "waveform.badge.plus")
                                .foregroundStyle(AppTheme.textPrimary)
                        }
                    }
                    .disabled(isScanningOrphans)

                    if let latestDaily = localBackups.first(where: { $0.name.hasPrefix("backup-") }) {
                        Button {
                            do {
                                let summary = try PulseWaveBackupManager.restoreFromURL(latestDaily.url, context: modelContext)
                                refreshBackupInfo()
                                backupStatus = (false, summary.messageFR)
                                HapticManager.success()
                            } catch {
                                backupStatus = (true, "Échec restauration : \(error.localizedDescription)")
                                HapticManager.error()
                            }
                        } label: {
                            Label(
                                "Restaurer le snapshot du \(latestDaily.date.formatted(date: .abbreviated, time: .shortened))",
                                systemImage: "clock.arrow.circlepath"
                            )
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                        }
                    }

                    if let status = backupStatus {
                        Text(status.text)
                            .font(.caption)
                            .foregroundStyle(status.isError ? AppTheme.danger : AppTheme.accent)
                    } else if let recMsg = PulseWaveBackupManager.lastRecoveryMessage {
                        Text(recMsg)
                            .font(.caption)
                            .foregroundStyle(AppTheme.accent)
                    }
                } header: {
                    Text("Sauvegardes & Protection")
                } footer: {
                    Text("Tes fichiers audio restent accessibles dans Fichiers → PulseWave → Audio. La sauvegarde JSON protège tes playlists, paroles, EQ, réglages et thèmes (le token Cobalt reste dans le Keychain).")
                }
                .fileImporter(
                    isPresented: $showExternalFolderPicker,
                    allowedContentTypes: [.folder]
                ) { result in
                    handleExternalFolderSelection(result)
                }

                Section("À propos") {
                    HStack {
                        Text("Application")
                        Spacer()
                        Text(appVersionLabel)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    HStack {
                        Text("Audio Background & Lock Screen")
                        Spacer()
                        Text("Activé")
                            .foregroundStyle(AppTheme.accent)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") {
                        KeychainHelper.saveCobaltToken(cobaltToken)
                        dismiss()
                    }
                    .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear {
                cobaltToken = KeychainHelper.getCobaltToken() ?? ""
                refreshBackupInfo()
            }
            .fileExporter(
                isPresented: $showBackupExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: PulseWaveBackupManager.defaultExportFilename()
            ) { result in
                switch result {
                case .success:
                    backupStatus = (false, "Sauvegarde exportée avec succès !")
                    HapticManager.success()
                case .failure(let error):
                    backupStatus = (true, "Export annulé/échoué : \(error.localizedDescription)")
                    HapticManager.error()
                }
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json]
            ) { result in
                handleBackupImport(result)
            }
            .sheet(isPresented: $showThemePicker) {
                ThemePickerSheet()
            }
            .sheet(isPresented: $showVisualizerSheet) {
                VisualizerSettingsSheet(track: nil)
            }
            .sheet(isPresented: $showStatsSheet) {
                ListeningStatsSheet()
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    @MainActor
    private func testConnection() async {
        isTesting = true
        testStatus = nil
        defer { isTesting = false }
        do {
            let msg = try await LinkImportService.testCobaltInstance(baseURL: settings.cobaltBaseURL)
            testStatus = (false, msg)
            HapticManager.success()
        } catch {
            testStatus = (true, error.localizedDescription)
            HapticManager.error()
        }
    }

    private func refreshBackupInfo() {
        localBackups = PulseWaveBackupManager.listLocalBackups()
        externalFolderName = PulseWaveBackupManager.externalBackupFolderName
        if let date = PulseWaveBackupManager.lastBackupDate ?? localBackups.first?.date {
            lastBackupDisplay = date.formatted(date: .abbreviated, time: .shortened)
        } else {
            lastBackupDisplay = "Aucune encore"
        }
    }

    private func handleBackupImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            do {
                let summary = try PulseWaveBackupManager.restoreFromURL(url, context: modelContext)
                refreshBackupInfo()
                backupStatus = (false, summary.messageFR)
                HapticManager.success()
            } catch {
                backupStatus = (true, "Import impossible : \(error.localizedDescription)")
                HapticManager.error()
            }
        case .failure(let error):
            backupStatus = (true, "Import annulé/échoué : \(error.localizedDescription)")
            HapticManager.error()
        }
    }

    private func handleExternalFolderSelection(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            do {
                try PulseWaveBackupManager.saveExternalBackupFolder(url: url, context: modelContext)
                refreshBackupInfo()
                backupStatus = (false, "Dossier externe activé : \(url.lastPathComponent). Sauvegarde écrite.")
                HapticManager.success()
            } catch {
                backupStatus = (true, "Impossible d'utiliser ce dossier : \(error.localizedDescription)")
                HapticManager.error()
            }
        case .failure(let error):
            backupStatus = (true, "Sélection annulée : \(error.localizedDescription)")
            HapticManager.error()
        }
    }

    @MainActor
    private func runOrphanScan() async {
        isScanningOrphans = true
        defer { isScanningOrphans = false }
        let count = await PulseWaveBackupManager.recoverOrphanedAudioFiles(context: modelContext)
        refreshBackupInfo()
        if count > 0 {
            backupStatus = (false, "\(count) fichier\(count > 1 ? "s" : "") audio récupéré\(count > 1 ? "s" : "") !")
            HapticManager.success()
        } else {
            backupStatus = (false, "Aucun fichier audio orphelin trouvé dans Documents/Audio.")
            HapticManager.light()
        }
    }
}
