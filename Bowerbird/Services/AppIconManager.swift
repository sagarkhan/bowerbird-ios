import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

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
    #if os(iOS)
    static var current: AppIconChoice {
        AppIconChoice.from(alternateName: UIApplication.shared.alternateIconName)
    }

    static var isSupported: Bool { UIApplication.shared.supportsAlternateIcons }

    /// iOS shows its own alert confirming the change.
    static func set(_ choice: AppIconChoice) async throws {
        guard isSupported, choice != current else { return }
        try await UIApplication.shared.setAlternateIconName(choice.alternateName)
    }
    #else
    // A Mac app's Dock icon can change while it runs; Finder and a closed
    // app's Dock tile keep the primary icon.
    private static let key = "macDockIcon"

    static var current: AppIconChoice {
        AppIconChoice(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .teal
    }

    static var isSupported: Bool { true }

    static func set(_ choice: AppIconChoice) async throws {
        UserDefaults.standard.set(choice.rawValue, forKey: key)
        applySaved()
    }

    /// Puts the chosen icon in the Dock. Call at launch.
    static func applySaved() {
        let choice = current
        NSApp.applicationIconImage = choice == .teal ? nil : NSImage(named: "DockIcon-\(choice.label)")
    }
    #endif
}
