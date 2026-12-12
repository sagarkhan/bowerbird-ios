import Foundation
import SwiftData
import UserNotifications

/// Keeps a synced vault tidy. Two devices can read the same save, or accept
/// the same suggested collection, before they hear from each other; this
/// merges the copies. It also puts saves that arrived from other devices in
/// this device's Spotlight and reminder notifications.
///
/// Every choice is made the same way on every device (oldest first, then by
/// id), so two devices tidying at once agree on what to keep.
@MainActor
enum SyncMaintenance {
    static func run(in context: ModelContext) async {
        mergeCollections(in: context)
        mergeReminders(in: context)
        if context.hasChanges { try? context.save() }
        reindexSpotlight(in: context)
        await rescheduleReminders(in: context)
    }

    // MARK: Duplicates

    /// Collections with the same name become one: the oldest keeps them all.
    static func mergeCollections(in context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<VaultCollection>())) ?? []
        let groups = Dictionary(grouping: all) { $0.name.trimmingCharacters(in: .whitespaces).lowercased() }
        for (_, group) in groups where group.count > 1 {
            let sorted = group.sorted(by: older)
            let keeper = sorted[0]
            for extra in sorted.dropFirst() {
                for item in extra.items ?? [] { item.collection = keeper }
                keeper.sortIndex = min(keeper.sortIndex, extra.sortIndex)
                context.delete(extra)
            }
        }
    }

    /// The same date found twice on one save becomes one reminder. The one
    /// the person acted on wins: confirmed or done, then dismissed, then the
    /// oldest suggestion.
    static func mergeReminders(in context: ModelContext) {
        let reminders = (try? context.fetch(FetchDescriptor<Reminder>())) ?? []
        let calendar = Calendar.current
        let groups = Dictionary(grouping: reminders.filter { $0.item != nil }) { reminder in
            "\(reminder.item!.id.uuidString)|\(reminder.eventLabel)|\(calendar.startOfDay(for: reminder.whenDate).timeIntervalSince1970)"
        }
        for (_, group) in groups where group.count > 1 {
            let sorted = group.sorted { a, b in
                if rank(a) != rank(b) { return rank(a) > rank(b) }
                if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
                return a.id.uuidString < b.id.uuidString
            }
            for extra in sorted.dropFirst() {
                ReminderScheduler.cancel(extra)
                context.delete(extra)
            }
        }
    }

    private static func rank(_ reminder: Reminder) -> Int {
        if reminder.isConfirmed || reminder.isDone { return 2 }
        return reminder.isDismissed ? 1 : 0
    }

    private static func older(_ a: VaultCollection, _ b: VaultCollection) -> Bool {
        if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
        return a.id.uuidString < b.id.uuidString
    }

    // MARK: This device

    private static var indexURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SpotlightIndex.json")
    }

    /// Indexes saves that are new or changed since this device last looked,
    /// wherever they were made, and drops deleted ones from Spotlight.
    static func reindexSpotlight(in context: ModelContext) {
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        var indexed = (try? JSONDecoder().decode([String: Date].self, from: Data(contentsOf: indexURL))) ?? [:]
        var current: Set<String> = []
        for item in items {
            let id = item.id.uuidString
            current.insert(id)
            if indexed[id] != item.updatedAt {
                Spotlight.index(item)
                indexed[id] = item.updatedAt
            }
        }
        for id in Set(indexed.keys).subtracting(current) {
            Spotlight.remove(id: id)
            indexed[id] = nil
        }
        try? JSONEncoder().encode(indexed).write(to: indexURL, options: .atomic)
    }

    /// Notifications for confirmed reminders, whichever device confirmed
    /// them, and none for ones done, dismissed or deleted elsewhere. Never
    /// asks for permission: that happens when the person sets a reminder.
    static func rescheduleReminders(in context: ModelContext) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard ReminderScheduler.isAllowed(settings.authorizationStatus) else { return }
        let now = Date()
        let reminders = (try? context.fetch(FetchDescriptor<Reminder>())) ?? []
        let active = reminders.filter { $0.isConfirmed && !$0.isDone && !$0.isDismissed && $0.dueDate > now }
        let activeIDs = Set(active.map(\.id.uuidString))
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        let stale = pending.filter { !activeIDs.contains($0) && UUID(uuidString: $0) != nil }
        center.removePendingNotificationRequests(withIdentifiers: stale)
        for reminder in active { ReminderScheduler.schedule(reminder) }
    }
}

/// Saves made on this device, so only this device reads them. Another device
/// steps in only if a save is still unread after a while, for example when
/// the app was closed before it finished.
enum LocalOrigin {
    private static let key = "localOriginItems"
    static let handoverDelay: TimeInterval = 15 * 60

    static func mark(_ id: UUID) {
        var ids = UserDefaults.standard.stringArray(forKey: key) ?? []
        ids.append(id.uuidString)
        UserDefaults.standard.set(Array(ids.suffix(500)), forKey: key)
    }

    static func contains(_ id: UUID) -> Bool {
        (UserDefaults.standard.stringArray(forKey: key) ?? []).contains(id.uuidString)
    }

    static func clear(_ id: UUID) {
        let ids = (UserDefaults.standard.stringArray(forKey: key) ?? []).filter { $0 != id.uuidString }
        UserDefaults.standard.set(ids, forKey: key)
    }

    /// This device should read the save now.
    @MainActor
    static func shouldProcess(_ item: Item, now: Date = .now) -> Bool {
        !ModelStore.usesCloud || contains(item.id) || now.timeIntervalSince(item.createdAt) > handoverDelay
    }
}
