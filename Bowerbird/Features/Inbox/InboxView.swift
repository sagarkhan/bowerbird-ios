import SwiftData
import SwiftUI

/// New saves wait here so the person can confirm title, dates and collection.
struct InboxView: View {
    @Environment(\.modelContext) private var context
    @Environment(Processor.self) private var processor
    @Query(filter: #Predicate<Item> { $0.isInInbox }, sort: \Item.createdAt, order: .reverse)
    private var items: [Item]

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    ScrollView {
                        EmptyStateView(symbol: "tray", title: "All caught up",
                                       message: "New saves land here first. Share something to Bowerbird, or tap + to add it.")
                            .padding(.top, 60)
                    }
                } else {
                    List {
                        if processor.isWorking {
                            Label("Reading new saves on this device…", systemImage: "sparkles")
                                .font(.subheadline)
                                .foregroundStyle(Palette.ai)
                                .listRowBackground(Palette.aiSoft)
                        }
                        ForEach(items) { item in
                            NavigationLink(value: item) { InboxRow(item: item) }
                                .swipeActions(edge: .leading) {
                                    Button("Keep", systemImage: "checkmark") { keep(item) }
                                        .tint(Palette.tint)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button("Delete", systemImage: "trash", role: .destructive) { delete(item) }
                                }
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .readableWidth(titleScreen: true)
            .background(Palette.ground)
            .navigationTitle("Inbox")
            .toolbar {
                if items.count > 1 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Keep all") { items.forEach(keep) }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) { CaptureButton() }
            }
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0, reviewing: true) }
        }
    }

    private func keep(_ item: Item) {
        withAnimation { item.isInInbox = false }
        try? context.save()
    }

    private func delete(_ item: Item) {
        Spotlight.remove(id: item.id.uuidString)
        (item.reminders ?? []).forEach(ReminderScheduler.cancel)
        withAnimation { context.delete(item) }
        try? context.save()
    }
}

private struct InboxRow: View {
    let item: Item

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ItemRow(item: item)
            HStack(spacing: 6) {
                if item.processedVersion == 0 {
                    Chip(text: "Reading…", symbol: "sparkles", fill: Palette.aiSoft, foreground: Palette.ai)
                }
                if !item.suggestedCollection.isEmpty, item.collection == nil {
                    Chip(text: item.suggestedCollection, symbol: "sparkles", fill: Palette.aiSoft, foreground: Palette.aiMark)
                }
                if let reminder = item.suggestedReminders.first, let date = reminder.eventDate {
                    Chip(text: "\(reminder.eventLabel) \(date.formatted(.dateTime.day().month(.abbreviated)))",
                         symbol: "bell", fill: Palette.timeSoft, foreground: Palette.time)
                }
            }
            .font(.caption)
            // Under the title, not the thumbnail: thumbnail (52) plus gap (12).
            .padding(.leading, 64)
        }
    }
}
