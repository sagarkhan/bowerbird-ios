import SwiftUI

// How lists of saved items look: cards or rows, in what order, and in what
// groups. One choice for the whole app, remembered between launches, and
// changed from the menu in the toolbar of any list.

enum BrowseLayout: String, CaseIterable, Identifiable {
    case grid, list
    var id: String { rawValue }
    var label: String { self == .grid ? "Grid" : "List" }
    var symbol: String { self == .grid ? "square.grid.2x2" : "list.bullet" }
}

enum BrowseSort: String, CaseIterable, Identifiable {
    case newest, oldest, nameAZ, nameZA, edited
    var id: String { rawValue }

    var label: String {
        switch self {
        case .newest: "Newest first"
        case .oldest: "Oldest first"
        case .nameAZ: "Name A to Z"
        case .nameZA: "Name Z to A"
        case .edited: "Recently changed"
        }
    }

    var symbol: String {
        switch self {
        case .newest: "arrow.down"
        case .oldest: "arrow.up"
        case .nameAZ: "textformat"
        case .nameZA: "textformat"
        case .edited: "pencil"
        }
    }

    func sorted(_ items: [Item]) -> [Item] {
        switch self {
        case .newest: items.sorted { $0.createdAt > $1.createdAt }
        case .oldest: items.sorted { $0.createdAt < $1.createdAt }
        case .nameAZ: items.sorted { $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending }
        case .nameZA: items.sorted { $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedDescending }
        case .edited: items.sorted { $0.updatedAt > $1.updatedAt }
        }
    }
}

enum BrowseGroup: String, CaseIterable, Identifiable {
    case none, day, month, collection, kind
    var id: String { rawValue }

    var label: String {
        switch self {
        case .none: "No groups"
        case .day: "Day saved"
        case .month: "Month saved"
        case .collection: "Collection"
        case .kind: "Type"
        }
    }

    var symbol: String {
        switch self {
        case .none: "rectangle"
        case .day: "clock"
        case .month: "calendar"
        case .collection: "folder"
        case .kind: "doc.on.doc"
        }
    }
}

/// Which groupings make sense where. Inside one collection, grouping by
/// collection would make one group; in a list of photos, grouping by type
/// would too.
struct BrowseContext {
    var allowsCollectionGroup = true
    var allowsKindGroup = true
    /// Shows each item's collection on its row in list view.
    var showsCollection = true

    static let everything = BrowseContext()
    static let collection = BrowseContext(allowsCollectionGroup: false, showsCollection: false)
    static let kind = BrowseContext(allowsKindGroup: false)

    var groups: [BrowseGroup] {
        BrowseGroup.allCases.filter {
            ($0 != .collection || allowsCollectionGroup) && ($0 != .kind || allowsKindGroup)
        }
    }
}

/// The toolbar menu: select, view, sort and group in one place.
struct BrowseMenu: View {
    var context: BrowseContext = .everything
    /// Starts choosing items to share. Nil leaves Select out of the menu.
    var onSelect: (() -> Void)? = nil
    @AppStorage("browse.view") private var layout: BrowseLayout = .list
    @AppStorage("browse.sort") private var sort: BrowseSort = .newest
    @AppStorage("browse.group") private var group: BrowseGroup = .day

    var body: some View {
        Menu {
            if let onSelect {
                Section {
                    Button("Select", systemImage: "checkmark.circle", action: onSelect)
                }
            }
            Picker("View", selection: $layout) {
                ForEach(BrowseLayout.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
            }
            .pickerStyle(.inline)
            Section("Sort by") {
                Picker("Sort by", selection: $sort) {
                    ForEach(BrowseSort.allCases) { Label($0.label, systemImage: $0.symbol).tag($0) }
                }
                .pickerStyle(.inline)
            }
            Section("Group by") {
                Picker("Group by", selection: $group) {
                    ForEach(context.groups) { Label($0.label, systemImage: $0.symbol).tag($0) }
                }
                .pickerStyle(.inline)
            }
        } label: {
            Label("View options", systemImage: "line.3.horizontal.decrease")
        }
        .accessibilityLabel(onSelect == nil ? "View, sort and group" : "Select, view, sort and group")
    }
}

/// Items laid out with the chosen view, order and groups. Not scrollable
/// itself, so it can sit inside a page with other sections.
struct ItemBrowser: View {
    let items: [Item]
    var context: BrowseContext = .everything
    @AppStorage("browse.view") private var layout: BrowseLayout = .list
    @AppStorage("browse.sort") private var sort: BrowseSort = .newest
    @AppStorage("browse.group") private var group: BrowseGroup = .day
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Set while choosing items to share: taps choose instead of open.
    @Environment(\.itemSelection) private var selection
    @State private var width: CGFloat = 360

    private var columns: Int {
        sizeClass == .compact ? 2 : max(3, Int(width / 230))
    }

    var body: some View {
        // Lazy, so a big vault only builds the sections and rows on screen.
        LazyVStack(alignment: .leading, spacing: 20) {
            ForEach(sections, id: \.title) { section in
                VStack(alignment: .leading, spacing: 8) {
                    if !section.title.isEmpty {
                        HStack {
                            Text(section.title.uppercased())
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Palette.secondary)
                            Spacer()
                            Text("\(section.items.count)")
                                .font(.footnote)
                                .foregroundStyle(Palette.secondary)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                    }
                    if layout == .grid {
                        MasonryLayout(columns: columns, spacing: 10) {
                            ForEach(section.items) { item in
                                open(item) { isSelected in
                                    SaveCard(item: item)
                                        .overlay(alignment: .topTrailing) {
                                            if selection != nil {
                                                SelectionMark(isSelected: isSelected)
                                                    .background(Circle().fill(.white).padding(2))
                                                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                                                    .padding(8)
                                            }
                                        }
                                        .opacity(selection != nil && !isSelected ? 0.85 : 1)
                                }
                            }
                        }
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(section.items) { item in
                                open(item) { isSelected in
                                    HStack(spacing: 12) {
                                        if selection != nil { SelectionMark(isSelected: isSelected) }
                                        ItemRow(item: item, showsCollection: context.showsCollection && activeGroup != .collection)
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 6)
                                    .contentShape(Rectangle())
                                }
                                if item.id != section.items.last?.id {
                                    Divider().padding(.leading, 78)
                                }
                            }
                        }
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    /// Opens the item, or while choosing, adds it to or takes it from the
    /// choice.
    @ViewBuilder
    private func open(_ item: Item, @ViewBuilder label: (Bool) -> some View) -> some View {
        if let selection {
            let id = item.persistentModelID
            let isSelected = selection.wrappedValue.contains(id)
            Button {
                if isSelected { selection.wrappedValue.remove(id) } else { selection.wrappedValue.insert(id) }
            } label: {
                label(isSelected)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        } else {
            NavigationLink(value: item) { label(false) }
                .buttonStyle(.plain)
        }
    }

    /// The group in effect here: one this list can't use counts as none.
    private var activeGroup: BrowseGroup {
        context.groups.contains(group) ? group : .none
    }

    private var sections: [(title: String, items: [Item])] {
        let ordered = sort.sorted(items)
        switch activeGroup {
        case .none:
            return [("", ordered)]
        case .day:
            return grouped(ordered) { Self.dayTitle($0.createdAt) }
        case .month:
            return grouped(ordered) { $0.createdAt.formatted(.dateTime.month(.wide).year()) }
        case .collection:
            return grouped(ordered) { $0.collection?.name ?? "No collection" }
        case .kind:
            return grouped(ordered) { $0.kind.pluralLabel }
        }
    }

    /// Today, Yesterday, This week or Earlier.
    private static func dayTitle(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if date > Date().addingTimeInterval(-7 * 86_400) { return "This week" }
        return "Earlier"
    }

    /// Groups in the order their first item appears, so the sort decides
    /// which group comes first too.
    private func grouped(_ items: [Item], by key: (Item) -> String) -> [(title: String, items: [Item])] {
        var order: [String] = []
        var buckets: [String: [Item]] = [:]
        for item in items {
            let k = key(item)
            if buckets[k] == nil { order.append(k) }
            buckets[k, default: []].append(item)
        }
        return order.map { ($0, buckets[$0] ?? []) }
    }
}
