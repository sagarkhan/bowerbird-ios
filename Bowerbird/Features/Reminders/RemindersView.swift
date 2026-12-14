import SwiftData
import SwiftUI

/// Dates found in saves, suggested first, confirmed by the person.
struct RemindersView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Reminder.dueDate) private var reminders: [Reminder]

    private var suggested: [Reminder] { reminders.filter { !$0.isConfirmed && !$0.isDismissed && !$0.isDone } }
    private var upcoming: [Reminder] { reminders.filter { $0.isConfirmed && !$0.isDone } }
    private var done: [Reminder] { reminders.filter(\.isDone).suffix(20).reversed() }

    var body: some View {
        NavigationStack {
            List {
                if !suggested.isEmpty {
                    ListGroup("Suggested from your saves",
                              footer: "Found in receipts, warranties and documents. Nothing is set until you confirm.") {
                        ForEach(suggested) { reminder in
                            VStack(alignment: .leading, spacing: 8) {
                                link(reminder)
                                HStack {
                                    Button("Set reminder") { confirm(reminder) }.buttonStyle(.secondary)
                                    Button("Not now") { reminder.isDismissed = true }
                                        .font(.subheadline).foregroundStyle(Palette.secondary)
                                        .buttonStyle(.borderless)
                                }
                            }
                            .listRowBackground(Palette.timeSoft)
                        }
                    }
                }
                ListGroup("Upcoming") {
                    if upcoming.isEmpty {
                        Text("No reminders yet").foregroundStyle(Palette.secondary)
                    }
                    ForEach(upcoming) { reminder in
                        link(reminder)
                            .swipeActions(edge: .leading) {
                                Button("Done", systemImage: "checkmark") { complete(reminder) }.tint(Palette.tint)
                            }
                            .swipeActions(edge: .trailing) {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    ReminderScheduler.cancel(reminder)
                                    context.delete(reminder)
                                }
                            }
                    }
                }
                if !done.isEmpty {
                    ListGroup("Done") {
                        ForEach(done) { reminder in
                            Text(reminder.title).strikethrough().foregroundStyle(Palette.secondary)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .readableWidth(titleScreen: true)
            .background(Palette.ground)
            .navigationTitle("Reminders")
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
        }
    }

    @ViewBuilder
    private func link(_ reminder: Reminder) -> some View {
        if let item = reminder.item {
            NavigationLink(value: item) { ReminderLine(reminder: reminder) }
        } else {
            ReminderLine(reminder: reminder)
        }
    }

    private func confirm(_ reminder: Reminder) {
        withAnimation { reminder.isConfirmed = true }
        try? context.save()
        Task {
            if await ReminderScheduler.requestAccess() { ReminderScheduler.schedule(reminder) }
        }
    }

    private func complete(_ reminder: Reminder) {
        withAnimation { reminder.isDone = true }
        ReminderScheduler.cancel(reminder)
        try? context.save()
    }
}

/// A titled group of rows. On the Mac a list floats each section header
/// over the rows, and AppKit then draws an opaque band across the column
/// under the toolbar; there the title is the group's first row instead.
private struct ListGroup<Content: View>: View {
    let title: String
    let footer: String?
    let content: Content

    init(_ title: String, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        #if os(macOS)
        Section {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.secondary)
                .listRowSeparator(.hidden)
            content
            if let footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(Palette.secondary)
                    .listRowSeparator(.hidden)
            }
        }
        #else
        Section {
            content
        } header: {
            Text(title)
        } footer: {
            if let footer { Text(footer) }
        }
        #endif
    }
}
