import Foundation

/// Values that come from Config/Signing.xcconfig through Info.plist.
enum AppConfig {
    private static var info: [String: Any] { Bundle.main.infoDictionary ?? [:] }

    static var appGroup: String { info["BowerbirdAppGroup"] as? String ?? "" }
    static var iCloudContainer: String { info["BowerbirdICloudContainer"] as? String ?? "" }
    /// True when the build uses the Paid plan (CloudKit entitlement present).
    static var iCloudEnabled: Bool { (info["BowerbirdICloudEnabled"] as? String) == "YES" }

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
