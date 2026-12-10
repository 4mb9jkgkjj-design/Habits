import Foundation
import Observation
import UserNotifications
import UIKit

/// Minuteur de repos entre les séries, avec notification si l'app passe en arrière-plan.
@Observable
final class RestTimer {
    private(set) var endDate: Date?
    private(set) var duration: TimeInterval = 0
    private let notificationId = "rest-timer"

    var isRunning: Bool { endDate.map { $0 > .now } ?? false }
    /// Début du repos en cours (pour la Live Activity).
    var startDate: Date? { endDate.map { $0.addingTimeInterval(-duration) } }

    func start(seconds: Int) {
        duration = TimeInterval(seconds)
        endDate = Date.now.addingTimeInterval(duration)
        scheduleNotification(seconds: seconds)
    }

    func add(_ seconds: Int) {
        guard let end = endDate else { return }
        endDate = end.addingTimeInterval(TimeInterval(seconds))
        duration += TimeInterval(seconds)
        scheduleNotification(seconds: Int(endDate!.timeIntervalSinceNow))
    }

    func stop() {
        endDate = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationId])
    }

    func remaining(at date: Date) -> TimeInterval {
        max(0, (endDate ?? date).timeIntervalSince(date))
    }

    func finishedFeedback() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func scheduleNotification(seconds: Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationId])
        guard seconds > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Repos terminé"
        content.body = "Série suivante — technique propre, 1–2 reps en réserve."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        center.add(UNNotificationRequest(identifier: notificationId, content: content, trigger: trigger))
    }

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
}

func formatDuration(_ t: TimeInterval) -> String {
    let s = Int(t.rounded(.up))
    return String(format: "%d:%02d", s / 60, s % 60)
}
