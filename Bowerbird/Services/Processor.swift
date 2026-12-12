import Foundation
import Observation
import SwiftData
import UniformTypeIdentifiers

/// Reads new saves in the background: text, link details, dates, tags and a
/// suggested collection. Saving never waits for this.
@MainActor
@Observable
final class Processor {
    /// Raise to re-read every item after improving the reader.
    static let version = 2

    private(set) var isWorking = false
    private var queued = false

    func run(in context: ModelContext) {
        guard !isWorking else { queued = true; return }
        isWorking = true
        Task {
            repeat {
                queued = false
                await processPending(in: context)
            } while queued
            isWorking = false
        }
    }

    private func processPending(in context: ModelContext) async {
        let version = Processor.version
        let descriptor = FetchDescriptor<Item>(predicate: #Predicate { $0.processedVersion < version },
                                               sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        guard let items = try? context.fetch(descriptor), !items.isEmpty else { return }
        // With sync on, the device a save was made on reads it; the others
        // get the result through iCloud instead of reading it again.
        for item in items where LocalOrigin.shouldProcess(item) {
            await process(item, in: context)
            try? context.save()
        }
    }

    func process(_ item: Item, in context: ModelContext) async {
        var text = ""
        let attachments = item.sortedAttachments

        switch item.kind {
        case .link:
            if let url = item.url {
                let result = await LinkInspector.inspect(url)
                if item.title.isEmpty { item.title = result.title }
                if item.siteName.isEmpty { item.siteName = result.siteName }
                if item.thumbnailData == nil { item.thumbnailData = result.thumbnail }
                text = [result.title, result.author].filter { !$0.isEmpty }.joined(separator: "\n")
            }
        case .photo:
            for attachment in attachments.prefix(8) {
                guard let data = attachment.data else { continue }
                if item.thumbnailData == nil { item.thumbnailData = TextReader.thumbnail(fromImage: data) }
                text += await TextReader.text(fromImage: data) + "\n"
            }
        case .document:
            if let attachment = attachments.first, let data = attachment.data {
                if attachment.type.conforms(to: .pdf) {
                    item.thumbnailData = item.thumbnailData ?? TextReader.thumbnail(fromPDF: data)
                    text = await TextReader.text(fromPDF: data)
                } else if attachment.type.conforms(to: .image) {
                    item.thumbnailData = item.thumbnailData ?? TextReader.thumbnail(fromImage: data)
                    text = await TextReader.text(fromImage: data)
                }
            }
        case .video:
            if let attachment = attachments.first, let data = attachment.data, item.thumbnailData == nil {
                item.thumbnailData = await TextReader.thumbnail(fromVideo: data, ext: attachment.type.preferredFilenameExtension ?? "mov")
            }
        case .file:
            if let attachment = attachments.first, let data = attachment.data {
                if attachment.type.conforms(to: .text) || attachment.type.conforms(to: .json) {
                    text = TextReader.text(fromPlainFile: data)
                } else if attachment.type.conforms(to: .pdf) {
                    item.kind = .document
                    item.thumbnailData = TextReader.thumbnail(fromPDF: data)
                    text = await TextReader.text(fromPDF: data)
                }
            }
        case .note, .audio:
            break
        }

        item.extractedText = text.trimmingCharacters(in: .whitespacesAndNewlines)

        let suggestion = Classifier.suggest(for: item, text: item.extractedText)
        item.tags = item.tags + suggestion.tags
        // Only a suggestion until the person files it, so a newer reading replaces it.
        if item.collection == nil { item.suggestedCollection = suggestion.collection }
        if suggestion.looksSensitive { item.isSensitive = true }
        if item.title.isEmpty { item.title = Classifier.title(for: item, text: item.extractedText) }

        if SmartAssist.isAvailable, item.kind != .note || item.note.count > 120,
           let insight = await SmartAssist.insight(kind: item.kind.label, title: item.title,
                                                   text: [item.note, item.extractedText].joined(separator: "\n")) {
            if item.title.isEmpty || item.title == Classifier.title(for: item, text: item.extractedText) {
                item.title = insight.title
            }
            // Keep a description written when it was shared.
            if item.summary.isEmpty { item.summary = insight.summary }
            item.tags = item.tags + insight.tags
        }

        if item.collection == nil, AppConfig.autoFileCollections { await file(item, rule: suggestion.collection, in: context) }

        suggestReminders(for: item, in: context)
        item.processedVersion = Processor.version
        LocalOrigin.clear(item.id)
        item.touch()
        Spotlight.index(item)
    }

    /// Puts the item in a collection without asking. Apple Intelligence picks
    /// from the person's own collections and the built-in ones; without it,
    /// the keyword rules decide.
    private func file(_ item: Item, rule: String, in context: ModelContext) async {
        var name = rule
        if SmartAssist.isAvailable, !item.isSensitive || rule.isEmpty {
            let existing = ((try? context.fetch(FetchDescriptor<VaultCollection>())) ?? []).map(\.name)
            let choices = Array(NSOrderedSet(array: existing + CollectionPreset.all.map(\.name))).compactMap { $0 as? String }
            let about = [item.kind.label, item.title, item.siteName, item.summary, item.note,
                         String(item.extractedText.prefix(1500))].filter { !$0.isEmpty }.joined(separator: "\n")
            if let chosen = await SmartAssist.collection(for: about, choices: choices) { name = chosen }
        }
        guard !name.isEmpty else { return }
        item.collection = VaultCollection.findOrCreate(named: name, in: context)
        item.suggestedCollection = ""
    }

    private func suggestReminders(for item: Item, in context: ModelContext) {
        let text = [item.title, item.note, item.extractedText].joined(separator: "\n")
        let calendar = Calendar.current
        let dates = DateFinder.find(in: text, savedAt: item.createdAt)
        let foundDays = Set(dates.map { calendar.startOfDay(for: $0.eventDate) })
        // Drop earlier suggestions this reading no longer finds; confirmed ones are the person's.
        for old in item.reminders ?? [] where !old.isConfirmed && !old.isDone {
            if let event = old.eventDate, !foundDays.contains(calendar.startOfDay(for: event)) { context.delete(old) }
        }
        let existing = (item.reminders ?? []).filter { !$0.isDeleted }.compactMap(\.eventDate).map { calendar.startOfDay(for: $0) }
        for found in dates {
            guard !existing.contains(Calendar.current.startOfDay(for: found.eventDate)) else { continue }
            let reminder = Reminder(title: "\(found.label): \(item.displayTitle)",
                                    dueDate: DateFinder.reminderDate(for: found),
                                    eventDate: found.eventDate, eventLabel: found.label)
            reminder.item = item
            context.insert(reminder)
        }
    }
}
