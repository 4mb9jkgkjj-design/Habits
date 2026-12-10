import Foundation

/// Résumé des entraînements partagé entre l'app et les widgets (via l'App Group).
struct TrainingSnapshot: Codable, Equatable {
    /// Dates des séances terminées.
    var sessions: [Date]
    /// Programme de la semaine, du lundi au dimanche ("Repos" les jours off).
    var planTitles: [String]
    var planSymbols: [String]
    /// Nombre de séances prévues par semaine.
    var weeklyGoal: Int
    var updated: Date

    static let appGroup = "group.com.streetlifting.gymtracker"
    private static let key = "trainingSnapshot"

    static let empty = TrainingSnapshot(
        sessions: [],
        planTitles: ["Upper", "Lower", "Repos", "Push", "Pull", "Legs", "Repos"],
        planSymbols: Array(repeating: "dumbbell.fill", count: 7),
        weeklyGoal: 5,
        updated: .distantPast)

    private static var store: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func load() -> TrainingSnapshot {
        guard let data = store?.data(forKey: key),
              let snapshot = try? JSONDecoder().decode(TrainingSnapshot.self, from: data) else { return .empty }
        return snapshot
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        Self.store?.set(data, forKey: Self.key)
    }

    // MARK: Lecture

    /// Index 0 = lundi … 6 = dimanche.
    static func weekdayIndex(_ date: Date) -> Int {
        (TrainingStats.calendar.component(.weekday, from: date) + 5) % 7
    }

    func planTitle(for date: Date) -> String {
        let i = Self.weekdayIndex(date)
        return planTitles.indices.contains(i) ? planTitles[i] : "Repos"
    }

    func planSymbol(for date: Date) -> String {
        let i = Self.weekdayIndex(date)
        return planSymbols.indices.contains(i) ? planSymbols[i] : "dumbbell.fill"
    }

    func trained(on date: Date) -> Bool {
        sessions.contains { TrainingStats.calendar.isDate($0, inSameDayAs: date) }
    }
}

/// Une case de la grille d'historique (un jour).
struct HeatCell: Hashable, Identifiable {
    let date: Date
    let count: Int
    let isFuture: Bool
    let isToday: Bool
    var id: Date { date }
}

/// Calculs communs à l'app et aux widgets.
enum TrainingStats {
    /// Calendrier ISO : la semaine commence le lundi.
    static var calendar: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.locale = Locale(identifier: "fr_FR")
        c.timeZone = .current
        return c
    }

    /// Nombre de séances dans la même semaine / le même mois / la même année que `ref`.
    static func count(_ dates: [Date], in component: Calendar.Component, of ref: Date = .now) -> Int {
        guard let interval = calendar.dateInterval(of: component, for: ref) else { return 0 }
        return dates.filter { interval.contains($0) }.count
    }

    /// Semaines consécutives avec au moins une séance (la semaine en cours compte si elle en a déjà une).
    static func weekStreak(_ dates: [Date], now: Date = .now) -> Int {
        let c = calendar
        let weeks = Set(dates.compactMap { c.dateInterval(of: .weekOfYear, for: $0)?.start })
        guard var cursor = c.dateInterval(of: .weekOfYear, for: now)?.start else { return 0 }
        if !weeks.contains(cursor) {
            guard let previous = c.date(byAdding: .weekOfYear, value: -1, to: cursor) else { return 0 }
            cursor = previous
        }
        var streak = 0
        while weeks.contains(cursor) {
            streak += 1
            guard let previous = c.date(byAdding: .weekOfYear, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    /// Grille d'historique : `weeks` colonnes de 7 jours (lundi → dimanche), la dernière est la semaine en cours.
    static func heatmap(_ dates: [Date], weeks: Int, now: Date = .now) -> [[HeatCell]] {
        let c = calendar
        let counts = Dictionary(grouping: dates) { c.startOfDay(for: $0) }.mapValues(\.count)
        guard weeks > 0, let thisWeek = c.dateInterval(of: .weekOfYear, for: now)?.start else { return [] }
        let today = c.startOfDay(for: now)
        return (0..<weeks).reversed().map { back in
            let start = c.date(byAdding: .weekOfYear, value: -back, to: thisWeek) ?? thisWeek
            return (0..<7).map { offset in
                let day = c.startOfDay(for: c.date(byAdding: .day, value: offset, to: start) ?? start)
                return HeatCell(date: day, count: counts[day] ?? 0, isFuture: day > today, isToday: day == today)
            }
        }
    }

    static let weekdayLetters = ["L", "M", "M", "J", "V", "S", "D"]
}
