import Foundation
import SwiftData

extension Item {
    /// In the Archived collection, whether it was moved there for expiring
    /// or by hand.
    var isArchived: Bool {
        collection?.name.caseInsensitiveCompare(Archiver.collectionName) == .orderedSame
    }
}

/// Moves items whose expiry date has passed into an "Archived" collection,
/// when the person has turned that on in Settings. Nothing is deleted.
enum Archiver {
    static let collectionName = "Archived"

    /// Dates that mean the item itself is no longer valid. A return window
    /// or a bill's due date passing doesn't make a document expire.
    static let expiryLabels: Set<String> = ["Expires", "Warranty ends"]

    /// The expiry date that has passed, if any. Dismissed suggestions don't
    /// count: the person said that date was wrong.
    @MainActor
    static func expiredDate(of item: Item, now: Date = .now) -> Date? {
        let today = Calendar.current.startOfDay(for: now)
        return (item.reminders ?? [])
            .filter { !$0.isDismissed && expiryLabels.contains($0.eventLabel) }
            .compactMap(\.eventDate)
            .filter { $0 < today }
            .max()
    }

    /// Returns the number of items moved.
    @MainActor
    @discardableResult
    static func archiveExpired(in context: ModelContext, now: Date = .now) -> Int {
        let descriptor = FetchDescriptor<Item>(predicate: #Predicate { $0.archivedAt == nil })
        guard let items = try? context.fetch(descriptor) else { return 0 }
        let expired = items.filter { expiredDate(of: $0, now: now) != nil }
        guard !expired.isEmpty else { return 0 }

        let archive = archivedCollection(in: context)
        for item in expired where item.collection !== archive {
            item.collection = archive
            item.archivedAt = now
            item.isPinned = false
            item.isInInbox = false
            // Its expiry has passed; no reason to keep reminding about it.
            for reminder in item.reminders ?? [] where expiryLabels.contains(reminder.eventLabel) {
                reminder.isDone = true
                ReminderScheduler.cancel(reminder)
            }
            item.touch()
        }
        try? context.save()
        return expired.count
    }

    /// The person's own "Archived" collection, or a new grey one last in the list.
    @MainActor
    private static func archivedCollection(in context: ModelContext) -> VaultCollection {
        let all = (try? context.fetch(FetchDescriptor<VaultCollection>())) ?? []
        if let match = all.first(where: { $0.name.caseInsensitiveCompare(collectionName) == .orderedSame }) {
            return match
        }
        let created = VaultCollection(name: collectionName, hue: .slate, glyph: "archivebox",
                                      sortIndex: (all.map(\.sortIndex).max() ?? 0) + 1)
        context.insert(created)
        return created
    }
}
