import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = PlayerSettings.shared
    @State private var cobaltToken = ""
    @State private var showToken = false
    @State private var testStatus: (isError: Bool, text: String)?
    @State private var isTesting = false

    var body: some View {
        NavigationStack {
            Form {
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
                    Toggle("Mémoriser la vitesse par morceau", isOn: $settings.rememberTrackSpeed)
                        .tint(AppTheme.accent)

                    Toggle("Enchaînement auto (file d'attente)", isOn: $settings.autoCrossfadeEnabled)
                        .tint(AppTheme.accent)

                    if settings.autoCrossfadeEnabled {
                        Stepper("Durée crossfade : \(Int(settings.crossfadeDuration)) s", value: $settings.crossfadeDuration, in: 1...12)
                    }
                }

                Section("À propos") {
                    HStack {
                        Text("Application")
                        Spacer()
                        Text("PulseWave v1.0.0")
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
            .background(AppTheme.background)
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
            }
        }
        .preferredColorScheme(.dark)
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
}
