import Foundation

/// Values that come from Config/Signing.xcconfig through Info.plist.
enum AppConfig {
    private static var info: [String: Any] { Bundle.main.infoDictionary ?? [:] }

    /// The Mac app has no extensions to share with yet, and reaching for an
    /// app group it isn't entitled to makes macOS ask the person for access.
    static var appGroup: String {
        #if os(macOS)
        ""
        #else
        info["BowerbirdAppGroup"] as? String ?? ""
        #endif
    }
    static var iCloudContainer: String { info["BowerbirdICloudContainer"] as? String ?? "" }
    /// True when the build uses the Paid plan (CloudKit entitlement present).
    static var iCloudEnabled: Bool { (info["BowerbirdICloudEnabled"] as? String) == "YES" }

    /// Settings both the app and the share extension read.
    static var sharedDefaults: UserDefaults {
        (appGroup.isEmpty ? nil : UserDefaults(suiteName: appGroup)) ?? .standard
    }

    /// Draft a note with Apple Intelligence when sharing. On unless turned off.
    static var draftsShareNotes: Bool {
        get { sharedDefaults.object(forKey: "draftsShareNotes") as? Bool ?? true }
        set { sharedDefaults.set(newValue, forKey: "draftsShareNotes") }
    }

    /// File new items into a collection without asking. Off unless turned on.
    static var autoFileCollections: Bool {
        get { sharedDefaults.bool(forKey: "autoFileCollections") }
        set { sharedDefaults.set(newValue, forKey: "autoFileCollections") }
    }

    /// Shared items skip the Inbox and go straight into the vault.
    static var autoKeepShares: Bool {
        get { sharedDefaults.bool(forKey: "autoKeepShares") }
        set { sharedDefaults.set(newValue, forKey: "autoKeepShares") }
    }

    /// Folder shared by the app and the share extension. Falls back to the
    /// app's own Application Support folder when the app group is missing
    /// (for example an unsigned simulator build).
    static var sharedFolder: URL {
        if !appGroup.isEmpty,
           let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) {
            return url
        }
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
