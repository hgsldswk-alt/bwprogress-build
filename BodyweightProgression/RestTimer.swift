import AudioToolbox
import SwiftUI
import UIKit
import UserNotifications

@MainActor
final class RestTimer: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    struct Countdown {
        let id = "rest.\(UUID().uuidString)"
        let startedAt: Date
        let deadline: Date
        let reminders: Set<PremiumFeature>
    }

    @Published private(set) var countdown: Countdown?
    @Published private(set) var authorization: UNAuthorizationStatus?

    private let center = UNUserNotificationCenter.current()
    private var expiry: Task<Void, Never>?
    private var reminderID: String?
    private var scheduled: Set<String> = []
    private var onSchedule: ((PremiumFeature) -> Void)?

    override init() {
        super.init()
        if !Launch.testing { center.delegate = self }
    }

    func start(seconds: Int, reminders: Set<PremiumFeature>, onSchedule: @escaping (PremiumFeature) -> Void) {
        skip()
        let start = Date()
        let next = Countdown(startedAt: start, deadline: start.addingTimeInterval(Double(seconds)), reminders: reminders)
        countdown = next
        reminderID = next.id
        self.onSchedule = onSchedule
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard let self, !Task.isCancelled, self.countdown?.id == next.id else { return }
            self.countdown = nil
            self.expiry = nil
            if !Launch.testing, UIApplication.shared.applicationState == .active,
               Date().timeIntervalSince(next.deadline) < 1 {
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            }
        }
        if !Launch.testing { Task { await schedule(next) } }
    }

    func skip() {
        guard let reminderID else { return }
        expiry?.cancel()
        expiry = nil
        self.countdown = nil
        self.reminderID = nil
        onSchedule = nil
        scheduled.removeAll()
        if !Launch.testing {
            removeReminders(reminderID)
        }
    }

    func refreshAuthorization() async {
        if Launch.testing {
            authorization = .notDetermined
        } else {
            let settings = await center.notificationSettings()
            authorization = settings.authorizationStatus
        }
    }

    func requestAuthorization() async {
        guard !Launch.testing else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        await refreshAuthorization()
        if let countdown { await schedule(countdown) }
    }

    private func schedule(_ next: Countdown) async {
        let settings = await center.notificationSettings()
        guard [UNAuthorizationStatus.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus)
        else { return }
        await schedule(next, at: next.deadline, feature: nil)
        if next.reminders.contains(.earlyReminder) {
            await schedule(next, at: next.deadline.addingTimeInterval(-10), feature: .earlyReminder)
        }
        if next.reminders.contains(.repeatReminder) {
            await schedule(next, at: next.deadline.addingTimeInterval(30), feature: .repeatReminder)
        }
    }

    private func schedule(_ next: Countdown, at date: Date, feature: PremiumFeature?) async {
        let remaining = date.timeIntervalSinceNow
        let id = feature.map { "\(next.id).\($0.rawValue)" } ?? next.id
        guard countdown?.id == next.id, remaining > 0, scheduled.insert(id).inserted else { return }
        let content = UNMutableNotificationContent()
        content.title = L.t(feature == .earlyReminder ? "premium.reminder.soon" : "rest.notification.title")
        content.body = L.t(feature == .earlyReminder ? "premium.reminder.prepare" : "rest.notification.body")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            if reminderID == next.id {
                if let feature { onSchedule?(feature) }
            } else {
                center.removePendingNotificationRequests(withIdentifiers: [id])
                center.removeDeliveredNotifications(withIdentifiers: [id])
            }
        } catch {
            scheduled.remove(id)
        }
    }

    private func removeReminders(_ id: String) {
        let ids = [id, "\(id).earlyReminder", "\(id).repeatReminder"]
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}
