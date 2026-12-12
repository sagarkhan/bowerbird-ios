import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \VaultCollection.sortIndex) private var collections: [VaultCollection]
    @Query(filter: #Predicate<Item> { !$0.isInInbox }, sort: \Item.createdAt, order: .reverse) private var items: [Item]
    @State private var editing: VaultCollection?
    @State private var creating = false
    @State private var selecting = false
    @State private var selected = Set<PersistentIdentifier>()

    /// Two across on a phone, more as the screen widens (iPad, unfolded Duo).
    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    kinds
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle("Collections")
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(collections) { collection in
                                NavigationLink(value: collection) { CollectionCard(collection: collection) }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button("Edit", systemImage: "pencil") { editing = collection }
                                        Button("Delete collection", systemImage: "trash", role: .destructive) {
                                            context.delete(collection)
                                        }
                                    }
                            }
                            Button { creating = true } label: {
                                // Sized by a hidden copy of a collection card's
                                // layout, so it matches its neighbours' height
                                // at every text size.
                                VStack(alignment: .leading, spacing: 10) {
                                    CollectionBadge(hue: .amber, glyph: "plus")
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("New").font(.headline)
                                        Text("0 items").font(.subheadline)
                                    }
                                }
                                .hidden()
                                .padding(14)
                                .frame(maxWidth: .infinity)
                                .overlay {
                                    Label("New collection", systemImage: "plus")
                                        .font(.subheadline.weight(.semibold))
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 8)
                                }
                                .background(RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Palette.separator, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle("Everything", trailing: "\(items.count)")
                            ItemBrowser(items: items)
                        }
                    }
                }
                .padding(16)
            }
            .readableWidth(ColumnWidth.wide, titleScreen: true, forceInline: selecting)
            .background(Palette.ground)
            .navigationTitle(selecting ? selectionTitle(selected) : "Library")
            .toolbar {
                if !selecting {
                    ToolbarItem(placement: .topBarTrailing) {
                        BrowseMenu(onSelect: items.isEmpty ? nil : { selecting = true })
                    }
                    ToolbarItem(placement: .topBarTrailing) { CaptureButton() }
                }
            }
            .selectAndShare(items, selecting: $selecting, selected: $selected)
            .navigationDestination(for: VaultCollection.self) { CollectionDetailView(collection: $0) }
            .navigationDestination(for: ItemKind.self) { KindListView(kind: $0) }
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
            .sheet(item: $editing) { CollectionEditor(collection: $0) }
            .sheet(isPresented: $creating) { CollectionEditor(collection: nil) }
        }
    }

    private var kinds: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ItemKind.allCases) { kind in
                    let count = items.filter { $0.kind == kind }.count
                    if count > 0 {
                        NavigationLink(value: kind) {
                            Chip(text: "\(kind.pluralLabel) \(count)", symbol: kind.symbol)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .edgeToEdge()
    }
}

struct CollectionCard: View {
    let collection: VaultCollection

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CollectionBadge(hue: collection.hue, glyph: collection.glyph)
            VStack(alignment: .leading, spacing: 2) {
                Text(collection.name).font(.headline).foregroundStyle(Palette.text).lineLimit(1, accessibility: nil)
                Text(collection.count == 1 ? "1 item" : "\(collection.count) items")
                    .font(.subheadline).foregroundStyle(Palette.secondary)
            }
        }
        .card(padding: 14, radius: 20)
        .accessibilityElement(children: .combine)
    }
}

struct CollectionDetailView: View {
    @Bindable var collection: VaultCollection
    @State private var editing = false
    @State private var selecting = false
    @State private var selected = Set<PersistentIdentifier>()

    private var items: [Item] { collection.items ?? [] }

    var body: some View {
        ScrollView {
            ItemBrowser(items: items, context: .collection)
                .padding(16)
        }
        .readableWidth(ColumnWidth.wide, titleScreen: true, forceInline: selecting)
        .background(Palette.ground)
        .overlay {
            if items.isEmpty {
                EmptyStateView(symbol: collection.glyph, title: "Nothing here yet",
                               message: "Choose this collection on any item, or accept a suggestion in the Inbox.")
            }
        }
        .navigationTitle(selecting ? selectionTitle(selected) : collection.name)
        .navigationBarBackButtonHidden(selecting)
        .toolbar {
            if !selecting {
                ToolbarItem(placement: .topBarTrailing) {
                    BrowseMenu(context: .collection, onSelect: items.isEmpty ? nil : { selecting = true })
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Edit") { editing = true } }
            }
        }
        .selectAndShare(items, selecting: $selecting, selected: $selected)
        .sheet(isPresented: $editing) { CollectionEditor(collection: collection) }
    }
}

struct KindListView: View {
    let kind: ItemKind
    @Query(filter: #Predicate<Item> { !$0.isInInbox }, sort: \Item.createdAt, order: .reverse) private var all: [Item]
    @State private var selecting = false
    @State private var selected = Set<PersistentIdentifier>()

    private var items: [Item] { all.filter { $0.kind == kind } }

    var body: some View {
        ScrollView {
            ItemBrowser(items: items, context: .kind)
                .padding(16)
        }
        .readableWidth(ColumnWidth.wide, titleScreen: true, forceInline: selecting)
        .background(Palette.ground)
        .navigationTitle(selecting ? selectionTitle(selected) : kind.pluralLabel)
        .navigationBarBackButtonHidden(selecting)
        .toolbar {
            if !selecting {
                ToolbarItem(placement: .topBarTrailing) {
                    BrowseMenu(context: .kind, onSelect: items.isEmpty ? nil : { selecting = true })
                }
            }
        }
        .selectAndShare(items, selecting: $selecting, selected: $selected)
    }
}

struct CollectionEditor: View {
    let collection: VaultCollection?
    /// Called with the collection a new one was saved as, so the caller can
    /// file an item in it.
    var onCreate: ((VaultCollection) -> Void)? = nil
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var all: [VaultCollection]
    @State private var name = ""
    @State private var hue = CollectionHue.green
    @State private var glyph = "tag"
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        CollectionBadge(hue: hue, glyph: glyph, size: 44)
                        TextField("Name", text: $name)
                            .font(.title3.weight(.semibold))
                            .focused($nameFocused)
                            .submitLabel(.done)
                            .onSubmit { if !name.trimmingCharacters(in: .whitespaces).isEmpty { save() } }
                    }
                }
                Section("Color") {
                    // Two even rows of four, each swatch a 44pt target.
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 4) {
                        ForEach(CollectionHue.allCases) { option in
                            Button { hue = option } label: {
                                Circle()
                                    .fill(option.strong)
                                    .frame(width: 30, height: 30)
                                    .overlay(Circle().strokeBorder(Palette.text, lineWidth: hue == option ? 2.5 : 0).padding(-4))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.rawValue.capitalized)
                            .accessibilityAddTraits(hue == option ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section("Symbol") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                        ForEach(CollectionGlyph.all, id: \.self) { option in
                            Button { glyph = option } label: {
                                Image(systemName: option)
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(glyph == option ? hue.strong : Palette.secondary)
                                    .background(glyph == option ? hue.soft : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(CollectionGlyph.name(option))
                            .accessibilityAddTraits(glyph == option ? .isSelected : [])
                        }
                    }
                }
            }
            .navigationTitle(collection == nil ? "New collection" : "Edit collection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let collection {
                    name = collection.name
                    hue = collection.hue
                    glyph = collection.glyph
                } else {
                    hue = CollectionHue.allCases[all.count % CollectionHue.allCases.count]
                    nameFocused = true
                }
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let collection {
            collection.name = trimmed
            collection.hue = hue
            collection.glyph = glyph
        } else if let existing = all.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            // Same name as one that exists: use that rather than make a twin.
            onCreate?(existing)
        } else {
            let created = VaultCollection(name: trimmed, hue: hue, glyph: glyph, sortIndex: all.count)
            context.insert(created)
            onCreate?(created)
        }
        try? context.save()
        dismiss()
    }
}
