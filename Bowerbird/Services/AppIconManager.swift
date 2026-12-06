import UIKit

enum AppIconChoice: String, CaseIterable, Identifiable {
    case teal, satin, olive

    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    /// Asset catalog name; nil means the primary icon.
    var alternateName: String? { self == .teal ? nil : "AppIcon-\(label)" }
    var previewImage: String { "IconPreview-\(label)" }

    static func from(alternateName: String?) -> AppIconChoice {
        allCases.first { $0.alternateName == alternateName } ?? .teal
    }
}

@MainActor
enum AppIconManager {
    static var current: AppIconChoice {
        AppIconChoice.from(alternateName: UIApplication.shared.alternateIconName)
    }

    static var isSupported: Bool { UIApplication.shared.supportsAlternateIcons }

    /// iOS shows its own alert confirming the change.
    static func set(_ choice: AppIconChoice) async throws {
        guard isSupported, choice != current else { return }
        try await UIApplication.shared.setAlternateIconName(choice.alternateName)
    }
}
