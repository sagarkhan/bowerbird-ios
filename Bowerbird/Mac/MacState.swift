#if os(macOS)
import AppKit
import SwiftData
import SwiftUI

/// What the Mac window shows and the actions its menus and toolbar share.
/// There is one main window, so one of these for the whole app.
@MainActor
@Observable
final class MacState {
    enum Section: Hashable {
        case home, inbox, reminders, library
        case collection(UUID)
    }

    enum Composer: String, Identifiable {
        case note, link
        var id: String { rawValue }
    }

    var section: Section? = .home
    /// The Ask field in the toolbar. Not empty: the window shows answers.
    var query = ""
    var searching = false
    var composer: Composer?
    var importing = false
    var showInspector = true
    /// What is being dragged over the window, for the drop overlay.
    let drop = DropState()

    /// Set by the main window once it's on screen, so the menu bar and the
    /// global shortcut can open windows.
    var openQuickSave: (() -> Void)?
    var openMain: (() -> Void)?
    var openSettings: (() -> Void)?

    let context: ModelContext
    let processor: Processor

    init(context: ModelContext, processor: Processor) {
        self.context = context
        self.processor = processor
    }

    /// Saves whatever is on the clipboard to the Inbox. Returns how many items.
    @discardableResult
    func saveClipboard() -> Int {
        // Files copied in Finder are saved as the files, not their names.
        let files = NSPasteboard.general.readObjects(forClasses: [NSURL.self],
                                                     options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        if !files.isEmpty { return importFiles(files) }
        let count = Importer.pasteboard(in: context)
        finishImport(count)
        return count
    }

    /// Saves files chosen in an open panel or dropped on the window.
    @discardableResult
    func importFiles(_ urls: [URL]) -> Int {
        let count = urls.compactMap { Importer.file(at: $0, in: context) }.count
        finishImport(count)
        return count
    }

    func finishImport(_ count: Int) {
        guard count > 0 else { return }
        try? context.save()
        processor.run(in: context)
    }

    func show(_ section: Section) {
        query = ""
        self.section = section
        openMain?()
        NSApp.activate()
    }
}

@MainActor
enum MacItemActions {
    /// Opens the item the way Finder would: files in their own app, links in
    /// the browser. Notes, and anything else, open in an item window.
    static func open(_ item: Item, settings: AppSettings, openWindow: OpenWindowAction) async {
        guard await unlock(item, settings: settings, reason: "Open a hidden item") else { return }
        if let file = item.sortedAttachments.first?.temporaryFileURL() {
            NSWorkspace.shared.open(file)
        } else if let url = item.url {
            NSWorkspace.shared.open(url)
        } else {
            openWindow(id: "item", value: item.id)
        }
    }

    static func showDetails(_ item: Item, settings: AppSettings, openWindow: OpenWindowAction) async {
        guard await unlock(item, settings: settings, reason: "Open a hidden item") else { return }
        openWindow(id: "item", value: item.id)
    }

    /// Hidden items (IDs and documents) need Touch ID first.
    static func unlock(_ item: Item, settings: AppSettings, reason: String) async -> Bool {
        guard item.isMasked(in: settings) else { return true }
        return await AppLock.authenticate(reason: reason)
    }

    static func delete(_ item: Item, in context: ModelContext) {
        Spotlight.remove(id: item.id.uuidString)
        (item.reminders ?? []).forEach(ReminderScheduler.cancel)
        context.delete(item)
        try? context.save()
    }
}
#endif
