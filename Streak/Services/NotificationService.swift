//  NotificationService.swift — rappels d'habitudes et de tâches
//  Port simplifié de lib/services/notification_service.dart.
//  Based on Streak by InlitX — GPL-3.0-only.
//
//  Les rappels sont planifiés jour par jour sur une semaine glissante :
//  un rappel n'est pas envoyé si l'habitude est déjà faite ce jour-là
//  (comportement de Streak). iOS limite à 64 notifications en attente.

import UserNotifications

enum NotificationService {
    private static let prefix = "streak."
    private static let limit = 60

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    @MainActor
    static func reschedule(habits: [Habit], todos: [Todo]) {
        var requests: [(Date, UNNotificationRequest)] = []
        let now = Date()
        let today = AppClock.today()

        for habit in habits where !habit.reminders.isEmpty {
            for offset in 0..<7 {
                let day = DayMath.add(today, days: offset)
                guard habit.isScheduledOn(day) else { continue }
                if habit.kind != .negative && (habit.isCompletedOn(day) || habit.isCoveredOn(day)) { continue }
                for reminder in habit.reminders {
                    guard let fire = DayMath.calendar.date(
                        bySettingHour: reminder.hour, minute: reminder.minute, second: 0, of: day),
                        fire > now
                    else { continue }
                    let content = UNMutableNotificationContent()
                    content.title = habit.name
                    content.body = habit.kind == .negative
                        ? "Tiens bon, garde ta série 💪"
                        : (habit.currentStreak > 0
                            ? "🔥 Série de \(habit.currentStreak) — ne la casse pas !"
                            : "C'est le moment de t'y mettre.")
                    content.sound = .default
                    content.userInfo = ["url": "streak://open?habit=\(habit.id)"]
                    requests.append((fire, request("\(prefix)h.\(habit.id).\(reminder.id).\(offset)", content, fire)))
                }
            }
        }

        for todo in todos where todo.remind && !todo.done {
            guard let fire = todo.dueDate, todo.minutes != nil, fire > now else { continue }
            let content = UNMutableNotificationContent()
            content.title = todo.title
            content.body = "Tâche prévue à \(todo.timeLabel ?? "")"
            content.sound = .default
            content.userInfo = ["url": "streak://open?page=todos"]
            requests.append((fire, request("\(prefix)t.\(todo.id)", content, fire)))
        }

        let selected = requests.sorted { $0.0 < $1.0 }.prefix(limit).map(\.1)
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let ours = pending.map(\.identifier).filter { $0.hasPrefix(prefix) && !$0.hasPrefix(prefix + "focus") }
            center.removePendingNotificationRequests(withIdentifiers: ours)
            for request in selected { center.add(request) }
        }
    }

    private static func request(_ id: String, _ content: UNNotificationContent, _ date: Date) -> UNNotificationRequest {
        let parts = DayMath.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    // MARK: Fin de session Focus

    static func scheduleFocusEnd(at date: Date, title: String) {
        let content = UNMutableNotificationContent()
        content.title = "Session terminée ✅"
        content.body = title.isEmpty ? "Bravo, fais une pause." : "\(title) — bravo, fais une pause."
        content.sound = .default
        content.userInfo = ["url": "streak://open?page=focusPage"]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: prefix + "focus", content: content, trigger: trigger))
    }

    static func cancelFocusEnd() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [prefix + "focus"])
    }
}
