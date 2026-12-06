import Foundation
import SwiftData

enum ModelStore {
    static let schema = Schema([Item.self, Attachment.self, Reminder.self, VaultCollection.self])

    static var storeURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("Vault.store")
    }

    /// The vault. Syncs through the person's own CloudKit private database on
    /// the Paid plan unless they chose "Keep on this device only".
    static func makeContainer(localOnly: Bool) -> ModelContainer {
        let useCloud = AppConfig.iCloudEnabled && !localOnly && !AppConfig.iCloudContainer.isEmpty
        let cloud: ModelConfiguration.CloudKitDatabase = useCloud ? .private(AppConfig.iCloudContainer) : .none
        let config = ModelConfiguration("Vault", schema: schema, url: storeURL, cloudKitDatabase: cloud)
        do {
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            print("Vault: CloudKit store failed (\(error)), opening local store")
            let local = ModelConfiguration("Vault", schema: schema, url: storeURL, cloudKitDatabase: .none)
            if let container = try? ModelContainer(for: schema, configurations: local) {
                return container
            }
            return inMemory()
        }
    }

    static func inMemory() -> ModelContainer {
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try! ModelContainer(for: schema, configurations: config)
    }
}
