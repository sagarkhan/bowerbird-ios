#if os(macOS)
import AppKit
import SwiftData
import SwiftUI

/// Bowerbird ▸ Settings… (⌘,): General, Privacy and Storage.
struct MacSettingsView: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralPane() }
            Tab("Privacy", systemImage: "hand.raised") { PrivacyPane() }
            Tab("Storage", systemImage: "internaldrive") { StoragePane() }
        }
        .frame(width: 540)
        .scrollDisabled(true)
    }
}

private struct GeneralPane: View {
    @Environment(AppSettings.self) private var settings
    @AppStorage("showQuickSaveInMenuBar") private var showInMenuBar = true
    @State private var autoFile = AppConfig.autoFileCollections

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                LabeledContent("Dock icon") {
                    DockIconPicker()
                }
                Picker("Appearance", selection: $settings.appearance) {
                    ForEach(Appearance.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            } footer: {
                Text("The Dock shows your icon while Bowerbird is open. Finder keeps the default icon.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Quick save shortcut") {
                    Text("⌥⌘V")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Option Command V")
                }
                Toggle("Show Quick save in the menu bar", isOn: $showInMenuBar)
            }
            Section("Saving") {
                Toggle(isOn: $autoFile) {
                    Text("Sort new saves into collections")
                    Text("On-device AI suggests one; you can change it")
                }
                .onChange(of: autoFile) { _, on in AppConfig.autoFileCollections = on }
                Toggle(isOn: $settings.autoArchiveExpired) {
                    Text("Archive expired documents")
                    Text("Kept and searchable, out of the way")
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Teal, Satin and Olive for the Dock.
private struct DockIconPicker: View {
    @State private var current = AppIconManager.current

    var body: some View {
        HStack(spacing: 12) {
            ForEach(AppIconChoice.allCases) { choice in
                Button {
                    current = choice
                    Task { try? await AppIconManager.set(choice) }
                } label: {
                    VStack(spacing: 4) {
                        Image(choice.previewImage)
                            .resizable()
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .padding(3)
                            .overlay {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(current == choice ? Palette.tint : .clear, lineWidth: 2)
                            }
                        Text(choice.label)
                            .font(.caption)
                            .foregroundStyle(current == choice ? Palette.text : Palette.secondary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(choice.label) icon")
                .accessibilityAddTraits(current == choice ? .isSelected : [])
            }
        }
    }
}

private struct PrivacyPane: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Toggle(isOn: $settings.lockEnabled) {
                    Text("Lock with \(AppLock.biometryName)")
                    Text("Ask every time the app opens")
                }
                Toggle(isOn: $settings.hideSensitive) {
                    Text("Hide IDs and documents")
                    Text("\(AppLock.biometryName) to view passports and cards")
                }
                Toggle(isOn: $settings.localOnly) {
                    Text("Keep on this Mac only")
                    Text(AppConfig.iCloudEnabled ? "Turns off iCloud sync. Applies next time Bowerbird opens."
                                                 : "This version keeps everything on this Mac.")
                }
                .disabled(!AppConfig.iCloudEnabled)
            } footer: {
                Text("Hidden items need \(AppLock.biometryName) to open and never appear in Spotlight. AI runs on this Mac. Nothing is sent to us.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct StoragePane: View {
    @Environment(SyncMonitor.self) private var sync
    @Environment(\.modelContext) private var context
    @Query private var items: [Item]
    @Query private var attachments: [Attachment]
    @State private var exporting = false
    @State private var exportError: String?

    private var bytes: Int { attachments.reduce(0) { $0 + $1.byteCount } }

    var body: some View {
        Form {
            Section {
                LabeledContent("Items", value: items.count.formatted())
                LabeledContent("Files", value: Int64(bytes).formatted(.byteCount(style: .file)))
                LabeledContent("iCloud sync") {
                    HStack(spacing: 6) {
                        if sync.isSyncing { ProgressView().controlSize(.small) }
                        Text(sync.status)
                    }
                }
            } footer: {
                Text(sync.detail.replacingOccurrences(of: "this device", with: "this Mac"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent {
                    Button(exporting ? "Exporting…" : "Export…", action: export)
                        .disabled(exporting || items.isEmpty)
                } label: {
                    Text("Export everything")
                    Text("Originals plus extracted text, as a ZIP")
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
        .alert("Couldn't export", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(exportError ?? "")
        }
    }

    private func export() {
        exporting = true
        defer { exporting = false }
        do {
            let zip = try Exporter.exportAll(in: context)
            let panel = NSSavePanel()
            panel.nameFieldStringValue = zip.lastPathComponent
            panel.allowedContentTypes = [.zip]
            guard panel.runModal() == .OK, let destination = panel.url else { return }
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: zip, to: destination)
            NSWorkspace.shared.activateFileViewerSelecting([destination])
        } catch {
            exportError = error.localizedDescription
        }
    }
}
#endif
