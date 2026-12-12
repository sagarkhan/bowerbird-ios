#if os(macOS)
import AppKit
import CoreSpotlight
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The Mac window: a sidebar of places and collections, the saves in a grid,
/// and the chosen one in the inspector. Anything dropped on it is saved.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(AppSettings.self) private var settings
    @Environment(Processor.self) private var processor
    @Environment(AppLock.self) private var lock
    @Environment(MacState.self) private var state

    @Query(filter: #Predicate<Item> { $0.isInInbox }) private var inbox: [Item]
    @Query(filter: #Predicate<Reminder> { !$0.isConfirmed && !$0.isDismissed && !$0.isDone }) private var suggested: [Reminder]
    @Query(filter: #Predicate<Item> { !$0.isInInbox }, sort: \Item.createdAt, order: .reverse) private var library: [Item]
    @Query(sort: \VaultCollection.sortIndex) private var collections: [VaultCollection]

    var body: some View {
        @Bindable var state = state
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .searchable(text: $state.query, isPresented: $state.searching, placement: .toolbar, prompt: "Ask your vault")
        .toolbar {
            if state.section != .inbox || !state.query.isEmpty {
                ToolbarItem(placement: .primaryAction) { CaptureButton() }
            }
        }
        .onDrop(of: VaultDrop.types, delegate: VaultDrop(state: state.drop, mac: state))
        .overlay {
            if state.drop.count > 0 { DropOverlay(count: state.drop.count, allFiles: state.drop.allFiles) }
        }
        .overlay {
            if lock.isLocked { MacLockScreen() }
        }
        .sheet(item: $state.composer) { composer in
            Group {
                switch composer {
                case .note: NoteComposer { processor.run(in: context) }
                case .link: LinkComposer { processor.run(in: context) }
                }
            }
            .frame(minWidth: 460, minHeight: 300)
        }
        .fileImporter(isPresented: $state.importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { state.importFiles(urls) }
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            if let id = (activity.userInfo?[CSSearchableItemActivityIdentifier] as? String).flatMap(UUID.init) {
                openWindow(id: "item", value: id)
            }
        }
        .frame(minWidth: 820, minHeight: 520)
        .onAppear {
            state.openQuickSave = { [openWindow] in
                openWindow(id: "quick-save")
                NSApp.activate()
            }
            state.openMain = { [openWindow] in openWindow(id: "main") }
            state.openSettings = { [openSettings] in openSettings() }
            AppIconManager.applySaved()
            lock.lockIfNeeded(settings)
            refresh()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        @Bindable var state = state
        return List(selection: $state.section) {
            Label("Home", systemImage: "house")
                .tag(MacState.Section.home)
            Label("Inbox", systemImage: "tray")
                .badge(inbox.count)
                .tag(MacState.Section.inbox)
            Label("Reminders", systemImage: "bell")
                .badge(suggested.count)
                .tag(MacState.Section.reminders)
            Label("Library", systemImage: "square.grid.2x2")
                .badge(library.count)
                .tag(MacState.Section.library)
            if !collections.isEmpty {
                Section("Collections") {
                    ForEach(collections) { collection in
                        Label {
                            Text(collection.name)
                        } icon: {
                            Image(systemName: collection.glyph)
                                .foregroundStyle(collection.hue.strong)
                        }
                        .badge(collection.count)
                        .tag(MacState.Section.collection(collection.id))
                    }
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 300)
        .safeAreaInset(edge: .bottom) {
            SettingsLink {
                Label("Settings…", systemImage: "gearshape")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.secondary)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .onChange(of: state.section) { _, _ in state.query = "" }
    }

    // MARK: Detail

    @ViewBuilder
    private var detail: some View {
        if !state.query.trimmingCharacters(in: .whitespaces).isEmpty {
            MacAskResults(query: state.query)
        } else {
            switch state.section ?? .home {
            case .home:
                MacHome()
            case .inbox:
                InboxView()
            case .reminders:
                RemindersView()
            case .library:
                MacItemBrowser(title: "Library", items: library)
            case .collection(let id):
                if let collection = collections.first(where: { $0.id == id }) {
                    MacItemBrowser(title: collection.name, items: collection.items ?? [],
                                   emptySymbol: collection.glyph, emptyTitle: "No saves in \(collection.name) yet",
                                   emptyMessage: "Move saves here from their menu, or let the on-device reader sort new ones.")
                } else {
                    MacItemBrowser(title: "Library", items: library)
                }
            }
        }
    }

    /// Imports shares and reads anything new.
    private func refresh() {
        Importer.importDrops(in: context)
        processor.run(in: context)
        if settings.autoArchiveExpired { Archiver.archiveExpired(in: context) }
        Task { await SyncMaintenance.run(in: context) }
    }
}

// MARK: - Home

private struct MacHome: View {
    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]
    @Query(filter: #Predicate<Reminder> { $0.isConfirmed && !$0.isDone }, sort: \Reminder.dueDate)
    private var reminders: [Reminder]

    private var comingUp: [Reminder] {
        reminders.filter { !$0.hasPassed && $0.item != nil }.prefix(4).map { $0 }
    }

    var body: some View {
        MacItemBrowser(title: "Home", items: Array(items.prefix(60)),
                       emptySymbol: "tray.and.arrow.down", emptyTitle: "Your vault is empty",
                       emptyMessage: "Drop files, PDFs, images or links anywhere in this window, or use New save.") { select in
            if !comingUp.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Coming up")
                        .font(.title3.weight(.bold))
                        .padding(.bottom, 4)
                    ForEach(comingUp) { reminder in
                        Button {
                            if let item = reminder.item { select(item) }
                        } label: {
                            ReminderLine(reminder: reminder)
                        }
                        .buttonStyle(.plain)
                        if reminder.id != comingUp.last?.id { Divider() }
                    }
                }
                .padding(16)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.separator))
                .frame(maxWidth: 640, alignment: .leading)
                Text("Recent saves")
                    .font(.title3.weight(.bold))
                    .padding(.top, 8)
            }
        }
    }
}

// MARK: - Ask

private struct MacAskResults: View {
    let query: String
    @Query(sort: \Item.createdAt, order: .reverse) private var all: [Item]
    @State private var matches: [Item] = []
    @State private var searchedFor = ""

    var body: some View {
        MacItemBrowser(title: "Ask", items: matches, sorts: [.relevance, .newest, .oldest, .name],
                       noun: ("match", "matches"), emptySymbol: "magnifyingglass",
                       emptyTitle: searchedFor == query ? "Nothing matches \u{201C}\(query)\u{201D}" : "Looking…",
                       emptyMessage: "Try other words: a shop, a date, a name, or what's in the picture.",
                       showsDropHint: false)
            .task(id: query) {
                try? await Task.sleep(for: .milliseconds(180))
                guard !Task.isCancelled else { return }
                let found = await AskEngine.search(query, in: all)
                guard !Task.isCancelled else { return }
                matches = found.map(\.item)
                searchedFor = query
            }
    }
}

// MARK: - New save

/// New save in the toolbar: a note, a link, files or the clipboard.
struct CaptureButton: View {
    @Environment(MacState.self) private var state

    var body: some View {
        Menu {
            Button("Note", systemImage: "note.text") { state.composer = .note }
            Button("Link", systemImage: "link") { state.composer = .link }
            Button("Choose Files…", systemImage: "doc") { state.importing = true }
            Divider()
            Button("Paste from Clipboard", systemImage: "doc.on.clipboard") { state.saveClipboard() }
        } label: {
            Label("New save", systemImage: "plus")
        }
        .help("Save a note, a link, files or what's on the clipboard")
    }
}

// MARK: - Drop

@MainActor
@Observable
final class DropState {
    var count = 0
    var allFiles = true
}

/// Files, links, pictures or text dropped anywhere on the window go to the Inbox.
struct VaultDrop: DropDelegate {
    static let types: [UTType] = [.fileURL, .url, .image, .plainText]
    let state: DropState
    let mac: MacState

    func validateDrop(info: DropInfo) -> Bool { info.hasItemsConforming(to: Self.types) }

    func dropEntered(info: DropInfo) {
        let providers = info.itemProviders(for: Self.types)
        state.count = max(providers.count, 1)
        state.allFiles = providers.allSatisfy { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .copy) }

    func dropExited(info: DropInfo) { state.count = 0 }

    func performDrop(info: DropInfo) -> Bool {
        state.count = 0
        let providers = info.itemProviders(for: Self.types)
        Task { @MainActor in
            var saved = 0
            for provider in providers {
                if await VaultDrop.save(provider, in: mac.context) { saved += 1 }
            }
            mac.finishImport(saved)
        }
        return !providers.isEmpty
    }

    @MainActor
    private static func save(_ provider: NSItemProvider, in context: ModelContext) async -> Bool {
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
            || provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
           let url = await load(URL.self, from: provider) {
            if url.isFileURL { return Importer.file(at: url, in: context) != nil }
            if url.scheme?.hasPrefix("http") == true {
                Importer.link(url, in: context)
                return true
            }
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier),
           let data = await loadData(.image, from: provider) {
            let type = provider.registeredContentTypes.first { $0.conforms(to: .image) } ?? .png
            Importer.data(data, filename: "Dropped image.\(type.preferredFilenameExtension ?? "png")", type: type, in: context)
            return true
        }
        if let text = await load(String.self, from: provider)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            if let url = URL(string: text), url.scheme?.hasPrefix("http") == true, !text.contains(" ") {
                Importer.link(url, in: context)
            } else {
                Importer.note(text, in: context)
            }
            return true
        }
        return false
    }

    private static func load<T: _ObjectiveCBridgeable>(_ type: T.Type, from provider: NSItemProvider) async -> T?
    where T._ObjectiveCType: NSItemProviderReading {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: type) { value, _ in continuation.resume(returning: value) }
        }
    }

    private static func loadData(_ type: UTType, from provider: NSItemProvider) async -> Data? {
        await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(for: type) { data, _ in continuation.resume(returning: data) }
        }
    }
}

private struct DropOverlay: View {
    let count: Int
    let allFiles: Bool

    private var headline: String {
        let noun = allFiles ? (count == 1 ? "file" : "files") : (count == 1 ? "item" : "items")
        return count == 1 ? "Drop to save 1 \(noun)" : "Drop to save \(count) \(noun)"
    }

    var body: some View {
        ZStack {
            Palette.tint.opacity(0.08)
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Palette.tint, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                .padding(14)
            VStack(spacing: 10) {
                Image(systemName: "tray.and.arrow.down.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Palette.tint)
                Text(headline)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Palette.text)
                Text("They go to your Inbox. Text is read on this Mac.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondary)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Lock

private struct MacLockScreen: View {
    @Environment(AppLock.self) private var lock

    var body: some View {
        ZStack {
            Palette.ground
            VStack(spacing: 16) {
                Image("IconPreview-Teal")
                    .resizable()
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                    .accessibilityHidden(true)
                Text("Bowerbird is locked")
                    .font(.title2.weight(.bold))
                Button("Unlock with \(AppLock.biometryName)") {
                    Task { await lock.unlock() }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
        .task { await lock.unlock() }
    }
}

// MARK: - Item window

/// One save in its own window, for reading and editing it.
struct MacItemWindow: View {
    @Query private var matches: [Item]

    init(id: UUID?) {
        let target = id ?? UUID()
        _matches = Query(filter: #Predicate<Item> { $0.id == target })
    }

    var body: some View {
        Group {
            if let item = matches.first {
                NavigationStack { ItemDetailView(item: item) }
            } else {
                ContentUnavailableView("This save was deleted", systemImage: "trash")
            }
        }
        .frame(minWidth: 440, minHeight: 520)
    }
}
#endif
