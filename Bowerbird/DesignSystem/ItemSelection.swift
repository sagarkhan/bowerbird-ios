import SwiftData
import SwiftUI

// Choosing several saved items at once and sharing them together. The screen
// keeps whether it is selecting and what is chosen, and `selectAndShare` adds
// the toolbar buttons and the share sheet. Lists with a view options menu
// start choosing from Select in that menu; Ask, which has none, gets a Select
// button. While selecting, `ItemBrowser` turns taps into choices.

extension EnvironmentValues {
    /// Set while a list is choosing items; taps then choose instead of open.
    @Entry var itemSelection: Binding<Set<PersistentIdentifier>>? = nil
}

/// Things to hand to the share sheet.
struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}

@MainActor
enum ItemShare {
    /// What one item sends: its link, its file, or its title and note.
    static func shareable(_ item: Item) -> Any {
        if let url = item.url { return url }
        if let file = item.sortedAttachments.first?.temporaryFileURL() { return file }
        return [item.displayTitle, item.note].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// The items ready to share, or nil if hidden items (IDs and documents)
    /// are among them and Face ID wasn't passed, as when opening one.
    static func payload(for items: [Item], hideSensitive: Bool) async -> SharePayload? {
        guard !items.isEmpty else { return nil }
        if hideSensitive && items.contains(where: \.isSensitive) {
            let reason = items.count == 1 ? "Share a hidden item" : "Share hidden items"
            guard await AppLock.authenticate(reason: reason) else { return nil }
        }
        return SharePayload(items: items.map(shareable))
    }
}

/// Select, Select All, Share and Done in the toolbar, and the share sheet.
private struct SelectAndShare: ViewModifier {
    /// The items on screen, in the order they're shown.
    let items: [Item]
    /// Shows a Select button; off where the view options menu has Select.
    let selectButton: Bool
    @Binding var selecting: Bool
    @Binding var selected: Set<PersistentIdentifier>
    @Environment(AppSettings.self) private var settings
    @State private var sharing: SharePayload?

    private var allIDs: Set<PersistentIdentifier> { Set(items.map(\.persistentModelID)) }

    func body(content: Content) -> some View {
        content
            .environment(\.itemSelection, selecting ? $selected : nil)
            .toolbar { toolbar }
            .sheet(item: $sharing) { payload in
                ShareSheet(items: payload.items).presentationDetents([.medium, .large])
            }
            .onChange(of: items.map(\.persistentModelID)) { _, ids in
                // The list changed: keep only choices that are still in it.
                selected.formIntersection(ids)
                if ids.isEmpty { selecting = false }
            }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if selecting {
            ToolbarItem(placement: .topBarLeading) {
                Button(selected == allIDs ? "Deselect All" : "Select All") {
                    selected = selected == allIDs ? [] : allIDs
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Share", systemImage: "square.and.arrow.up", action: share)
                    .disabled(selected.isEmpty)
                    .accessibilityLabel(selected.isEmpty ? "Share" : "Share \(selected.count) items")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") {
                    selecting = false
                    selected = []
                }
                .fontWeight(.semibold)
            }
        } else if selectButton && !items.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Select") {
                    hideKeyboard()
                    selecting = true
                }
            }
        }
    }

    private func share() {
        let chosen = items.filter { selected.contains($0.persistentModelID) }
        Task {
            sharing = await ItemShare.payload(for: chosen, hideSensitive: settings.hideSensitive)
        }
    }
}

extension View {
    /// Lets the person choose several of `items` and share them together.
    func selectAndShare(_ items: [Item], selecting: Binding<Bool>,
                        selected: Binding<Set<PersistentIdentifier>>, selectButton: Bool = false) -> some View {
        modifier(SelectAndShare(items: items, selectButton: selectButton, selecting: selecting, selected: selected))
    }
}

/// The title while choosing: how many are chosen.
func selectionTitle(_ selected: Set<PersistentIdentifier>) -> String {
    selected.isEmpty ? "Select items" : "\(selected.count) selected"
}

/// The round tick shown on items while choosing.
struct SelectionMark: View {
    let isSelected: Bool

    var body: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .symbolRenderingMode(.palette)
            .foregroundStyle(isSelected ? Color.white : Palette.secondary,
                             isSelected ? Palette.tint : Palette.card)
            .accessibilityHidden(true)
    }
}
