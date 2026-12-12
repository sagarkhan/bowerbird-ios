import SwiftData
import SwiftUI

/// Ask first: Home opens on the question field, then what's coming up, pinned
/// items, collections and recent saves grouped by day.
///
/// Narrow screens (iPhone, folded Duo) stack it all in one column with a
/// two-column pinboard of saves. Wide screens (unfolded Duo, iPad) keep Ask,
/// dates and collections in a sidebar that can be hidden, and show saves or
/// the chosen collection on the right.
struct HomeView: View {
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(AppSettings.self) private var settings
    @State private var editingProfile = false
    /// Choosing recent saves to share.
    @State private var selecting = false
    @State private var selected = Set<PersistentIdentifier>()
    @Query(sort: \VaultCollection.sortIndex) private var collections: [VaultCollection]
    @State private var openCollection: VaultCollection?
    @State private var detailPath = NavigationPath()
    @SceneStorage("home.sidebarHidden") private var sidebarHidden = false
    /// The sidebar floats over the saves instead of sitting beside them
    /// (an unfolded Duo held upright), so choosing something there should
    /// put it away. An iPad has room for both even upright.
    private var sidebarFloats: Bool { splitUpright && detailFillsSplit }
    @State private var splitUpright = false
    @State private var splitWidth: CGFloat = 0
    @State private var detailWidth: CGFloat = 0
    /// The saves take the whole width: the sidebar is over them or hidden.
    private var detailFillsSplit: Bool { splitWidth > 0 && detailWidth >= splitWidth - 1 }
    /// The floating sidebar was put away. Kept apart from `sidebarHidden` so
    /// turning the device back to landscape brings the sidebar back.
    @State private var floatingSidebarClosed = false
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Collection badge size, growing with text.
    @ScaledMetric(relativeTo: .subheadline) private var badge: CGFloat = 34
    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]
    @Query(filter: #Predicate<Reminder> { $0.isConfirmed && !$0.isDone }, sort: \Reminder.dueDate)
    private var upcoming: [Reminder]

    /// Questions about things actually saved here.
    private var examples: [String] { AskSuggestions.questions(from: items, limit: 4) }

    private var inboxCount: Int { items.filter(\.isInInbox).count }

    var body: some View {
        if sizeClass == .regular, !items.isEmpty {
            splitLayout
        } else {
            NavigationStack {
                Group {
                    if items.isEmpty {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 22) {
                                askField
                                firstRun
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 24)
                            // Room between the greeting bar and the Ask field.
                            .padding(.top, 12)
                            .frame(maxWidth: 720)
                            .frame(maxWidth: .infinity)
                        }
                    } else {
                        compactLayout
                            .selectAndShare(recent(12), selecting: $selecting, selected: $selected)
                    }
                }
                .background(Palette.ground)
                // The greeting stands in for the title; "Home" is what back
                // buttons on pushed screens say.
                .navigationTitle("Home")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(removing: .title)
                .toolbar { if !selecting { sidebarHeader } }
                .toolbar { homeToolbar }
                .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
                .navigationDestination(for: VaultCollection.self) { CollectionDetailView(collection: $0) }
            }
            .sheet(isPresented: $editingProfile) { ProfileEditor() }
        }
    }

    @ToolbarContentBuilder
    private var homeToolbar: some ToolbarContent {
        // While choosing saves, Select All, Share and Done take the bar.
        if !selecting {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { SettingsView() } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
            ToolbarItem(placement: .topBarTrailing) { CaptureButton() }
            // Recent saves only: an open collection adds its own menu.
            if shownCollection == nil && !kept.isEmpty {
                ToolbarItem(placement: .topBarTrailing) { BrowseMenu { selecting = true } }
            }
        }
    }

    /// The saves under "Recently saved".
    private func recent(_ limit: Int) -> [Item] { Array(kept.prefix(limit)) }

    private var compactLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                askField
                if inboxCount > 0 { inboxBanner }
                if !upcoming.isEmpty { comingUp }
                if !pinned.isEmpty { pinnedRow }
                if !filledCollections.isEmpty { collectionsRow }
                recentlySaved(limit: 12)
                privacyFooter
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            // Room between the greeting bar and the Ask field.
            .padding(.top, 12)
        }
    }

    /// A quiet reminder of where everything lives. Says iCloud only when
    /// sync is on, so it never claims more than is true.
    private var privacyFooter: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.shield.fill")
                .foregroundStyle(Palette.tint)
            Text(settings.syncsWithICloud
                 ? "Stored securely on this device and read here by on-device AI. Nothing is sent to us; sync uses only your own iCloud."
                 : "Stored securely on this device and read here by on-device AI. No personal data leaves your device.")
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(Palette.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }

    // MARK: Wide screens

    /// Ask, dates and collections in a sidebar that can be hidden; saves or
    /// the chosen collection on the right, with their own navigation.
    private var splitLayout: some View {
        NavigationSplitView(columnVisibility: sidebarVisibility) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    askField(suggestions: false)
                    if inboxCount > 0 { inboxBanner }
                    if !upcoming.isEmpty { comingUp }
                    collectionsList
                    privacyFooter
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                // Room between the greeting bar and the Ask field.
                .padding(.top, 12)
            }
            .scrollIndicators(.hidden)
            .background(Palette.ground)
            .overlay(alignment: .trailing) {
                Rectangle().fill(Palette.rule).frame(width: 1).ignoresSafeArea()
            }
            .navigationTitle("Bowerbird")
            .navigationBarTitleDisplayMode(.inline)
            // Let the linen and the pane rule show behind the greeting; some
            // wide layouts (the unfolded Duo) otherwise draw a white bar.
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbar(removing: .title)
            .toolbar { sidebarHeader }
            .sheet(isPresented: $editingProfile) { ProfileEditor() }
            .navigationSplitViewColumnWidth(min: 290, ideal: 330, max: 400)
        } detail: {
            NavigationStack(path: $detailPath) {
                detailRoot
                    .toolbar { homeToolbar }
                    .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
                    .navigationDestination(for: VaultCollection.self) { CollectionDetailView(collection: $0) }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { detailWidth = $0 }
        }
        .navigationSplitViewStyle(.balanced)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            splitWidth = size.width
            splitUpright = size.width < size.height
            // Landscape always has room for the sidebar beside the saves.
            if !splitUpright { floatingSidebarClosed = false }
        }
    }

    /// The person's picture and a greeting, top left on Home in every
    /// layout, without a button background. Tapping it edits the profile.
    @ToolbarContentBuilder
    private var sidebarHeader: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarLeading) { profileHeader }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { profileHeader }
        }
    }

    private var profileHeader: some View {
        Button { editingProfile = true } label: {
            HStack(spacing: 10) {
                ProfileAvatar(name: settings.profileName, photo: settings.profilePhoto, size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(Greeting.now()),")
                        .font(.caption)
                        .foregroundStyle(Palette.secondary)
                    Text(Greeting.firstName(settings.profileName))
                        .font(.headline)
                        .foregroundStyle(Palette.text)
                        .lineLimit(1)
                }
            }
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(Greeting.now()), \(Greeting.firstName(settings.profileName))")
        .accessibilityHint("Edit your name and photo")
        .accessibilityAddTraits(.isHeader)
    }

    /// Kept per window, so a hidden sidebar stays hidden. A floating
    /// sidebar that was put away comes back only when asked for.
    private var sidebarVisibility: Binding<NavigationSplitViewVisibility> {
        Binding {
            sidebarHidden || (sidebarFloats && floatingSidebarClosed) ? .detailOnly : .all
        } set: { visibility in
            let hidden = visibility == .detailOnly
            if sidebarFloats {
                floatingSidebarClosed = hidden
                if !hidden { sidebarHidden = false }
            } else {
                sidebarHidden = hidden
            }
        }
    }

    /// Puts a floating sidebar away once something in it is chosen, so what
    /// was chosen is in view. A sidebar beside the saves stays.
    private func closeFloatingSidebar() {
        if sidebarFloats {
            withAnimation { floatingSidebarClosed = true }
        }
    }

    /// The open collection, unless it has since been deleted.
    private var shownCollection: VaultCollection? {
        guard let openCollection, !openCollection.isDeleted, openCollection.modelContext != nil else { return nil }
        return openCollection
    }

    @ViewBuilder
    private var detailRoot: some View {
        if let collection = shownCollection {
            CollectionBoard(collection: collection)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if !pinned.isEmpty { pinnedRow }
                    recentlySaved(limit: 18)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                // Room below the toolbar, level with the sidebar.
                .padding(.top, 12)
            }
            .readableWidth()
            .background(Palette.ground)
            .navigationTitle(selecting ? selectionTitle(selected) : "")
            .navigationBarTitleDisplayMode(.inline)
            .selectAndShare(recent(18), selecting: $selecting, selected: $selected)
        }
    }

    private func show(_ collection: VaultCollection?) {
        openCollection = collection
        detailPath = NavigationPath()
        selecting = false
        selected = []
        closeFloatingSidebar()
    }

    private var askField: some View { askField(suggestions: true) }

    /// The question field, with tappable example questions under it on
    /// narrow screens. The sidebar is too narrow for them, so it leaves them out.
    private func askField(suggestions: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { router.ask("") } label: {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Palette.tint)
                    Text("Ask your vault").foregroundStyle(Palette.secondary)
                    Spacer()
                }
                .font(.body)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens search")

            if suggestions {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(examples, id: \.self) { question in
                            Button { router.ask(question) } label: { Chip(text: question) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                .edgeToEdge()
            }
        }
    }

    private var inboxBanner: some View {
        Button { router.tab = .inbox } label: {
            HStack(spacing: 12) {
                // Decorative; dropped at accessibility sizes to give the words room.
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "tray.full").font(.title3).foregroundStyle(Palette.tintSoftText)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(inboxCount == 1 ? "1 new save to check" : "\(inboxCount) new saves to check").font(.headline)
                    Text("Confirm titles, dates and collections").font(.subheadline).foregroundStyle(Palette.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Palette.secondary)
            }
            .card(fill: Palette.tintSoft)
        }
        .buttonStyle(.plain)
    }

    private var comingUp: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Coming up")
            VStack(spacing: 0) {
                ForEach(upcoming.prefix(3)) { reminder in
                    if let item = reminder.item, isSplit {
                        Button {
                            detailPath.append(item)
                            closeFloatingSidebar()
                        } label: { ReminderLine(reminder: reminder) }
                            .buttonStyle(.plain)
                    } else if let item = reminder.item {
                        NavigationLink(value: item) { ReminderLine(reminder: reminder) }
                            .buttonStyle(.plain)
                    } else {
                        ReminderLine(reminder: reminder)
                    }
                    if reminder.id != upcoming.prefix(3).last?.id { Divider() }
                }
            }
            .card(padding: 14)
        }
    }

    private var isSplit: Bool { sizeClass == .regular && !items.isEmpty }

    private var kept: [Item] { items.filter { !$0.isInInbox } }
    private var pinned: [Item] { kept.filter(\.isPinned) }
    private var filledCollections: [VaultCollection] { collections.filter { $0.count > 0 } }

    private var pinnedRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Pinned")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(pinned) { item in
                        NavigationLink(value: item) { PinnedTile(item: item) }.buttonStyle(.plain)
                    }
                }
            }
            .edgeToEdge()
        }
    }

    private func collectionTile(_ collection: VaultCollection) -> some View {
        // Badge beside the name normally; above it at accessibility sizes so
        // the name keeps the full width.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Image(systemName: collection.glyph)
                .font(.system(size: badge * 0.44, weight: .semibold))
                .foregroundStyle(collection.hue.strong)
                .frame(width: badge, height: badge)
                .background(collection.hue.soft, in: RoundedRectangle(cornerRadius: badge * 0.29, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(collection.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.text).lineLimit(1, accessibility: nil)
                Text(collection.count == 1 ? "1 item" : "\(collection.count) items")
                    .font(.caption).foregroundStyle(Palette.secondary)
            }
        }
    }

    /// A row of collection shortcuts, like Photos' pinned collections.
    private var collectionsRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Collections")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(filledCollections) { collection in
                        NavigationLink(value: collection) {
                            collectionTile(collection)
                                .padding(.leading, 10)
                                .padding(.trailing, 16)
                                .frame(minWidth: 140, minHeight: 58, alignment: .leading)
                                .background(Palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .edgeToEdge()
        }
    }

    /// Collections as a list in the sidebar. Choosing one shows it on the
    /// right; "Recent saves" goes back.
    private var collectionsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Collections")
            VStack(spacing: 2) {
                sidebarRow(selected: shownCollection == nil) { show(nil) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "clock")
                            .font(.system(size: badge * 0.44, weight: .semibold))
                            .foregroundStyle(Palette.tint)
                            .frame(width: badge, height: badge)
                            .background(Palette.tintSoft, in: RoundedRectangle(cornerRadius: badge * 0.29, style: .continuous))
                            .accessibilityHidden(true)
                        Text("Recent saves").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.text)
                    }
                }
                ForEach(filledCollections) { collection in
                    sidebarRow(selected: shownCollection?.id == collection.id) { show(collection) } label: {
                        collectionTile(collection)
                    }
                }
            }
            .card(padding: 6)
        }
    }

    private func sidebarRow(selected: Bool, action: @escaping () -> Void,
                            @ViewBuilder label: () -> some View) -> some View {
        Button(action: action) {
            HStack {
                label()
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(selected ? Palette.tintSoft : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The latest saves, shown with the view, sort and groups chosen in
    /// the toolbar menu (by day unless changed).
    private func recentlySaved(limit: Int) -> some View {
        let recent = recent(limit)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Recently saved").font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                Spacer()
                if selecting {
                    // How many are chosen, next to what they're chosen from.
                    Text(selectionTitle(selected))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.secondary)
                } else if kept.count > recent.count {
                    Button("See all") { router.tab = .library }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.tint)
                }
            }
            ItemBrowser(items: recent)
        }
    }

    private var firstRun: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Save your first thing").font(.title2.weight(.bold))
            Text("Share from any app with the Share button, or add something here. Bowerbird reads it on this device, so you can find it later by asking.")
                .foregroundStyle(Palette.secondary)
            CaptureButton(style: .prominent)
            VStack(alignment: .leading, spacing: 12) {
                tip("square.and.arrow.up", "Share from Photos, Safari, YouTube, Instagram or Files")
                tip("doc.viewfinder", "Scan receipts, warranties and letters")
                tip("bell", "Dates you save become reminders you confirm")
            }
            .card()
        }
    }

    private func tip(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).font(.subheadline)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Palette.tint)
        }
    }
}

/// A collection's saves as a pinboard, for the right side of the wide Home.
private struct CollectionBoard: View {
    @Bindable var collection: VaultCollection
    @State private var editing = false
    @State private var selecting = false
    @State private var selected = Set<PersistentIdentifier>()

    private var items: [Item] { collection.items ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    CollectionBadge(hue: collection.hue, glyph: collection.glyph)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(collection.name).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                        Text(countLine)
                            .font(.subheadline).foregroundStyle(Palette.secondary)
                    }
                }
                ItemBrowser(items: items, context: .collection)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            // Room below the toolbar, level with the sidebar.
            .padding(.top, 12)
        }
        .readableWidth()
        .background(Palette.ground)
        .overlay {
            if items.isEmpty {
                EmptyStateView(symbol: collection.glyph, title: "Nothing here yet",
                               message: "Choose this collection on any item, or accept a suggestion in the Inbox.")
            }
        }
        .navigationTitle(collection.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !selecting {
                ToolbarItem(placement: .topBarLeading) { Button("Edit") { editing = true } }
                ToolbarItem(placement: .topBarTrailing) {
                    BrowseMenu(context: .collection, onSelect: items.isEmpty ? nil : { selecting = true })
                }
            }
            // The name is already the heading; keep it only for the back button.
            ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) }
        }
        .selectAndShare(items, selecting: $selecting, selected: $selected)
        .sheet(isPresented: $editing) { CollectionEditor(collection: collection) }
        .onChange(of: collection.id) { _, _ in
            // Another collection was chosen in the sidebar.
            selecting = false
            selected = []
        }
    }

    /// How many items, or while choosing, how many are chosen.
    private var countLine: String {
        if selecting { return selected.isEmpty ? "Select items to share" : "\(selected.count) selected" }
        return items.count == 1 ? "1 item" : "\(items.count) items"
    }
}

struct ReminderLine: View {
    let reminder: Reminder
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var badge: CGFloat = 32

    var body: some View {
        // The relative date sits beside the title when the whole title fits
        // there. In a narrow column (sidebar, Duo cover screen) or at
        // accessibility sizes it moves under the title, so the name is never
        // cut short to make room for it.
        Group {
            if typeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    beside
                    stacked
                }
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var beside: some View {
        HStack(alignment: .center, spacing: 12) {
            bell
            VStack(alignment: .leading, spacing: 2) {
                title.fixedSize()
                detail
            }
            Spacer(minLength: 0)
            when.fixedSize()
        }
    }

    private var stacked: some View {
        HStack(alignment: .top, spacing: 12) {
            bell
            VStack(alignment: .leading, spacing: 2) {
                title.lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                detail
                when
            }
            Spacer(minLength: 0)
        }
    }

    private var bell: some View {
        Image(systemName: "bell.fill")
            .font(.system(size: badge * 0.5))
            .foregroundStyle(Palette.time)
            .frame(width: badge, height: badge)
            .background(Palette.timeSoft, in: RoundedRectangle(cornerRadius: badge * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }

    private var title: some View {
        Text(reminder.item?.displayTitle ?? reminder.title).font(.headline)
    }

    @ViewBuilder
    private var detail: some View {
        if let line = reminder.eventLine {
            Text(line).font(.subheadline).foregroundStyle(Palette.secondary)
        }
    }

    private var when: some View {
        Text(reminder.relativeWhen)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.time)
    }
}

#Preview {
    HomeView()
        .modelContainer(SampleData.previewContainer)
        .environment(Router())
        .environment(Processor())
}
