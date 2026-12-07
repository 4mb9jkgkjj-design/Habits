//  SettingsScreen.swift — réglages, sauvegarde et mentions légales
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI
import UniformTypeIdentifiers

struct SettingsScreen: View {
    @EnvironmentObject private var store: AppStore
    @AppStorage(SettingsKey.appearance) private var appearance = 0
    @AppStorage(SettingsKey.weekStart) private var weekStart = 1
    @AppStorage(SettingsKey.dayCutoff) private var dayCutoff = 0
    @AppStorage(SettingsKey.showArchived) private var showArchived = false

    @State private var exporting = false
    @State private var importing = false
    @State private var backup: BackupFile?
    @State private var message: String?
    @State private var confirmErase = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Apparence") {
                    Picker("Thème", selection: $appearance) {
                        Text("Système").tag(0)
                        Text("Clair").tag(1)
                        Text("Sombre").tag(2)
                    }
                    .pickerStyle(.segmented)
                    Toggle("Afficher les habitudes archivées", isOn: $showArchived)
                }

                Section {
                    Picker("Début de semaine", selection: $weekStart) {
                        Text("Lundi").tag(1)
                        Text("Dimanche").tag(7)
                    }
                    Stepper("Nouvelle journée à \(dayCutoff) h", value: $dayCutoff, in: 0...6)
                } header: {
                    Text("Journée")
                } footer: {
                    Text("Si tu te couches tard, la journée peut ne commencer qu'à 1 h, 2 h… jusqu'à 6 h du matin.")
                }
                .onChange(of: weekStart) { _, _ in store.refreshExternal() }
                .onChange(of: dayCutoff) { _, _ in store.refreshExternal() }

                Section("Notifications") {
                    Button("Autoriser les rappels") {
                        Task {
                            let granted = await NotificationService.requestPermission()
                            message = granted ? "Rappels activés." : "Autorisation refusée : active-la dans Réglages iOS."
                            store.refreshExternal()
                        }
                    }
                }

                Section {
                    Button("Exporter mes données (JSON)") {
                        do {
                            backup = BackupFile(data: try store.exportData())
                            exporting = true
                        } catch {
                            message = "Export impossible : \(error.localizedDescription)"
                        }
                    }
                    Button("Importer une sauvegarde") { importing = true }
                    Button("Tout effacer", role: .destructive) { confirmErase = true }
                } header: {
                    Text("Données")
                } footer: {
                    Text("Tout reste sur ton iPhone : pas de compte, pas de pub, pas de pistage.")
                }

                Section("À propos") {
                    NavigationLink("À propos et licence") { AboutScreen() }
                }
            }
            .navigationTitle("Réglages")
            .fileExporter(isPresented: $exporting, document: backup, contentType: .json,
                          defaultFilename: "streak-\(DayMath.key(Date()))") { result in
                if case .failure(let error) = result { message = error.localizedDescription }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    try store.importData(Data(contentsOf: url))
                    message = "Sauvegarde importée."
                } catch {
                    message = "Import impossible : \(error.localizedDescription)"
                }
            }
            .confirmationDialog("Effacer toutes les habitudes, tâches et sessions ?", isPresented: $confirmErase,
                                titleVisibility: .visible) {
                Button("Tout effacer", role: .destructive) { store.eraseAll() }
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }
}

struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// Écran "À propos" : affiche la mention d'attribution exigée par ADDITIONAL_TERMS.md (art. 2).
struct AboutScreen: View {
    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(Brand.primary.gradient)
                    Text("Streak pour iOS").font(.title2.bold())
                    Text("Version \(version)").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical)
            }

            Section("Mentions légales") {
                Text("Based on Streak by InlitX")
                    .font(.headline)
                Text("Basé sur Streak par InlitX. Portage natif SwiftUI de l'application Flutter d'origine.")
                Text("Copyright (C) 2026 InlitX")
                Text("""
                Ce programme est un logiciel libre : vous pouvez le redistribuer et/ou le modifier \
                selon les termes de la GNU General Public License version 3 (GPL-3.0-only), \
                complétée par les conditions additionnelles de ADDITIONAL_TERMS.md. \
                Il est distribué SANS AUCUNE GARANTIE. Voir la licence pour plus de détails.
                """)
                .font(.footnote)
                .foregroundStyle(.secondary)
            }

            Section("Liens") {
                Link("Projet d'origine (InlitX/streak)", destination: URL(string: "https://github.com/InlitX/streak")!)
                Link("Texte de la licence GPLv3", destination: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!)
            }
        }
        .navigationTitle("À propos")
    }
}
