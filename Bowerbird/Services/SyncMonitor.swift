import CloudKit
import CoreData
import Observation
import SwiftData

/// Watches iCloud sync so Settings can say what's happening, and tidies the
/// vault after changes arrive from the person's other devices.
@MainActor
@Observable
final class SyncMonitor {
    /// The vault was opened with CloudKit. Fixed until the next launch.
    let enabled: Bool
    private(set) var isSyncing = false
    private(set) var lastSynced: Date?
    /// A plain-words problem, or nil when sync is fine.
    private(set) var problem: String?
    private(set) var account: CKAccountStatus = .couldNotDetermine

    @ObservationIgnored private var running: Set<UUID> = []
    @ObservationIgnored private var tidyTask: Task<Void, Never>?
    @ObservationIgnored private let context: ModelContext

    init(enabled: Bool, context: ModelContext) {
        self.enabled = enabled
        self.context = context
        lastSynced = UserDefaults.standard.object(forKey: "lastCloudSync") as? Date
        guard enabled else { return }
        NotificationCenter.default.addObserver(forName: NSPersistentCloudKitContainer.eventChangedNotification,
                                               object: nil, queue: .main) { [weak self] note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                as? NSPersistentCloudKitContainer.Event else { return }
            MainActor.assumeIsolated { self?.handle(event) }
        }
        NotificationCenter.default.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkAccount() }
        }
        checkAccount()
    }

    /// One line for Settings: on, off, syncing, up to date, or what's wrong.
    var status: String {
        guard enabled else { return "Off" }
        switch account {
        case .noAccount: return "Sign in to iCloud"
        case .restricted: return "Not allowed on this device"
        case .temporarilyUnavailable: return "Waiting for iCloud"
        default: break
        }
        if problem != nil { return "Paused" }
        if isSyncing { return "Syncing…" }
        if lastSynced != nil { return "Up to date" }
        return "Starting…"
    }

    /// A sentence under the status, for the footer.
    var detail: String {
        guard enabled else {
            return AppConfig.iCloudEnabled
                ? "Everything stays on this device. Turn off \u{201C}Keep on this device only\u{201D} to sync, then reopen Bowerbird."
                : "This version keeps everything on this device."
        }
        switch account {
        case .noAccount: return "Sign in to iCloud in Settings to sync. Your saves stay on this device until then."
        case .restricted: return "iCloud is turned off for this device, for example by Screen Time. Your saves stay here."
        default: break
        }
        if let problem { return problem }
        var line = "Your vault syncs through your own iCloud, so your iPhone, iPad and Mac show the same saves. Nobody else can read it."
        if let lastSynced {
            line += " Last synced \(lastSynced.formatted(.relative(presentation: .named)))."
        }
        return line
    }

    private func checkAccount() {
        Task {
            let status = (try? await CKContainer(identifier: AppConfig.iCloudContainer).accountStatus()) ?? .couldNotDetermine
            account = status
        }
    }

    private func handle(_ event: NSPersistentCloudKitContainer.Event) {
        guard let end = event.endDate else {
            running.insert(event.identifier)
            isSyncing = true
            return
        }
        running.remove(event.identifier)
        isSyncing = !running.isEmpty
        if event.succeeded {
            problem = nil
            if event.type != .setup {
                lastSynced = end
                UserDefaults.standard.set(end, forKey: "lastCloudSync")
            }
            if event.type == .import { scheduleTidy() }
        } else if let error = event.error {
            problem = Self.describe(error)
        }
    }

    /// Imports come in bursts; tidy once they settle.
    private func scheduleTidy() {
        tidyTask?.cancel()
        tidyTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await SyncMaintenance.run(in: context)
        }
    }

    private static func describe(_ error: Error) -> String? {
        let ck = (error as? CKError) ?? ((error as NSError).userInfo[NSUnderlyingErrorKey] as? CKError)
        switch ck?.code {
        case .quotaExceeded:
            return "Your iCloud storage is full, so new saves stay on this device. Free up space or upgrade iCloud and sync carries on."
        case .notAuthenticated:
            return "Sign in to iCloud in Settings to sync."
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy:
            return "Waiting for a connection. Sync carries on by itself."
        case .partialFailure, .serverRecordChanged, .changeTokenExpired, .none:
            return nil
        default:
            return "Sync hit a problem and will try again shortly."
        }
    }
}
