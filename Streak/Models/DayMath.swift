//  DayMath.swift — dates, clés de jour et "heure de bascule" (port de date_extensions.dart)
//  Based on Streak by InlitX — GPL-3.0-only.

import Foundation

/// Jours de la semaine au format Dart : 1 = lundi … 7 = dimanche.
typealias Weekday = Int

enum DayMath {
    static var calendar: Calendar { .current }

    private static let utc: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }()

    /// "jj-MM-aaaa", le format utilisé par Streak et par les widgets.
    static func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%02d-%02d-%04d", c.day ?? 1, c.month ?? 1, c.year ?? 2000)
    }

    static func parse(_ key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[2], month: parts[1], day: parts[0]))
    }

    /// Nombre de jours depuis le 1er janvier 1970 (date locale).
    static func epochDay(_ date: Date) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        let midnight = utc.date(from: c) ?? date
        return Int((midnight.timeIntervalSince1970 / 86400).rounded(.down))
    }

    static func epochDay(key: String) -> Int? {
        parse(key).map(epochDay)
    }

    static func date(epochDay: Int) -> Date {
        let utcDate = Date(timeIntervalSince1970: Double(epochDay) * 86400)
        let c = utc.dateComponents([.year, .month, .day], from: utcDate)
        return calendar.date(from: c) ?? utcDate
    }

    static func midnight(_ date: Date) -> Date { calendar.startOfDay(for: date) }

    static func add(_ date: Date, days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: midnight(date)) ?? date
    }

    static func weekday(_ date: Date) -> Weekday {
        (calendar.component(.weekday, from: date) + 5) % 7 + 1
    }

    static func startOfWeek(_ date: Date, weekStart: Weekday) -> Date {
        let back = (weekday(date) - weekStart + 7) % 7
        return add(date, days: -back)
    }

    static func startOfMonth(_ date: Date) -> Date {
        let c = calendar.dateComponents([.year, .month], from: date)
        return calendar.date(from: c) ?? midnight(date)
    }

    static func endOfMonth(_ date: Date) -> Date {
        let start = startOfMonth(date)
        let next = calendar.date(byAdding: .month, value: 1, to: start) ?? start
        return add(next, days: -1)
    }

    static func addMonths(_ date: Date, _ months: Int) -> Date {
        calendar.date(byAdding: .month, value: months, to: date) ?? date
    }
}

/// Horloge de l'app : la journée peut "basculer" jusqu'à 6 h du matin.
enum AppClock {
    static var cutoffHour: Int {
        min(6, max(0, UserDefaults.standard.integer(forKey: SettingsKey.dayCutoff)))
    }

    static var weekStart: Weekday {
        let value = UserDefaults.standard.integer(forKey: SettingsKey.weekStart)
        return value == 7 ? 7 : 1
    }

    static func now() -> Date { Date() }

    /// Minuit du "jour courant" (en tenant compte de l'heure de bascule).
    static func today(_ now: Date = Date()) -> Date {
        let shifted = DayMath.calendar.date(byAdding: .hour, value: -cutoffHour, to: now) ?? now
        return DayMath.midnight(shifted)
    }
}

enum SettingsKey {
    static let appearance = "appearance"
    static let weekStart = "weekStart"
    static let dayCutoff = "dayCutoff"
    static let showArchived = "showArchived"
    static let haptics = "haptics"
}
