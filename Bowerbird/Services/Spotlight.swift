import CoreSpotlight
import UniformTypeIdentifiers

/// Puts saves in system search. Items hidden behind Face ID are never indexed.
enum Spotlight {
    static let domain = "items"

    @MainActor
    static func index(_ item: Item) {
        let id = item.id.uuidString
        guard !item.isSensitive else {
            remove(id: id)
            return
        }
        let attributes = CSSearchableItemAttributeSet(contentType: .text)
        attributes.title = item.displayTitle
        attributes.contentDescription = item.summary.isEmpty
            ? String((item.note.isEmpty ? item.extractedText : item.note).prefix(300))
            : item.summary
        attributes.keywords = item.tags + [item.kind.label, item.collection?.name ?? ""].filter { !$0.isEmpty }
        attributes.thumbnailData = item.thumbnailData
        attributes.contentCreationDate = item.createdAt
        let searchable = CSSearchableItem(uniqueIdentifier: id, domainIdentifier: domain, attributeSet: attributes)
        CSSearchableIndex.default().indexSearchableItems([searchable]) { _ in }
    }

    static func remove(id: String) {
        CSSearchableIndex.default().deleteSearchableItems(withIdentifiers: [id]) { _ in }
    }

    static func removeAll() {
        CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [domain]) { _ in }
    }
}
