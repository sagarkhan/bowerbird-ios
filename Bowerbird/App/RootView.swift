#if os(iOS)
import CoreSpotlight
import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppSettings.self) private var settings
    @Environment(Router.self) private var router
    @Environment(Processor.self) private var processor
    @Environment(AppLock.self) private var lock

    @Query(filter: #Predicate<Item> { $0.isInInbox }) private var inbox: [Item]
    @Query(filter: #Predicate<Reminder> { !$0.isConfirmed && !$0.isDismissed && !$0.isDone }) private var suggested: [Reminder]

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                HomeView()
            }
            Tab("Inbox", systemImage: "tray", value: AppTab.inbox) {
                InboxView()
            }
            .badge(inbox.count)
            Tab("Reminders", systemImage: "bell", value: AppTab.reminders) {
                RemindersView()
            }
            .badge(suggested.count)
            Tab("Library", systemImage: "square.grid.2x2", value: AppTab.library) {
                LibraryView()
            }
            Tab(value: AppTab.ask, role: .search) {
                AskView()
            }
        }
        // A tab bar only: on iPad, a tab sidebar would sit beside Home's own
        // sidebar of collections, two sidebars with two toggles.
        .tabViewStyle(.tabBarOnly)
        .overlay {
            if lock.isLocked { LockScreen() }
        }
        .fullScreenCover(isPresented: Binding(get: { !settings.hasSeenWelcome || settings.needsProfile }, set: { _ in })) {
            WelcomeView()
        }
        .sheet(item: openItem) { item in
            NavigationStack {
                ItemDetailView(item: item)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done") { router.openItemID = nil }
                        }
                    }
            }
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            if let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String {
                router.openItemID = UUID(uuidString: id)
            }
        }
        .onAppear {
            lock.lockIfNeeded(settings)
            refresh()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: refresh()
            case .background: lock.lockIfNeeded(settings)
            default: break
            }
        }
    }

    /// Imports shares from the extension and reads anything new.
    private func refresh() {
        Importer.importDrops(in: context)
        processor.run(in: context)
        if settings.autoArchiveExpired { Archiver.archiveExpired(in: context) }
        Task { await SyncMaintenance.run(in: context) }
    }

    private var openItem: Binding<Item?> {
        Binding {
            guard let id = router.openItemID else { return nil }
            var descriptor = FetchDescriptor<Item>(predicate: #Predicate { $0.id == id })
            descriptor.fetchLimit = 1
            return try? context.fetch(descriptor).first
        } set: { item in
            router.openItemID = item?.id
        }
    }
}

private struct LockScreen: View {
    @Environment(AppLock.self) private var lock

    var body: some View {
        ZStack {
            Palette.ground.ignoresSafeArea()
            VStack(spacing: 18) {
                Image("IconPreview-Teal")
                    .resizable()
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                    .accessibilityHidden(true)
                Text("Bowerbird is locked").font(.title2.weight(.bold))
                Button("Unlock with \(AppLock.biometryName)") {
                    Task { await lock.unlock() }
                }
                .buttonStyle(.primary)
                .frame(maxWidth: 280)
            }
        }
        .task { await lock.unlock() }
    }
}
#endif
