import LocalAuthentication
import Observation
import SwiftUI

enum AppTab: Hashable {
    case home, inbox, reminders, library, ask
}

/// Where the app is: the selected tab, a question handed to Ask, an item to open.
@MainActor
@Observable
final class Router {
    var tab: AppTab = .home
    var askQuery = ""
    var openItemID: UUID?

    func ask(_ question: String) {
        askQuery = question
        tab = .ask
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// The person's choices, stored in UserDefaults.
@MainActor
@Observable
final class AppSettings {
    private let defaults = UserDefaults.standard

    var appearance: Appearance { didSet { defaults.set(appearance.rawValue, forKey: "appearance") } }
    var lockEnabled: Bool { didSet { defaults.set(lockEnabled, forKey: "lockEnabled") } }
    var hideSensitive: Bool { didSet { defaults.set(hideSensitive, forKey: "hideSensitive") } }
    /// Applies on next launch: the vault store is opened once.
    var localOnly: Bool { didSet { defaults.set(localOnly, forKey: "localOnly") } }
    var hasSeenWelcome: Bool { didSet { defaults.set(hasSeenWelcome, forKey: "hasSeenWelcome") } }
    /// What the person asked to be called. Kept on this device only.
    var profileName: String { didSet { defaults.set(profileName, forKey: "profileName") } }
    /// A small square JPEG, or nil for initials.
    var profilePhoto: Data? { didSet { defaults.set(profilePhoto, forKey: "profilePhoto") } }

    /// Items whose expiry date has passed go into the Archived collection.
    var autoArchiveExpired: Bool { didSet { defaults.set(autoArchiveExpired, forKey: "autoArchiveExpired") } }

    /// The welcome asks for a name before the app opens.
    var needsProfile: Bool { profileName.trimmingCharacters(in: .whitespaces).isEmpty }

    /// True when this build has iCloud, the person hasn't turned it off and
    /// they're signed in to iCloud.
    var syncsWithICloud: Bool {
        AppConfig.iCloudEnabled && !localOnly && FileManager.default.ubiquityIdentityToken != nil
    }

    init() {
        appearance = Appearance(rawValue: defaults.string(forKey: "appearance") ?? "") ?? .system
        lockEnabled = defaults.bool(forKey: "lockEnabled")
        hideSensitive = defaults.object(forKey: "hideSensitive") as? Bool ?? true
        localOnly = defaults.bool(forKey: "localOnly")
        hasSeenWelcome = defaults.bool(forKey: "hasSeenWelcome")
        profileName = defaults.string(forKey: "profileName") ?? ""
        profilePhoto = defaults.data(forKey: "profilePhoto")
        autoArchiveExpired = defaults.bool(forKey: "autoArchiveExpired")
    }
}

/// Face ID / Touch ID / passcode.
@MainActor
@Observable
final class AppLock {
    var isLocked = false

    /// Face ID, Touch ID (many iPads) or passcode. Read once: it doesn't
    /// change while the app runs.
    static let biometryName: String = {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "passcode"
        }
    }()

    func lockIfNeeded(_ settings: AppSettings) {
        if settings.lockEnabled { isLocked = true }
    }

    func unlock() async {
        if await AppLock.authenticate(reason: "Unlock Bowerbird") { isLocked = false }
    }

    static func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // No passcode set (for example a fresh simulator): nothing to protect with.
            return true
        }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}
