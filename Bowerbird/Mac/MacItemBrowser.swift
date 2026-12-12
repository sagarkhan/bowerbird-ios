#if os(macOS)
import SwiftData
import SwiftUI

enum MacSort: String, CaseIterable, Identifiable {
    case relevance, newest, oldest, name
    var id: String { rawValue }

    var label: String {
        switch self {
        case .relevance: "Best match"
        case .newest: "Newest first"
        case .oldest: "Oldest first"
        case .name: "By name"
        }
    }

    func apply(_ items: [Item]) -> [Item] {
        switch self {
        case .relevance: items
        case .newest: items.sorted { $0.createdAt > $1.createdAt }
        case .oldest: items.sorted { $0.createdAt < $1.createdAt }
        case .name: items.sorted { $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending }
        }
    }
}

/// A grid of saves with the selected one in the inspector: Home, Library,
/// a collection, or Ask's answers.
struct MacItemBrowser<Header: View>: View {
    let title: String
    let items: [Item]
    var sorts: [MacSort] = [.newest, .oldest, .name]
    var noun = ("item", "items")
    var emptySymbol = "square.grid.2x2"
    var emptyTitle = "Nothing here yet"
    var emptyMessage = "Drop files, PDFs, images or links anywhere in this window to save them."
    var showsDropHint = true
    @ViewBuilder var header: (_ select: @escaping (Item) -> Void) -> Header

    @Environment(MacState.self) private var state
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context
    @Environment(\.openWindow) private var openWindow
    @Query(sort: \VaultCollection.sortIndex) private var collections: [VaultCollection]
    @State private var selection: PersistentIdentifier?
    @State private var sort: MacSort?
    @State private var deleting: Item?
    @State private var sharing: SharePayload?

    private var currentSort: MacSort { sort ?? sorts.first ?? .newest }
    private var sorted: [Item] { currentSort.apply(items) }
    private var selected: Item? { items.first { $0.persistentModelID == selection } }

    var body: some View {
        @Bindable var state = state
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header { select($0) }
                    if items.isEmpty {
                        EmptyStateView(symbol: emptySymbol, title: emptyTitle, message: emptyMessage)
                            .padding(.top, 48)
                    } else {
                        grid
                        if showsDropHint {
                            Text("Drop files, PDFs, images or links anywhere in this window to save them.")
                                .font(.footnote)
                                .foregroundStyle(Palette.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 4)
                        }
                    }
                }
                .padding(24)
            }
            .background(Palette.ground)
            .navigationTitle(title)
            .onDeleteCommand { deleting = selected }
            .confirmationDialog(deleting.map { "Delete \u{201C}\($0.displayTitle)\u{201D}?" } ?? "",
                                isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                                titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let deleting { MacItemActions.delete(deleting, in: context) }
                    deleting = nil
                }
            } message: {
                Text("It's removed from this Mac and your other devices.")
            }
            .sharePicker($sharing)
            .inspector(isPresented: $state.showInspector) {
                Group {
                    if let selected {
                        MacInspector(item: selected)
                    } else {
                        ContentUnavailableView("No selection", systemImage: "square.dashed",
                                               description: Text("Choose a save to see it here."))
                    }
                }
                .inspectorColumnWidth(min: 260, ideal: 300, max: 420)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        state.showInspector.toggle()
                    } label: {
                        Label("Inspector", systemImage: "sidebar.trailing")
                    }
                    .help(state.showInspector ? "Hide the inspector" : "Show the inspector")
                }
            }
            .onAppear { keepSelection() }
            .onChange(of: items.map(\.persistentModelID)) { _, _ in keepSelection() }
        }
    }

    private var grid: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text(items.count == 1 ? "1 \(noun.0)" : "\(items.count) \(noun.1)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.text)
                Spacer()
                if sorts.count > 1 {
                    Picker("Sort", selection: Binding(get: { currentSort }, set: { sort = $0 })) {
                        ForEach(sorts) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 168, maximum: 260), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(sorted) { item in
                    MacTile(item: item, selected: item.persistentModelID == selection,
                            select: { select(item) },
                            open: { select(item); Task { await MacItemActions.open(item, settings: settings, openWindow: openWindow) } })
                        .contextMenu { menu(for: item) }
                }
            }
        }
    }

    @ViewBuilder
    private func menu(for item: Item) -> some View {
        Button("Open") { Task { await MacItemActions.open(item, settings: settings, openWindow: openWindow) } }
        Button("Show Details") { Task { await MacItemActions.showDetails(item, settings: settings, openWindow: openWindow) } }
        Button("Share…") {
            Task { sharing = await ItemShare.payload(for: [item], hideSensitive: settings.hideSensitive) }
        }
        Divider()
        Button(item.isPinned ? "Unpin" : "Pin") {
            item.isPinned.toggle()
            item.touch()
            try? context.save()
        }
        if !collections.isEmpty {
            Menu("Move to") {
                ForEach(collections) { collection in
                    Button(collection.name) {
                        item.collection = collection
                        item.isInInbox = false
                        item.touch()
                        try? context.save()
                    }
                    .disabled(item.collection == collection)
                }
            }
        }
        Divider()
        Button("Delete…", role: .destructive) { deleting = item }
    }

    private func select(_ item: Item) {
        selection = item.persistentModelID
    }

    /// Keeps something chosen: the first save when nothing is, or when the
    /// chosen one left this list.
    private func keepSelection() {
        if let selection, items.contains(where: { $0.persistentModelID == selection }) { return }
        selection = sorted.first?.persistentModelID
    }
}

extension MacItemBrowser where Header == EmptyView {
    init(title: String, items: [Item], sorts: [MacSort] = [.newest, .oldest, .name], noun: (String, String) = ("item", "items"),
         emptySymbol: String = "square.grid.2x2", emptyTitle: String = "Nothing here yet",
         emptyMessage: String = "Drop files, PDFs, images or links anywhere in this window to save them.",
         showsDropHint: Bool = true) {
        self.init(title: title, items: items, sorts: sorts, noun: noun, emptySymbol: emptySymbol,
                  emptyTitle: emptyTitle, emptyMessage: emptyMessage, showsDropHint: showsDropHint) { _ in EmptyView() }
    }
}

/// One save in the grid: its picture, or its kind on its collection's colour.
struct MacTile: View {
    let item: Item
    let selected: Bool
    let select: () -> Void
    let open: () -> Void
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.clear
                .aspectRatio(4 / 3, contentMode: .fit)
                .overlay { preview }
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayTitle)
                    .font(.headline)
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                Text(item.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 2)
        }
        .padding(8)
        .background(selected ? Palette.tintSoft : Palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(selected ? Palette.tint : Palette.separator, lineWidth: selected ? 2 : 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onTapGesture(count: 2, perform: open)
        .simultaneousGesture(TapGesture().onEnded(select))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(named: "Open", open)
    }

    @ViewBuilder
    private var preview: some View {
        let masked = item.isMasked(in: settings)
        if !masked, let image = ThumbnailCache.image(for: item) {
            Image(platformImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                (masked ? Palette.card2 : item.hue.soft)
                Image(systemName: masked ? "lock.fill" : item.kind.symbol)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(masked ? Palette.secondary : item.hue.strong)
            }
        }
    }
}
#endif
