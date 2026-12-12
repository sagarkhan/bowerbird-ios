import SwiftData
import SwiftUI

/// Eight collection hues based on the Okabe-Ito palette, so they stay
/// distinct for people with color vision deficiency. Each collection also
/// has a glyph, so color is never the only cue.
enum CollectionHue: String, CaseIterable, Codable, Identifiable {
    case amber, sky, green, sun, blue, vermilion, plum, slate

    var id: String { rawValue }

    var strong: Color {
        switch self {
        case .amber: Color(light: 0x8A5A00, dark: 0xF2C45A)
        case .sky: Color(light: 0x1F6E99, dark: 0x8CCBF0)
        case .green: Color(light: 0x00694C, dark: 0x5FD1A9)
        case .sun: Color(light: 0x6B6200, dark: 0xEDE36A)
        case .blue: Color(light: 0x005A8C, dark: 0x7DB8E8)
        case .vermilion: Color(light: 0xA34700, dark: 0xFF9B5E)
        case .plum: Color(light: 0x8E3F72, dark: 0xE7A3CC)
        case .slate: Color(light: 0x4A505A, dark: 0xB4B0A8)
        }
    }

    var soft: Color {
        switch self {
        case .amber: Color(light: 0xFCEFD6, dark: 0x33281A)
        case .sky: Color(light: 0xE3F2FB, dark: 0x1A2A33)
        case .green: Color(light: 0xDDF3EA, dark: 0x15302A)
        case .sun: Color(light: 0xFBF8D5, dark: 0x2E2C16)
        case .blue: Color(light: 0xDDEBF5, dark: 0x16263A)
        case .vermilion: Color(light: 0xFBE6DA, dark: 0x3A2216)
        case .plum: Color(light: 0xF6E4EE, dark: 0x35212E)
        case .slate: Color(light: 0xEAE8E2, dark: 0x2A2826)
        }
    }
}

enum CollectionGlyph {
    static let all = [
        "receipt", "checkmark.shield", "person.text.rectangle", "airplane", "car",
        "fork.knife", "house", "book.closed", "heart.text.square", "graduationcap",
        "wrench.and.screwdriver", "gift", "pawprint", "leaf", "tag", "star", "archivebox",
    ]

    /// What VoiceOver says for a symbol, instead of its SF Symbol name.
    static func name(_ glyph: String) -> String {
        switch glyph {
        case "receipt": "Receipt"
        case "checkmark.shield": "Shield"
        case "person.text.rectangle": "ID card"
        case "airplane": "Plane"
        case "car": "Car"
        case "fork.knife": "Food"
        case "house": "House"
        case "book.closed": "Book"
        case "heart.text.square": "Health"
        case "graduationcap": "School"
        case "wrench.and.screwdriver": "Tools"
        case "gift": "Gift"
        case "pawprint": "Pet"
        case "leaf": "Leaf"
        case "tag": "Tag"
        case "star": "Star"
        case "archivebox": "Archive box"
        default: glyph
        }
    }
}

@Model
final class VaultCollection {
    var id: UUID = UUID()
    var name: String = ""
    var hueRaw: String = CollectionHue.green.rawValue
    var glyph: String = "tag"
    var sortIndex: Int = 0
    var createdAt: Date = Date()
    @Relationship(deleteRule: .nullify, inverse: \Item.collection) var items: [Item]? = []

    init(name: String, hue: CollectionHue, glyph: String, sortIndex: Int = 0) {
        self.name = name
        self.hueRaw = hue.rawValue
        self.glyph = glyph
        self.sortIndex = sortIndex
    }

    var hue: CollectionHue {
        get { CollectionHue(rawValue: hueRaw) ?? .slate }
        set { hueRaw = newValue.rawValue }
    }

    var count: Int { items?.count ?? 0 }
}

/// Starting points the reader can suggest. A collection is only created
/// when the person accepts a suggestion, so new devices never seed duplicates.
struct CollectionPreset {
    let name: String
    let hue: CollectionHue
    let glyph: String

    static let all: [CollectionPreset] = [
        .init(name: "Receipts", hue: .amber, glyph: "receipt"),
        .init(name: "Warranties", hue: .sky, glyph: "checkmark.shield"),
        .init(name: "IDs and docs", hue: .blue, glyph: "person.text.rectangle"),
        .init(name: "Travel", hue: .green, glyph: "airplane"),
        .init(name: "Recipes", hue: .vermilion, glyph: "fork.knife"),
        .init(name: "Home", hue: .plum, glyph: "house"),
        .init(name: "Manuals", hue: .slate, glyph: "wrench.and.screwdriver"),
        .init(name: "Health", hue: .sun, glyph: "heart.text.square"),
    ]

    static func named(_ name: String) -> CollectionPreset? {
        all.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }
}

extension VaultCollection {
    /// Finds a collection by name, or creates it from a preset.
    @MainActor
    static func findOrCreate(named name: String, in context: ModelContext) -> VaultCollection {
        let all = (try? context.fetch(FetchDescriptor<VaultCollection>())) ?? []
        if let match = all.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            return match
        }
        let preset = CollectionPreset.named(name)
        let created = VaultCollection(name: name, hue: preset?.hue ?? CollectionHue.allCases[all.count % 8],
                                      glyph: preset?.glyph ?? "tag", sortIndex: all.count)
        context.insert(created)
        return created
    }
}
