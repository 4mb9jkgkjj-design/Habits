//  Habit.swift — port SwiftUI de lib/features/habits/data/habit.dart
//  Based on Streak by InlitX — GPL-3.0-only.
//
//  Port volontairement réduit : pas de vacances, jours de repos, sous-étapes,
//  livres ni "secondes chances". Le calcul des séries suit l'original.

import SwiftUI

enum HabitKind: Int, Codable, CaseIterable, Identifiable {
    case positive, negative, quantitative
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .positive: "À faire"
        case .negative: "À éviter"
        case .quantitative: "Quantité"
        }
    }
}

enum HabitInterval: Int, Codable, CaseIterable, Identifiable {
    case daily, weekly, monthly, weekdays, everyXDays
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .daily: "Chaque jour"
        case .weekly: "Par semaine"
        case .monthly: "Par mois"
        case .weekdays: "Certains jours"
        case .everyXDays: "Tous les X jours"
        }
    }
}

struct Completion: Codable, Hashable {
    var count: Double = 1
    var hour: Int?
    var minute: Int?
}

struct Reminder: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var hour: Int
    var minute: Int

    var label: String { String(format: "%02d:%02d", hour, minute) }
}

struct Habit: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    var icon: String = "target"
    var category: String = ""
    var description: String = ""
    var colorARGB: Int = HabitPalette.defaultColor
    var order: Int = 0

    var kind: HabitKind = .positive
    /// Nombre de fois par jour (positif) ou objectif quotidien (quantité). 0 = n'importe quelle quantité.
    var perDayTarget: Double = 1
    var incrementAmount: Double = 1
    var unitLabel: String = ""
    /// Quantité exprimée en minutes (créditée par les sessions Focus).
    var countsMinutes: Bool = false
    /// Exclu des statistiques du jour (suivi simple).
    var tracking: Bool = false

    var interval: HabitInterval = .daily
    var targetFrequency: Int = 1
    var scheduleWeekdays: [Weekday] = []
    var scheduleEvery: Int = 2
    var scheduleStart: Date?

    var reminders: [Reminder] = []
    var focusMinutes: Int = 25
    var dailyCost: Double = 0

    var createdAt: Date = Date()
    var archivedAt: Date?

    /// Clé = "jj-MM-aaaa".
    var completions: [String: Completion] = [:]

    // MARK: Apparence

    var color: Color { Color(argb: colorARGB) }
    var isArchived: Bool { archivedAt != nil }

    var quantified: Bool { kind == .quantitative || perDayTarget > 1 }
    var hasGoal: Bool { perDayTarget > 0 }

    func amountText(_ value: Double) -> String {
        if countsMinutes { return Format.minutes(value) }
        let text = Amounts.format(value)
        return unitLabel.isEmpty ? text : "\(text) \(unitLabel)"
    }

    // MARK: Planning

    func isScheduledOn(_ date: Date) -> Bool {
        switch interval {
        case .weekdays:
            return scheduleWeekdays.isEmpty || scheduleWeekdays.contains(DayMath.weekday(date))
        case .everyXDays:
            guard scheduleEvery > 0 else { return false }
            let start = DayMath.epochDay(scheduleStart ?? createdAt)
            let day = DayMath.epochDay(date)
            guard day >= start else { return false }
            return (day - start) % scheduleEvery == 0
        case .daily, .weekly, .monthly:
            return true
        }
    }

    var startedAt: Date {
        var first = DayMath.epochDay(createdAt)
        for key in completions.keys {
            if let day = DayMath.epochDay(key: key), day < first { first = day }
        }
        return DayMath.date(epochDay: first)
    }

    // MARK: Réalisation

    func reaches(_ count: Double) -> Bool {
        if kind == .quantitative && !hasGoal { return count > 0 }
        return count >= max(perDayTarget, kind == .quantitative ? 0.0001 : 1)
    }

    func count(on date: Date) -> Double {
        completions[DayMath.key(date)]?.count ?? 0
    }

    func isCompletedOn(_ date: Date) -> Bool {
        let day = DayMath.midnight(date)
        if day > AppClock.today() { return false }
        let entry = completions[DayMath.key(day)]
        if kind != .negative {
            guard let entry else { return false }
            return reaches(entry.count)
        }
        return entry == nil && day >= DayMath.midnight(startedAt)
    }

    func isRelapseOn(_ date: Date) -> Bool {
        kind == .negative && completions[DayMath.key(date)] != nil
    }

    private func doneAhead(of date: Date) -> Bool {
        guard interval == .everyXDays, scheduleEvery > 1 else { return false }
        let floor = DayMath.midnight(startedAt)
        var cursor = DayMath.midnight(date)
        for _ in 1..<scheduleEvery {
            cursor = DayMath.add(cursor, days: -1)
            if cursor < floor { return false }
            if isCompletedOn(cursor) { return true }
            if isScheduledOn(cursor) { return false }
        }
        return false
    }

    func isSatisfiedOn(_ date: Date) -> Bool {
        isCompletedOn(date) || doneAhead(of: date)
    }

    private func periodOf(_ day: Date) -> Int {
        if interval == .weekly {
            return DayMath.epochDay(DayMath.startOfWeek(day, weekStart: AppClock.weekStart))
        }
        let c = DayMath.calendar.dateComponents([.year, .month], from: day)
        return (c.year ?? 0) * 12 + (c.month ?? 0)
    }

    func doneInPeriod(of date: Date) -> Int {
        guard interval == .weekly || interval == .monthly else { return 0 }
        let target = periodOf(DayMath.midnight(date))
        return completions.keys.reduce(0) { total, key in
            guard let day = DayMath.parse(key), isCompletedOn(day), periodOf(day) == target else { return total }
            return total + 1
        }
    }

    /// Jour "couvert" : objectif hebdo/mensuel déjà atteint, ou fait en avance.
    func isCoveredOn(_ date: Date) -> Bool {
        let day = DayMath.midnight(date)
        if day > AppClock.today() || day < DayMath.midnight(startedAt) { return false }
        if interval == .weekly || interval == .monthly {
            if isCompletedOn(day) { return false }
            return doneInPeriod(of: day) >= targetFrequency
        }
        return isScheduledOn(day) && !isCompletedOn(day) && doneAhead(of: day)
    }

    var isDoneForNow: Bool {
        if kind == .negative { return false }
        let now = AppClock.today()
        return !isScheduledOn(now) || isCompletedOn(now) || isCoveredOn(now)
    }

    private func countInRange(_ start: Date, _ end: Date) -> Int {
        var count = 0
        var day = DayMath.midnight(start)
        while day <= end {
            if isCompletedOn(day) { count += 1 }
            day = DayMath.add(day, days: 1)
        }
        return count
    }

    // MARK: Séries

    var currentStreak: Int {
        let floor = DayMath.midnight(startedAt)
        let today = AppClock.today()

        if kind == .negative {
            var cursor = today
            var streak = 0
            while cursor >= floor, isCompletedOn(cursor) {
                streak += 1
                cursor = DayMath.add(cursor, days: -1)
            }
            return streak
        }
        if completions.isEmpty { return 0 }

        switch interval {
        case .daily:
            var cursor = today
            if !isCompletedOn(cursor) {
                cursor = DayMath.add(cursor, days: -1)
                if !isCompletedOn(cursor) { return 0 }
            }
            var streak = 0
            while cursor >= floor, isCompletedOn(cursor) {
                streak += 1
                cursor = DayMath.add(cursor, days: -1)
            }
            return streak

        case .weekly:
            var first = DayMath.startOfWeek(today, weekStart: AppClock.weekStart)
            var streak = 0
            if countInRange(first, DayMath.add(first, days: 6)) >= targetFrequency { streak += 1 }
            first = DayMath.add(first, days: -7)
            while first >= DayMath.add(floor, days: -6),
                  countInRange(first, DayMath.add(first, days: 6)) >= targetFrequency {
                streak += 1
                first = DayMath.add(first, days: -7)
            }
            return streak

        case .monthly:
            var start = DayMath.startOfMonth(today)
            var streak = 0
            if countInRange(start, DayMath.endOfMonth(start)) >= targetFrequency { streak += 1 }
            start = DayMath.addMonths(start, -1)
            while DayMath.endOfMonth(start) >= floor,
                  countInRange(start, DayMath.endOfMonth(start)) >= targetFrequency {
                streak += 1
                start = DayMath.addMonths(start, -1)
            }
            return streak

        case .weekdays, .everyXDays:
            var cursor = today
            var streak = 0
            while cursor >= floor {
                if isScheduledOn(cursor) {
                    if isSatisfiedOn(cursor) {
                        streak += 1
                    } else if cursor != today {
                        break
                    }
                }
                cursor = DayMath.add(cursor, days: -1)
            }
            return streak
        }
    }

    var longestStreak: Int {
        let floor = DayMath.midnight(startedAt)
        let today = AppClock.today()
        guard floor <= today else { return 0 }

        switch (kind, interval) {
        case (.negative, _), (_, .daily):
            var best = 0, run = 0
            var day = floor
            while day <= today {
                if isCompletedOn(day) { run += 1; best = max(best, run) } else { run = 0 }
                day = DayMath.add(day, days: 1)
            }
            return best

        case (_, .weekly):
            var start = DayMath.startOfWeek(floor, weekStart: AppClock.weekStart)
            var best = 0, run = 0
            while start <= today {
                if countInRange(start, DayMath.add(start, days: 6)) >= targetFrequency { run += 1 } else { run = 0 }
                best = max(best, run)
                start = DayMath.add(start, days: 7)
            }
            return best

        case (_, .monthly):
            var start = DayMath.startOfMonth(floor)
            var best = 0, run = 0
            while start <= today {
                if countInRange(start, DayMath.endOfMonth(start)) >= targetFrequency { run += 1 } else { run = 0 }
                best = max(best, run)
                start = DayMath.addMonths(start, 1)
            }
            return best

        case (_, .weekdays), (_, .everyXDays):
            var best = 0, run = 0
            var day = floor
            while day <= today {
                if isScheduledOn(day) {
                    if isSatisfiedOn(day) { run += 1; best = max(best, run) } else if day != today { run = 0 }
                }
                day = DayMath.add(day, days: 1)
            }
            return best
        }
    }

    // MARK: Statistiques

    /// Progression d'un jour entre 0 et 1.
    func dayValue(_ date: Date) -> Double {
        let day = DayMath.midnight(date)
        if day < DayMath.midnight(startedAt) || day > AppClock.today() { return 0 }
        if kind == .negative { return isRelapseOn(day) ? 0 : 1 }
        let target = perDayTarget
        let count = count(on: day)
        if target <= 0 { return count > 0 ? 1 : 0 }
        return min(1, max(0, count / target))
    }

    /// "Force" de l'habitude : moyenne pondérée (demi-vie 12 jours) sur 90 jours.
    var strength: Double {
        if completions.isEmpty && kind != .negative { return 0 }
        let today = AppClock.today()
        let floor = DayMath.midnight(startedAt)
        var score = 0.0, norm = 0.0
        for i in 0..<90 {
            let day = DayMath.add(today, days: -i)
            if day < floor { break }
            if !isScheduledOn(day) || isCoveredOn(day) { continue }
            let weight = pow(0.5, Double(i) / 12)
            norm += weight
            score += weight * dayValue(day)
        }
        return norm == 0 ? 0 : min(1, max(0, score / norm))
    }

    var consistency: Int { Int((strength * 100).rounded()) }

    var totalDone: Double {
        completions.values.reduce(0) { total, entry in
            if kind == .quantitative { return total + entry.count }
            return reaches(entry.count) ? total + 1 : total
        }
    }

    var cleanDays: Int {
        guard kind == .negative else { return 0 }
        let floor = DayMath.epochDay(startedAt)
        let today = DayMath.epochDay(AppClock.today())
        let span = today - floor + 1
        guard span > 0 else { return 0 }
        let relapses = completions.keys.compactMap(DayMath.epochDay(key:)).filter { $0 >= floor && $0 <= today }.count
        return span - relapses
    }

    var moneySaved: Double { kind == .negative ? Double(cleanDays) * dailyCost : 0 }

    /// Intensité 0…4 pour les cartes de chaleur (-1 = futur).
    func level(on date: Date) -> Int {
        let day = DayMath.midnight(date)
        if day > AppClock.today() { return -1 }
        if day < DayMath.midnight(startedAt) { return 0 }
        if kind == .negative { return isRelapseOn(day) ? 0 : 4 }
        let count = count(on: day)
        if count <= 0 { return 0 }
        let target = perDayTarget <= 0 ? 1 : perDayTarget
        return min(4, max(1, Int(ceil(count / target * 4))))
    }

    // MARK: Modifications (port de completion_ops.dart)

    /// Coche / décoche un jour (positif), ou marque un écart (à éviter).
    mutating func toggle(on date: Date) {
        let key = DayMath.key(date)
        switch kind {
        case .negative:
            if completions[key] != nil { completions[key] = nil } else { completions[key] = stamped(1) }
        case .positive:
            if isCompletedOn(date) {
                completions[key] = nil
            } else if perDayTarget > 1 {
                add(1, on: date)
            } else {
                completions[key] = stamped(max(1, perDayTarget))
            }
        case .quantitative:
            if isCompletedOn(date) {
                completions[key] = nil
            } else {
                setCount(hasGoal ? perDayTarget : incrementAmount, on: date)
            }
        }
    }

    /// Ajoute une quantité (peut être négative).
    mutating func add(_ delta: Double, on date: Date) {
        setCount(count(on: date) + delta, on: date)
    }

    mutating func setCount(_ value: Double, on date: Date) {
        let key = DayMath.key(date)
        let rounded = (value * 100).rounded() / 100
        if rounded <= 0 {
            completions[key] = nil
        } else {
            var entry = completions[key] ?? stamped(0)
            entry.count = rounded
            completions[key] = entry
        }
    }

    private func stamped(_ count: Double) -> Completion {
        let c = DayMath.calendar.dateComponents([.hour, .minute], from: Date())
        return Completion(count: count, hour: c.hour, minute: c.minute)
    }
}

extension Color {
    var argb: Int {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> Int { Int((min(1, max(0, v)) * 255).rounded()) }
        return (byte(a) << 24) | (byte(r) << 16) | (byte(g) << 8) | byte(b)
    }
}

enum Format {
    static func minutes(_ value: Double) -> String {
        let total = Int(value.rounded())
        let h = total / 60, m = total % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m)"
    }

    static func clock(_ seconds: Int) -> String {
        let total = max(0, seconds)
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    static func duration(seconds: Int) -> String {
        let minutes = seconds / 60
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }
}
