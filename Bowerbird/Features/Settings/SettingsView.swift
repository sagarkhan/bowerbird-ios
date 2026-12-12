#if os(iOS)
import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Environment(SyncMonitor.self) private var sync
    @Query private var items: [Item]

    @State private var exportURL: URL?
    @State private var exporting = false
    @State private var exportError: String?
    @State private var showWelcome = false
    @State private var editingProfile = false
    @State private var draftsShareNotes = AppConfig.draftsShareNotes
    @State private var autoFile = AppConfig.autoFileCollections
    @State private var autoKeep = AppConfig.autoKeepShares

    private var totalBytes: Int64 {
        Int64(items.flatMap { $0.attachments ?? [] }.reduce(0) { $0 + $1.byteCount })
    }

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Button { editingProfile = true } label: {
                    HStack(spacing: 14) {
                        ProfileAvatar(name: settings.profileName, photo: settings.profilePhoto, size: 52)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(settings.profileName.isEmpty ? "Add your name" : settings.profileName)
                                .font(.headline)
                                .foregroundStyle(Palette.text)
                            Text("Name and photo")
                                .font(.subheadline)
                                .foregroundStyle(Palette.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Section {
                HStack(spacing: 8) {
                    trust("On-device", "AI never leaves this device")
                    trust("No servers", settings.syncsWithICloud ? "Sync via your iCloud" : "Kept on this device")
                    trust("No tracking", "Data not collected")
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section {
                AppIconPicker()
            } header: {
                Text("App icon")
            } footer: {
                Text("Changes the icon on your Home Screen and in the App Library. Each icon has dark, clear and tinted looks too.")
            }

            Section("Appearance") {
                Picker("Appearance", selection: $settings.appearance) {
                    ForEach(Appearance.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            Section {
                Toggle("Lock with \(AppLock.biometryName)", isOn: $settings.lockEnabled)
                Toggle("Hide IDs and documents", isOn: $settings.hideSensitive)
                Toggle("Keep on this device only", isOn: $settings.localOnly)
            } header: {
                Text("Privacy")
            } footer: {
                Text(settings.localOnly == sync.enabled && AppConfig.iCloudEnabled
                     ? (settings.localOnly ? "Sync stops the next time you open Bowerbird." : "Sync starts the next time you open Bowerbird.")
                     : "Hidden items need \(AppLock.biometryName) to open and never appear in Spotlight.")
            }

            Section {
                Toggle("Keep shared items automatically", isOn: $autoKeep)
                    .onChange(of: autoKeep) { _, on in AppConfig.autoKeepShares = on }
            } header: {
                Text("Saving")
            } footer: {
                Text("Things you share from other apps go straight into your vault instead of waiting in the Inbox for you to tap Keep. Dates Bowerbird finds still show on the item for you to confirm.")
            }

            Section {
                Toggle("Archive expired documents", isOn: $settings.autoArchiveExpired)
                    .onChange(of: settings.autoArchiveExpired) { _, on in
                        if on { Archiver.archiveExpired(in: context) }
                    }
            } footer: {
                Text("When an expiry or warranty end date on an item has passed, it moves to the Archived collection. Nothing is deleted, and you can move it back any time.")
            }

            Section {
                Toggle("Describe what you share", isOn: $draftsShareNotes)
                    .onChange(of: draftsShareNotes) { _, on in AppConfig.draftsShareNotes = on }
                Toggle("Sort into collections automatically", isOn: $autoFile)
                    .onChange(of: autoFile) { _, on in AppConfig.autoFileCollections = on }
            } header: {
                Text("Apple Intelligence")
            } footer: {
                Text(SmartAssist.isAvailable
                     ? "Descriptions: when you share to Bowerbird, Apple Intelligence reads it on this device and writes a short description, kept under Text read on this device. Your note stays yours to write. The one-tap Save to Bowerbird action skips this.\n\nSorting: each new item goes into the collection that fits, chosen from your own collections and the built-in ones. You can move it any time."
                     : "Needs a device with Apple Intelligence turned on for descriptions. Without it, sorting uses simple keyword rules.")
            }

            Section {
                LabeledContent("iCloud sync") {
                    HStack(spacing: 8) {
                        if sync.isSyncing { ProgressView().controlSize(.small) }
                        Text(sync.status)
                    }
                }
            } header: {
                Text("iCloud")
            } footer: {
                Text(sync.detail)
            }

            Section {
                LabeledContent("Items", value: "\(items.count)")
                LabeledContent("Files", value: ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))
                Button {
                    export()
                } label: {
                    HStack {
                        Label("Export everything", systemImage: "square.and.arrow.up")
                        Spacer()
                        if exporting { ProgressView() }
                    }
                }
                .disabled(exporting || items.isEmpty)
            } header: {
                Text("Storage")
            } footer: {
                Text((sync.enabled ? "Photos and files use your own iCloud space. " : "")
                     + "Export gives you every original plus the text read from it, as a ZIP. Yours to keep.")
            }

            Section("About") {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                Text("Free, with no ads, subscriptions or tracking.").foregroundStyle(Palette.secondary)
                Button("Why Bowerbird?") { showWelcome = true }
            }
        }
        .scrollContentBackground(.hidden)
        .readableWidth()
        .background(Palette.ground)
        .navigationTitle("Settings")
        .sheet(item: $exportURL) { url in
            ShareSheet(items: [url]).presentationDetents([.medium, .large])
        }
        .alert("Couldn't export", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(exportError ?? "")
        }
        .fullScreenCover(isPresented: $showWelcome) { WelcomeView() }
        .sheet(isPresented: $editingProfile) { ProfileEditor() }
    }

    private func trust(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline.weight(.bold))
            Text(detail).font(.caption)
        }
        .foregroundStyle(Palette.tintSoftText)
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
        .background(Palette.tintSoft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func export() {
        exporting = true
        Task {
            defer { exporting = false }
            do { exportURL = try Exporter.exportAll(in: context) } catch { exportError = error.localizedDescription }
        }
    }
}

/// Teal (default), Satin and Olive. iOS confirms the change with its own alert.
struct AppIconPicker: View {
    @State private var current = AppIconManager.current
    @State private var failed = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppIconChoice.allCases) { choice in
                Button {
                    guard choice != current else { return }
                    let previous = current
                    current = choice   // show the ring now; iOS's alert comes after
                    Task {
                        do {
                            try await AppIconManager.set(choice)
                        } catch {
                            current = previous
                            failed = true
                        }
                    }
                } label: {
                    VStack(spacing: 8) {
                        Image(choice.previewImage)
                            .resizable()
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 14.5, style: .continuous))
                            .padding(3)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(current == choice ? Palette.tint : .clear, lineWidth: 2.5)
                            )
                            .overlay(alignment: .bottomTrailing) {
                                if current == choice {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.title3)
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(Palette.onTint, Palette.tint)
                                        .background(Circle().fill(Palette.card).padding(-2))
                                        .offset(x: 6, y: 6)
                                }
                            }
                        Text(choice.label)
                            .font(.subheadline.weight(current == choice ? .bold : .medium))
                            .foregroundStyle(Palette.text)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(choice.label) icon")
                .accessibilityAddTraits(current == choice ? .isSelected : [])
            }
        }
        .disabled(!AppIconManager.isSupported)
        .alert("Couldn't change the icon", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        }
    }
}
#endif
