import UserNotifications

/// Local notifications for confirmed reminders. Nothing leaves the device.
enum ReminderScheduler {
    static func requestAccess() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if isAllowed(settings.authorizationStatus) { return true }
        if settings.authorizationStatus == .denied { return false }
        return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func isAllowed(_ status: UNAuthorizationStatus) -> Bool {
        #if os(iOS)
        if status == .ephemeral { return true }
        #endif
        return status == .authorized || status == .provisional
    }

    @MainActor
    static func schedule(_ reminder: Reminder) {
        guard reminder.isConfirmed, !reminder.isDone, reminder.dueDate > Date() else {
            cancel(reminder)
            return
        }
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        if let event = reminder.eventDate {
            content.body = "\(reminder.eventLabel) \(event.formatted(date: .abbreviated, time: .omitted))"
        }
        content.sound = .default
        if let item = reminder.item { content.userInfo = ["item": item.id.uuidString] }
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.dueDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: reminder.id.uuidString, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    @MainActor
    static func cancel(_ reminder: Reminder) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [reminder.id.uuidString])
    }
}
