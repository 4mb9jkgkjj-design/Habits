//  WidgetSync.swift — écrit les données lues par les widgets
//  Port de lib/services/home_widget_service.dart et todos_widget_service.dart
//  (même format JSON, pour réutiliser tel quel le code Swift des widgets d'origine).
//  Based on Streak by InlitX — GPL-3.0-only.

import UIKit
import WidgetKit

@MainActor
enum WidgetSync {
    private static let weekDays = 7
    private static let windowDays = 14
    private static let heatmapWeeks = 53
    private static var iconCache: [String: String] = [:]

    static func sync(habits: [Habit], todos: [Todo], sessions: [FocusSession]) {
        Shared.write(Shared.stringsKey, strings)
        Shared.write(Shared.habitsKey, encodeHabits(habits, sessions: sessions))
        Shared.write(Shared.todosKey, encodeTodos(todos))
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Habitudes

    private static func encodeHabits(_ listed: [Habit], sessions: [FocusSession]) -> [String: Any] {
        let today = AppClock.today()
        let window = (0..<windowDays).map { DayMath.add(today, days: $0 - (weekDays - 1)) }
        let weekStart = AppClock.weekStart
        let weekOffset = weekDays - 1 - (DayMath.weekday(today) - weekStart + 7) % 7

        let levelDays = heatmapDays(today)
        let habits: [[String: Any]] = listed.map { habit in
            var item: [String: Any] = [:]
            item["id"] = habit.id
            item["name"] = habit.name
            item["description"] = habit.description
            item["iconData"] = iconData(habit.icon)
            item["iconTintable"] = true
            item["color"] = habit.colorARGB
            item["completions"] = window.map { habit.isCompletedOn($0) }
            item["kind"] = habit.kind.rawValue
            item["focusOnly"] = false
            item["streak"] = habit.currentStreak
            item["best"] = habit.longestStreak
            item["tracking"] = habit.tracking
            item["perDayTarget"] = max(1.0, habit.perDayTarget)
            item["clock"] = habit.countsMinutes
            item["incrementAmount"] = habit.incrementAmount
            item["counts"] = window.map { habit.count(on: $0) }
            let created = DayMath.midnight(habit.createdAt)
            item["scheduled"] = window.map { day -> Bool in
                habit.isScheduledOn(day) && (DayMath.midnight(day) >= created || habit.isCompletedOn(day))
            }
            item["heatmap"] = levelDays.map { habit.level(on: $0) }
            return item
        }

        let todayKey = DayMath.key(today)
        let days: [[String: Any]] = window.map { day in
            var item: [String: Any] = [:]
            item["key"] = DayMath.key(day)
            item["label"] = narrowLabel(day)
            item["short"] = label("EEE", day)
            item["isToday"] = DayMath.key(day) == todayKey
            return item
        }

        let counted = listed.filter { !$0.tracking }
        let due = counted.filter { $0.isScheduledOn(today) }
        let finished = due.filter { $0.isCompletedOn(today) || $0.isCoveredOn(today) }
        let week = Array(window.prefix(weekDays))
        var weekDone = 0
        for habit in counted {
            weekDone += week.filter { habit.isCompletedOn($0) }.count
        }

        var summary: [String: Any] = [:]
        summary["doneToday"] = finished.count
        summary["ratio"] = due.isEmpty ? 0.0 : Double(finished.count) / Double(due.count)
        summary["total"] = due.count
        summary["bestStreak"] = counted.map(\.currentStreak).max() ?? 0
        summary["weekDone"] = weekDone

        var root: [String: Any] = [:]
        root["habits"] = habits
        root["days"] = days
        root["weekOffset"] = weekOffset
        root["todayKey"] = todayKey
        root["dateLabel"] = label("d MMM", today)
        root["weekdayLabel"] = label("EEEE", today)
        root["dayCutoff"] = AppClock.cutoffHour
        root["heatmap"] = overallHeatmap(counted, today: today)
        root["focus"] = ["": focusTotals(sessions, today: today, weekStart: weekStart)]
        root["fallbackIconData"] = iconData("chart.bar.fill")
        root["summary"] = summary
        root["timestamp"] = Int(Date().timeIntervalSince1970 * 1000)
        return root
    }

    static func heatmapDays(_ today: Date) -> [Date] {
        let start = DayMath.add(
            DayMath.startOfWeek(today, weekStart: AppClock.weekStart), days: -7 * (heatmapWeeks - 1))
        return (0..<(heatmapWeeks * 7)).map { DayMath.add(start, days: $0) }
    }

    static func overallHeatmap(_ habits: [Habit], today: Date) -> [Int] {
        let tracked = habits.filter { $0.kind != .negative }
        return heatmapDays(today).map { day in
            if day > today { return -1 }
            let active = tracked.filter { day >= DayMath.midnight($0.startedAt) }
            if active.isEmpty { return 0 }
            let done = active.filter { $0.isCompletedOn(day) }.count
            if done == 0 { return 0 }
            return min(4, max(1, Int(ceil(Double(done) / Double(active.count) * 4))))
        }
    }

    /// [aujourd'hui, semaine, mois, série de jours, 7 derniers jours…] en secondes.
    static func focusTotals(_ sessions: [FocusSession], today: Date, weekStart: Weekday) -> [Int] {
        var sums = Array(repeating: 0, count: 11)
        let todayIndex = DayMath.epochDay(today)
        let weekIndex = DayMath.epochDay(DayMath.startOfWeek(today, weekStart: weekStart))
        let month = DayMath.calendar.dateComponents([.year, .month], from: today)
        var days = Set<Int>()
        for session in sessions where session.seconds > 0 {
            let day = session.countedOn
            let epoch = DayMath.epochDay(day)
            days.insert(epoch)
            if epoch == todayIndex { sums[0] += session.seconds }
            if epoch - weekIndex >= 0 && epoch - weekIndex < 7 { sums[1] += session.seconds }
            if DayMath.calendar.dateComponents([.year, .month], from: day) == month { sums[2] += session.seconds }
            let back = todayIndex - epoch
            if back >= 0 && back < 7 { sums[10 - back] += session.seconds }
        }
        var cursor = days.contains(todayIndex) ? todayIndex : todayIndex - 1
        while days.contains(cursor) {
            sums[3] += 1
            cursor -= 1
        }
        return sums
    }

    // MARK: Tâches

    private static func encodeTodos(_ todos: [Todo]) -> [String: Any] {
        let today = AppClock.today()
        let pending = todos.filter { !$0.done }.sorted(by: TodoOrder.pending).prefix(40)
        let doneToday = todos
            .filter { $0.done && $0.doneAt.map(DayMath.midnight) == today }
            .prefix(10)
        return [
            "epochDay": DayMath.epochDay(today),
            "todos": (Array(pending) + Array(doneToday)).map { todo -> [String: Any] in
                var item: [String: Any] = [
                    "id": todo.id,
                    "title": todo.title,
                    "day": todo.dueEpochDay ?? -1,
                    "priority": todo.priority.rawValue,
                ]
                if todo.done { item["done"] = true }
                if let minutes = todo.minutes { item["minutes"] = minutes }
                return item
            },
        ]
    }

    // MARK: Libellés

    private static let locale = Locale(identifier: "fr_FR")

    private static func narrowLabel(_ day: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        let symbols = formatter.veryShortWeekdaySymbols ?? ["D", "L", "M", "M", "J", "V", "S"]
        return symbols[DayMath.calendar.component(.weekday, from: day) - 1]
    }

    private static func label(_ format: String, _ day: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(format)
        let text = formatter.string(from: day).replacingOccurrences(of: ".", with: "")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    private static let strings: [String: String] = [
        "no_habits": "Aucune habitude\nTouche pour ouvrir Streak",
        "no_data": "Pas encore de données\nOuvre Streak pour synchroniser",
        "open_to_sync": "Ouvre Streak pour synchroniser",
        "activity": "Activité",
        "today_progress": "Aujourd'hui  {done}/{total}",
        "done_today": "faites aujourd'hui",
        "today": "Aujourd'hui",
        "this_week": "Cette semaine",
        "last_days": "{count} derniers jours",
        "week_done": "{done}/{total} cette semaine",
        "today_done": "{done}/{total} aujourd'hui",
        "streak_days": "Jours de série",
        "focus_today": "Focus aujourd'hui",
        "focus_start": "Démarrer",
        "label_month": "Mois",
        "label_week": "Semaine",
        "label_best": "Record",
        "todos_open": "Tâches  {count}",
        "todos_empty": "Rien à faire 🎉",
        "best_streak": "Record : {streak}",
    ]

    // MARK: Icônes

    /// Rend un SF Symbol en PNG blanc (base64), teinté ensuite par le widget.
    private static func iconData(_ name: String) -> String {
        if let cached = iconCache[name] { return cached }
        let config = UIImage.SymbolConfiguration(pointSize: 64, weight: .semibold)
        guard let symbol = UIImage(systemName: HabitIcons.symbol(name), withConfiguration: config)?
            .withTintColor(.white, renderingMode: .alwaysOriginal)
        else { return "" }
        let renderer = UIGraphicsImageRenderer(size: symbol.size)
        let png = renderer.pngData { _ in symbol.draw(at: .zero) }
        let encoded = png.base64EncodedString()
        iconCache[name] = encoded
        return encoded
    }
}

enum TodoOrder {
    /// En retard, puis aujourd'hui, à venir, sans date ; puis priorité et heure.
    static func pending(_ a: Todo, _ b: Todo) -> Bool {
        let da = a.dueEpochDay ?? Int.max, db = b.dueEpochDay ?? Int.max
        if da != db { return da < db }
        if a.priority != b.priority { return a.priority.rawValue > b.priority.rawValue }
        let ma = a.minutes ?? Int.max, mb = b.minutes ?? Int.max
        if ma != mb { return ma < mb }
        return a.createdAt < b.createdAt
    }
}
