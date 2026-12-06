import SwiftData
import SwiftUI

/// Ask first: Home opens on the question field, then what's coming up and
/// what was saved recently.
struct HomeView: View {
    @Environment(Router.self) private var router
    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]
    @Query(filter: #Predicate<Reminder> { $0.isConfirmed && !$0.isDone }, sort: \Reminder.dueDate)
    private var upcoming: [Reminder]

    private let examples = ["Where's my passport?", "When does my warranty end?", "Wi-Fi password", "Where did I park?"]
    private let columns = [GridItem(.adaptive(minimum: 100, maximum: 160), spacing: 12)]

    private var inboxCount: Int { items.filter(\.isInInbox).count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    askField
                    if items.isEmpty {
                        firstRun
                    } else {
                        if inboxCount > 0 { inboxBanner }
                        if !upcoming.isEmpty { comingUp }
                        recentlySaved
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background(Palette.ground)
            .navigationTitle("Bowerbird")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { SettingsView() } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) { CaptureButton() }
            }
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
        }
    }

    private var askField: some View {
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

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(examples, id: \.self) { question in
                        Button { router.ask(question) } label: { Chip(text: question) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var inboxBanner: some View {
        Button { router.tab = .inbox } label: {
            HStack(spacing: 12) {
                Image(systemName: "tray.full").font(.title3).foregroundStyle(Palette.tintSoftText)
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
                    if let item = reminder.item {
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

    private var recentlySaved: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Recently saved")
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(items.filter { !$0.isInInbox }.prefix(8)) { item in
                    NavigationLink(value: item) { ItemTile(item: item) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private var firstRun: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Save your first thing").font(.title2.weight(.bold))
            Text("Share from any app with the Share button, or add something here. Bowerbird reads it on this iPhone, so you can find it later by asking.")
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

struct ReminderLine: View {
    let reminder: Reminder

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "bell.fill")
                .foregroundStyle(Palette.time)
                .frame(width: 32, height: 32)
                .background(Palette.timeSoft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(reminder.item?.displayTitle ?? reminder.title).font(.headline).lineLimit(1)
                if let event = reminder.eventDate {
                    Text("\(reminder.eventLabel) \(event.formatted(.dateTime.day().month(.abbreviated)))")
                        .font(.subheadline).foregroundStyle(Palette.secondary)
                }
            }
            Spacer()
            Text(reminder.dueDate.formatted(.relative(presentation: .named)))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.time)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

#Preview {
    HomeView()
        .modelContainer(SampleData.previewContainer)
        .environment(Router())
        .environment(Processor())
}
