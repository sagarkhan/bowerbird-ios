import CoreData
import Foundation
import SwiftData

enum ModelStore {
    static let schema = Schema([Item.self, Attachment.self, Reminder.self, VaultCollection.self])

    /// True when the open vault syncs through CloudKit. Decided once at launch.
    private(set) static var usesCloud = false

    static var storeURL: URL { url(named: "Vault.store") }

    private static func url(named name: String) -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(name)
    }

    /// The vault. Syncs through the person's own CloudKit private database on
    /// the Paid plan unless they chose "Keep on this device only". iPhone,
    /// iPad and Mac share one container, so they share one vault.
    static func makeContainer(localOnly: Bool) -> ModelContainer {
        #if DEBUG
        // Sample data stays in its own local store, so trying the app never
        // puts made-up saves into the real, synced vault.
        if ProcessInfo.processInfo.arguments.contains("-sampleVault") {
            let config = ModelConfiguration("Sample", schema: schema, url: url(named: "Sample.store"), cloudKitDatabase: .none)
            if let container = try? ModelContainer(for: schema, configurations: config) { return container }
            return inMemory()
        }
        #endif
        let useCloud = AppConfig.iCloudEnabled && !localOnly && !AppConfig.iCloudContainer.isEmpty
        let cloud: ModelConfiguration.CloudKitDatabase = useCloud ? .private(AppConfig.iCloudContainer) : .none
        let config = ModelConfiguration("Vault", schema: schema, url: storeURL, cloudKitDatabase: cloud)
        do {
            #if DEBUG
            if useCloud, ProcessInfo.processInfo.arguments.contains("-initCloudKitSchema") { initializeCloudKitSchema() }
            #endif
            let container = try ModelContainer(for: schema, configurations: config)
            usesCloud = useCloud
            return container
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

    #if DEBUG
    /// Sends every record type and field to the CloudKit development
    /// environment, even ones no record has used yet, so the whole schema can
    /// be deployed to production from the CloudKit Console. Run once with
    /// `-initCloudKitSchema` after changing the model.
    private static func initializeCloudKitSchema() {
        guard let model = NSManagedObjectModel.makeManagedObjectModel(for: [Item.self, Attachment.self,
                                                                            Reminder.self, VaultCollection.self]) else { return }
        let description = NSPersistentStoreDescription(url: storeURL)
        description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: AppConfig.iCloudContainer)
        description.shouldAddStoreAsynchronously = false
        let container = NSPersistentCloudKitContainer(name: "Vault", managedObjectModel: model)
        container.persistentStoreDescriptions = [description]
        container.loadPersistentStores { _, error in
            if let error { print("Vault: schema store failed: \(error)") }
        }
        do {
            try container.initializeCloudKitSchema()
            print("Vault: CloudKit schema sent to the development environment")
        } catch {
            print("Vault: initializeCloudKitSchema failed: \(error)")
        }
        for store in container.persistentStoreCoordinator.persistentStores {
            try? container.persistentStoreCoordinator.remove(store)
        }
    }
    #endif
}
