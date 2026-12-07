//  Habit.swift
//  ⚠️ Cible : Habits + HabitsWidgetExtension (cocher les deux dans "Target Membership")

import SwiftUI

/// Couleurs disponibles pour une habitude.
enum HabitColor: String, Codable, CaseIterable, Identifiable {
    case blue, green, orange, pink, purple, red, teal, yellow

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .blue: .blue
        case .green: .green
        case .orange: .orange
        case .pink: .pink
        case .purple: .purple
        case .red: .red
        case .teal: .teal
        case .yellow: .yellow
        }
    }
}

/// Une habitude et les jours où elle a été faite.
struct Habit: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var emoji: String
    var color: HabitColor
    /// Jours complétés, au format "aaaa-MM-jj".
    var completedDays: Set<String> = []
    var createdAt: Date = .now

    func isCompleted(on date: Date = .now) -> Bool {
        completedDays.contains(Day.key(date))
    }

    mutating func toggle(on date: Date = .now) {
        let key = Day.key(date)
        if completedDays.contains(key) {
            completedDays.remove(key)
        } else {
            completedDays.insert(key)
        }
    }

    /// Série en cours (si aujourd'hui n'est pas encore coché, on compte jusqu'à hier).
    var currentStreak: Int {
        let cal = Day.calendar
        var day = Date.now
        if !isCompleted(on: day) {
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        var count = 0
        while isCompleted(on: day) {
            count += 1
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    /// Meilleure série de jours consécutifs.
    var bestStreak: Int {
        let dates = completedDays.compactMap(Day.date(from:)).sorted()
        var best = 0
        var current = 0
        var previous: Date?
        for date in dates {
            if let previous,
               Day.calendar.dateComponents([.day], from: previous, to: date).day == 1 {
                current += 1
            } else {
                current = 1
            }
            best = max(best, current)
            previous = date
        }
        return best
    }

    var totalCompletions: Int { completedDays.count }

    /// Données d'exemple (aperçus Xcode et galerie de widgets).
    static let samples: [Habit] = {
        let today = Day.key(.now)
        return [
            Habit(name: "Boire 2L d'eau", emoji: "💧", color: .blue, completedDays: [today]),
            Habit(name: "Sport", emoji: "🏃", color: .orange),
            Habit(name: "Lire 20 min", emoji: "📚", color: .purple, completedDays: [today]),
            Habit(name: "Méditer", emoji: "🧘", color: .teal),
        ]
    }()
}

/// Utilitaires de dates.
enum Day {
    static var calendar: Calendar { .current }

    static func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(from key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// Les `count` derniers jours, du plus ancien à aujourd'hui.
    static func lastDays(_ count: Int, until date: Date = .now) -> [Date] {
        (0..<count).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: date)
        }
    }
}
