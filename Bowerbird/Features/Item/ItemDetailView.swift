import QuickLook
import SwiftData
import SwiftUI

struct ItemDetailView: View {
    @Bindable var item: Item
    /// Opened from the Inbox: shows "Keep" at the bottom.
    var reviewing = false

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Query(sort: \VaultCollection.sortIndex) private var collections: [VaultCollection]

    @State private var unlocked = false
    @State private var previewURL: URL?
    @State private var showText = false
    @State private var confirmDelete = false
    @State private var creatingCollection = false

    private var isHidden: Bool { item.isSensitive && settings.hideSensitive && !unlocked }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isHidden {
                    lockedCard
                } else {
                    ItemPreview(item: item) { previewURL = $0 }
                    titleBlock
                    suggestions
                    remindersBlock
                    noteBlock
                    if !item.extractedText.isEmpty || !item.summary.isEmpty { readBlock }
                    detailsBlock
                }
            }
            .padding(16)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.ground)
        .inlineNavigationTitle()
        .toolbar { toolbar }
        .safeAreaInset(edge: .bottom) {
            if reviewing && item.isInInbox {
                Button("Keep") {
                    item.isInInbox = false
                    try? context.save()
                    dismiss()
                }
                .buttonStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.bar)
            }
        }
        .quickLookPreview($previewURL)
        .confirmationDialog("Delete this item?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: delete)
        } message: {
            Text(settings.syncsWithICloud
                 ? "It's removed from every device that syncs with your iCloud."
                 : "It's removed from this device. This can't be undone.")
        }
        .onDisappear { try? context.save() }
    }

    // MARK: Blocks

    private var lockedCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(Palette.secondary)
            Text(item.displayTitle).font(.title3.weight(.bold))
            Text("Hidden behind \(AppLock.biometryName)").foregroundStyle(Palette.secondary)
            Button("Unlock to view") {
                Task { unlocked = await AppLock.authenticate(reason: "View \(item.displayTitle)") }
            }
            .buttonStyle(.primary)
            .frame(maxWidth: 260)
        }
        .padding(.vertical, 40)
        .card()
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField("Title", text: $item.title, axis: .vertical)
                .font(.title2.weight(.bold))
                .onSubmit { item.touch() }
            Text(item.subtitle).font(.subheadline).foregroundStyle(Palette.secondary)
            if !item.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(item.tags, id: \.self) { Chip(text: "#" + $0, fill: Palette.card2) }
                    }
                }
                .padding(.top, 6)
            }
        }
    }

    @ViewBuilder
    private var suggestions: some View {
        if item.collection == nil, !item.suggestedCollection.isEmpty {
            HStack(spacing: 12) {
                Image(systemName: "sparkles").foregroundStyle(Palette.ai)
                Text("Looks like it belongs in **\(item.suggestedCollection)**").font(.subheadline)
                Spacer()
                Button("Add") {
                    item.collection = VaultCollection.findOrCreate(named: item.suggestedCollection, in: context)
                    item.suggestedCollection = ""
                }
                .buttonStyle(.secondary)
            }
            .card(padding: 14, fill: Palette.aiSoft)
        }
        HStack {
            Label("Collection", systemImage: "square.grid.2x2").foregroundStyle(Palette.secondary)
            Spacer()
            Menu {
                Button("None") { item.collection = nil }
                ForEach(collections) { collection in
                    Button(collection.name, systemImage: collection.glyph) { item.collection = collection }
                }
                Divider()
                Button("New collection…", systemImage: "plus") { creatingCollection = true }
                ForEach(CollectionPreset.all.filter { preset in !collections.contains { $0.name == preset.name } }, id: \.name) { preset in
                    Button("New: \(preset.name)", systemImage: preset.glyph) {
                        item.collection = VaultCollection.findOrCreate(named: preset.name, in: context)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    if let collection = item.collection {
                        CollectionBadge(hue: collection.hue, glyph: collection.glyph, size: 24)
                        Text(collection.name)
                    } else {
                        Text("Choose")
                    }
                    Image(systemName: "chevron.up.chevron.down").font(.caption)
                }
                .font(.subheadline.weight(.semibold))
            }
        }
        .card(padding: 14)
        .sheet(isPresented: $creatingCollection) {
            CollectionEditor(collection: nil) { created in
                item.collection = created
                item.suggestedCollection = ""
            }
        }
    }

    @ViewBuilder
    private var remindersBlock: some View {
        ForEach(item.suggestedReminders) { reminder in
            VStack(alignment: .leading, spacing: 10) {
                Label {
                    Text("**Suggested reminder:** \(reminder.eventLabel) \(reminder.eventDate?.formatted(date: .abbreviated, time: .omitted) ?? ""). Remind you \(reminder.dueDate.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))?")
                        .font(.subheadline)
                } icon: {
                    Image(systemName: "bell.badge").foregroundStyle(Palette.time)
                }
                HStack {
                    Button("Set reminder") { confirm(reminder) }.buttonStyle(.secondary)
                    Button("Not now") { reminder.isDismissed = true }.font(.subheadline).foregroundStyle(Palette.secondary)
                }
            }
            .card(padding: 14, fill: Palette.timeSoft)
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Palette.timeBorder))
        }
        ForEach(item.activeReminders) { reminder in
            HStack {
                Label(reminder.dueDate.formatted(date: .abbreviated, time: .shortened), systemImage: "bell.fill")
                    .foregroundStyle(Palette.time)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button("Remove", role: .destructive) {
                    ReminderScheduler.cancel(reminder)
                    context.delete(reminder)
                }
                .font(.subheadline)
            }
            .card(padding: 14)
        }
    }

    private var noteBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.kind == .note ? "Note" : "Your note").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.secondary)
            TextField("Add a note: where it's kept, why it matters", text: $item.note, axis: .vertical)
                .lineLimit(2...20)
        }
        .card(padding: 14)
    }

    private var readBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Text read on this device").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ai)
                Spacer()
                OnDeviceBadge()
            }
            if !item.summary.isEmpty {
                Text(item.summary).font(.subheadline.weight(.medium))
            }
            if !item.extractedText.isEmpty {
                Text(item.extractedText)
                    .font(.footnote)
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(showText ? nil : 5)
                    .textSelection(.enabled)
                Button(showText ? "Show less" : "Show all") { withAnimation { showText.toggle() } }
                    .font(.footnote.weight(.semibold))
            }
        }
        .card(padding: 14)
    }

    private var detailsBlock: some View {
        VStack(spacing: 0) {
            Toggle(isOn: $item.isSensitive) {
                Label("Hide behind \(AppLock.biometryName)", systemImage: "lock")
            }
            .padding(.vertical, 10)
            .onChange(of: item.isSensitive) { _, _ in Spotlight.index(item) }
            Divider()
            Toggle(isOn: $item.isPinned) { Label("Pin to top", systemImage: "pin") }
                .padding(.vertical, 10)
            Divider()
            LabeledContent("Saved", value: item.createdAt.formatted(date: .long, time: .shortened))
                .padding(.vertical, 10)
            if let size = item.sortedAttachments.first?.byteCount, size > 0 {
                Divider()
                LabeledContent("Size", value: ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
                    .padding(.vertical, 10)
            }
        }
        .font(.subheadline)
        .card(padding: 14)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .barTrailing) {
            if !isHidden { shareButton }
            Menu {
                if let url = item.url {
                    Link(destination: url) { Label("Open link", systemImage: "safari") }
                }
                if item.isInInbox {
                    Button("Keep", systemImage: "checkmark") { item.isInInbox = false }
                } else {
                    Button("Move to Inbox", systemImage: "tray") { item.isInInbox = true }
                }
                Button("Delete", systemImage: "trash", role: .destructive) { confirmDelete = true }
            } label: {
                Label("More", systemImage: "ellipsis")
            }
        }
    }

    @ViewBuilder
    private var shareButton: some View {
        if let url = item.url {
            ShareLink(item: url)
        } else if let file = item.sortedAttachments.first?.temporaryFileURL() {
            ShareLink(item: file)
        } else {
            ShareLink(item: [item.displayTitle, item.note].filter { !$0.isEmpty }.joined(separator: "\n\n"))
        }
    }

    // MARK: Actions

    private func confirm(_ reminder: Reminder) {
        reminder.isConfirmed = true
        try? context.save()
        Task {
            if await ReminderScheduler.requestAccess() { ReminderScheduler.schedule(reminder) }
        }
    }

    private func delete() {
        Spotlight.remove(id: item.id.uuidString)
        (item.reminders ?? []).forEach(ReminderScheduler.cancel)
        context.delete(item)
        try? context.save()
        dismiss()
    }
}

/// The big preview at the top: photo, page, link card, note or file.
struct ItemPreview: View {
    let item: Item
    var open: (URL) -> Void

    var body: some View {
        switch item.kind {
        case .note:
            EmptyView()
        case .link:
            linkCard
        default:
            if item.thumbnailData == nil && item.kind != .video && item.kind != .audio {
                fileCard
            } else {
                mediaPreview
            }
        }
    }

    /// A file with nothing to show (a document not yet rendered, a PDF
    /// without a page image, any other file): a compact row to open it,
    /// instead of a tall empty panel that pushes the title down the screen.
    @ViewBuilder
    private var fileCard: some View {
        let files = item.sortedAttachments
        if let first = files.first {
            Button {
                if let url = first.temporaryFileURL() { open(url) }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: item.kind.symbol)
                        .font(.title2)
                        .foregroundStyle(Palette.secondary)
                        .frame(width: 56, height: 56)
                        .background(Palette.card2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(first.filename.isEmpty ? "Open \(item.kind.label.lowercased())" : first.filename)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.text)
                            .lineLimit(2, accessibility: nil)
                        Text(fileLine(files))
                            .font(.footnote)
                            .foregroundStyle(Palette.secondary)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "arrow.up.forward.square")
                        .foregroundStyle(Palette.tint)
                        .accessibilityHidden(true)
                }
                .padding(12)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the \(item.kind.label.lowercased())")
        }
    }

    private func fileLine(_ files: [Attachment]) -> String {
        let size = ByteCountFormatter.string(fromByteCount: Int64(files.reduce(0) { $0 + $1.byteCount }), countStyle: .file)
        return files.count > 1 ? "\(files.count) files, \(size)" : size
    }

    @ViewBuilder
    private var mediaPreview: some View {
        Button {
            if let url = item.sortedAttachments.first?.temporaryFileURL() { open(url) }
        } label: {
            ZStack {
                Palette.card2
                if let data = item.thumbnailData, let image = PlatformImage(data: data) {
                    Image(platformImage: image).resizable().scaledToFit()
                } else {
                    Image(systemName: item.kind.symbol).font(.system(size: 44)).foregroundStyle(Palette.secondary)
                }
                if item.kind == .video || item.kind == .audio {
                    Image(systemName: "play.fill")
                        .font(.title)
                        .foregroundStyle(.white)
                        .padding(18)
                        .background(.black.opacity(0.45), in: Circle())
                }
            }
            .frame(height: 280)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(item.kind.label.lowercased())")
        if item.sortedAttachments.count > 1 {
            Text("\(item.sortedAttachments.count) files").font(.footnote).foregroundStyle(Palette.secondary)
        }
    }

    @ViewBuilder
    private var linkCard: some View {
        if let url = item.url {
            Link(destination: url) {
                VStack(alignment: .leading, spacing: 0) {
                    if let data = item.thumbnailData, let image = PlatformImage(data: data) {
                        Image(platformImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 190)
                            .frame(maxWidth: .infinity)
                            .clipped()
                    }
                    HStack(spacing: 10) {
                        Image(systemName: "link").foregroundStyle(Palette.tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.siteName.isEmpty ? (url.host() ?? "Link") : item.siteName)
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.text)
                            Text(url.absoluteString).font(.caption).foregroundStyle(Palette.secondary).lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right").foregroundStyle(Palette.secondary)
                    }
                    .padding(14)
                }
                .background(Palette.card)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
        }
    }
}
