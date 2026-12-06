import SwiftData
import SwiftUI

@main
struct BowerbirdApp: App {
    @State private var settings = AppSettings()
    @State private var router = Router()
    @State private var processor = Processor()
    @State private var lock = AppLock()
    private let container: ModelContainer

    init() {
        container = ModelStore.makeContainer(localOnly: UserDefaults.standard.bool(forKey: "localOnly"))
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
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(router)
                .environment(processor)
                .environment(lock)
                .preferredColorScheme(settings.appearance.colorScheme)
                .tint(Palette.tint)
        }
        .modelContainer(container)
    }
}
