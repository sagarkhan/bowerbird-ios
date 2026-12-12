#if os(macOS)
import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Quick save, from the menu bar or ⌥⌘V anywhere: the clipboard, a
/// screenshot, a file or a note, straight to the Inbox.
struct QuickSaveView: View {
    @Environment(MacState.self) private var state
    @State private var clip = Clipboard.Contents.empty
    @State private var writing = false
    @State private var note = ""
    @State private var saved: Int?
    @FocusState private var noteFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Quick save")
                    .font(.headline)
                Spacer()
                Text("⌥⌘V")
                    .font(.callout)
                    .foregroundStyle(Palette.secondary)
                    .accessibilityLabel("Option Command V")
            }
            if let saved {
                done(saved)
            } else {
                if writing { noteField } else { clipboardCard }
                HStack(spacing: 8) {
                    tool("Screenshot", symbol: "camera.viewfinder", action: screenshot)
                    tool("Choose file", symbol: "doc", action: chooseFiles)
                    tool("Type a note", symbol: "square.and.pencil") {
                        writing = true
                        noteFocused = true
                    }
                }
                Button(action: save) {
                    Text("Save to Inbox").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(writing ? note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : clip == .empty)
            }
        }
        .padding(16)
        .frame(width: 320)
        .onAppear { reset() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if saved == nil, !writing { clip = Clipboard.contents }
        }
    }

    private var clipboardCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("From clipboard")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.secondary)
            Label(clip.label, systemImage: clip.symbol)
                .font(.body.weight(.medium))
                .foregroundStyle(clip == .empty ? Palette.secondary : Palette.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Palette.card2, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var noteField: some View {
        TextField("Write anything: a code, a place, an idea", text: $note, axis: .vertical)
            .lineLimit(4...8)
            .textFieldStyle(.plain)
            .focused($noteFocused)
            .padding(10)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.rule))
    }

    private func tool(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .medium))
                Text(title)
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(.bordered)
    }

    private func done(_ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(count == 1 ? "Saved to your Inbox." : "Saved \(count) items to your Inbox.",
                  systemImage: "checkmark.circle.fill")
                .font(.body.weight(.medium))
                .foregroundStyle(Palette.tint)
            HStack {
                Button("Open Inbox") { state.show(.inbox) }
                    .keyboardShortcut(.defaultAction)
                Button("Save another") { reset() }
            }
        }
    }

    // MARK: Actions

    private func reset() {
        saved = nil
        writing = false
        note = ""
        clip = Clipboard.contents
    }

    private func save() {
        if writing {
            Importer.note(note, in: state.context)
            state.finishImport(1)
            saved = 1
        } else {
            let count = state.saveClipboard()
            if count > 0 { saved = count }
        }
    }

    private func chooseFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = "Save to Inbox"
        NSApp.activate()
        panel.begin { response in
            guard response == .OK else { return }
            let count = state.importFiles(panel.urls)
            if count > 0 { saved = count }
        }
    }

    /// The system's own crosshair; nothing is saved if it's cancelled.
    private func screenshot() {
        let name = "Screenshot \(Date.now.formatted(.dateTime.day().month(.abbreviated).hour().minute())).png"
            .replacingOccurrences(of: ":", with: ".")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-i", "-x", url.path]
        process.terminationHandler = { _ in
            Task { @MainActor in
                guard FileManager.default.fileExists(atPath: url.path) else { return }
                let count = state.importFiles([url])
                try? FileManager.default.removeItem(at: url)
                if count > 0 { saved = count }
            }
        }
        try? process.run()
    }
}

/// What's on the clipboard, read from its types only, so looking doesn't
/// count as pasting.
enum Clipboard {
    enum Contents {
        case empty, files, link, image, text

        var label: String {
            switch self {
            case .empty: "Nothing on the clipboard"
            case .files: "Files from Finder"
            case .link: "A link"
            case .image: "A picture"
            case .text: "Some text"
            }
        }

        var symbol: String {
            switch self {
            case .empty: "doc.on.clipboard"
            case .files: "doc.on.doc"
            case .link: "link"
            case .image: "photo"
            case .text: "text.alignleft"
            }
        }
    }

    static var contents: Contents {
        let types = NSPasteboard.general.types ?? []
        if types.contains(.fileURL) { return .files }
        if types.contains(.URL) { return .link }
        if types.contains(where: { [.png, .tiff].contains($0) }) { return .image }
        if types.contains(.string) { return .text }
        return .empty
    }
}

/// ⌥⌘V from any app opens Quick save. A Carbon hot key needs no
/// Accessibility access, so it works inside the sandbox.
@MainActor
final class QuickSaveHotKey {
    static let shared = QuickSaveHotKey()
    var action: (() -> Void)?
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    func register() {
        guard hotKey == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { QuickSaveHotKey.shared.action?() }
            return noErr
        }, 1, &spec, nil, &handler)
        let id = EventHotKeyID(signature: OSType(0x4252_4442), id: 1) // "BRDB"
        RegisterEventHotKey(UInt32(kVK_ANSI_V), UInt32(cmdKey | optionKey), id, GetApplicationEventTarget(), 0, &hotKey)
    }
}

/// File and View menu items for the Mac window.
struct MacCommands: Commands {
    let state: MacState

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Note") { state.show(state.section ?? .home); state.composer = .note }
                .keyboardShortcut("n")
            Button("New Link…") { state.show(state.section ?? .home); state.composer = .link }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            Button("Choose Files…") { state.show(state.section ?? .home); state.importing = true }
                .keyboardShortcut("o")
            Divider()
            Button("Quick Save…") { state.openQuickSave?() }
                .keyboardShortcut("v", modifiers: [.command, .option])
        }
        CommandGroup(before: .sidebar) {
            Button("Home") { state.show(.home) }.keyboardShortcut("1")
            Button("Inbox") { state.show(.inbox) }.keyboardShortcut("2")
            Button("Reminders") { state.show(.reminders) }.keyboardShortcut("3")
            Button("Library") { state.show(.library) }.keyboardShortcut("4")
            Divider()
            Button("Ask Your Vault") {
                state.openMain?()
                state.searching = true
            }
            .keyboardShortcut("k")
            Button(state.showInspector ? "Hide Inspector" : "Show Inspector") { state.showInspector.toggle() }
                .keyboardShortcut("i", modifiers: [.command, .option])
            Divider()
        }
    }
}
#endif
