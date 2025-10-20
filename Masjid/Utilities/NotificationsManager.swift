// NotificationsManager.swift
import Foundation
import UserNotifications

final class NotificationsManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationsManager()
    private override init() { super.init() }

    // MARK: - Setup & Permission

    /// Sets self as the notification center delegate (so we can show alerts in foreground).
    private func setAsDelegate() {
        UNUserNotificationCenter.current().delegate = self
    }

    /// Ask once; also sets the delegate so notifications are shown while app is foreground.
    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        setAsDelegate()

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        if settings.authorizationStatus == .notDetermined {
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                return granted
            } catch {
                print("Notification authorization error: \(error.localizedDescription)")
                return false
            }
        }

        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    // MARK: - Scheduling

    /// Schedules a batch (caller should have filtered to enabled prayers already).
    func scheduleAthanNotifications(for prayerTimes: [PrayerTime]) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            // Remove previously scheduled athan notifications to prevent duplicates
            let toRemove = requests
                .filter { $0.identifier.hasPrefix("athan-") }
                .map { $0.identifier }
            if !toRemove.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: toRemove)
            }

            for p in prayerTimes {
                self.scheduleSingle(prayer: p)
            }
        }
    }

    /// Schedule a single prayer (used by per-row toggle ON)
    func scheduleSingle(prayer: PrayerTime) {
        guard let date = prayer.dateTime else { return }
        if date <= Date() { return } // Skip past times

        let content = UNMutableNotificationContent()
        content.title = "\(prayer.type.prayerName) Athan"
        content.body  = "It's time for \(prayer.type.prayerName)."
        content.sound = .default

        // NOTE: iOS calendar triggers ignore seconds; hour+minute is correct for Athan
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)

        let id = Self.makeID(for: prayer.type, date: date)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { err in
            if let err = err {
                print("Failed to schedule \(id): \(err.localizedDescription)")
            } else {
                print("Scheduled \(id) at \(date)")
            }
        }
    }

    /// Cancel all notifications for a given prayer type (used by per-row toggle OFF)
    func cancelAll(for type: PrayerType) {
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let ids = requests
                .map(\.identifier)
                .filter { $0.hasPrefix("athan-\(type.rawValue)-") }
            if !ids.isEmpty {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
                print("Cancelled pending notifications for \(type.rawValue): \(ids.count)")
            }
        }
    }

    // MARK: - Foreground presentation (Simulator fix)
    // This makes local notifications show as banner/alert even when your app is open in foreground.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    // MARK: - Debug helpers

    /// Quick 10s test to verify notifications work in Simulator.
    func scheduleDebugNotificationIn(seconds: TimeInterval = 10) {
        let fire = Date().addingTimeInterval(seconds)
        var comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fire)
        // For reliability, use second-level trigger via time interval
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)

        let content = UNMutableNotificationContent()
        content.title = "Test Notification"
        content.body  = "This is a simulator test."
        content.sound = .default

        let id = "debug-\(Int(fire.timeIntervalSince1970))"
        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req) { err in
            if let err = err {
                print("Debug schedule error:", err.localizedDescription)
            } else {
                print("Debug notification scheduled in \(Int(seconds))s (id: \(id)) comps: \(String(describing: comps))")
            }
        }
    }

    func listPending() {
        UNUserNotificationCenter.current().getPendingNotificationRequests { reqs in
            print("Pending notifications (\(reqs.count)):")
            for r in reqs {
                print(" - \(r.identifier)")
            }
        }
    }

    // MARK: - Helpers
    static func makeID(for type: PrayerType, date: Date) -> String {
        "athan-\(type.rawValue)-\(compactDateID(from: date))"
    }

    private static func compactDateID(from date: Date) -> String {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = .current
        df.dateFormat = "yyyyMMddHHmm"
        return df.string(from: date)
    }
}
