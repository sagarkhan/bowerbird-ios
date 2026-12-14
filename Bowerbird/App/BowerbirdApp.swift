import SwiftData
import SwiftUI

@main
struct BowerbirdApp: App {
    @State private var settings: AppSettings
    @State private var router = Router()
    @State private var processor: Processor
    @State private var lock = AppLock()
    @State private var sync: SyncMonitor
    private let container: ModelContainer
    #if os(macOS)
    @State private var mac: MacState
    @AppStorage("showQuickSaveInMenuBar") private var showInMenuBar = true
    #endif

    init() {
        container = ModelStore.makeContainer(localOnly: UserDefaults.standard.bool(forKey: "localOnly"))
        let settings = AppSettings()
        _settings = State(initialValue: settings)
        let processor = Processor()
        _processor = State(initialValue: processor)
        _sync = State(initialValue: SyncMonitor(enabled: ModelStore.usesCloud, context: container.mainContext))
        #if os(macOS)
        let mac = MacState(context: container.mainContext, processor: processor)
        _mac = State(initialValue: mac)
        QuickSaveHotKey.shared.action = { mac.openQuickSave?() }
        QuickSaveHotKey.shared.register()
        #if DEBUG
        MacDebugHooks.install(state: mac, settings: settings)
        #endif
        #endif
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-sampleVault") {
            let context = container.mainContext
            if ((try? context.fetchCount(FetchDescriptor<Item>())) ?? 0) == 0 {
                SampleData.load(into: context)
            }
            UserDefaults.standard.set(true, forKey: "hasSeenWelcome")
        }
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        Window("Bowerbird", id: "main") {
            wired(RootView())
        }
        .modelContainer(container)
        .defaultSize(width: 1180, height: 760)
        .commands { MacCommands(state: mac) }

        WindowGroup("Item", id: "item", for: UUID.self) { $id in
            wired(MacItemWindow(id: id))
        }
        .modelContainer(container)
        .defaultSize(width: 520, height: 700)

        Window("Quick save", id: "quick-save") {
            wired(QuickSaveView())
        }
        .modelContainer(container)
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .defaultPosition(.center)
        .restorationBehavior(.disabled)

        Settings {
            wired(MacSettingsView())
        }
        .modelContainer(container)

        MenuBarExtra("Quick save", systemImage: "tray.and.arrow.down", isInserted: $showInMenuBar) {
            wired(QuickSaveView())
                .modelContainer(container)
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            wired(RootView())
        }
        .modelContainer(container)
        #endif
    }

    /// The app's shared state, appearance and tint, for every window.
    private func wired(_ view: some View) -> some View {
        // The app runs on Apple Intelligence: no device, no app.
        let gated = AIGate { view }
        #if os(macOS)
        let base = gated.environment(mac)
        #else
        let base = gated
        #endif
        return base
            .environment(settings)
            .environment(router)
            .environment(processor)
            .environment(lock)
            .environment(sync)
            .preferredColorScheme(settings.appearance.colorScheme)
            .tint(Palette.tint)
    }
}
