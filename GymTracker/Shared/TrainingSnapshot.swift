import Foundation

/// Résumé des entraînements partagé entre l'app et les widgets (via l'App Group).
struct TrainingSnapshot: Codable, Equatable {
    /// Dates des séances terminées.
    var sessions: [Date]
    /// Séance proposée pour la prochaine fois ("Upper", "Push"…).
    var nextTitle: String
    /// Nombre de séances prévues par semaine.
    var weeklyGoal: Int
    var updated: Date

    /// Identifiant de l'App Group, lu dans l'Info.plist (réglage APP_GROUP_ID du projet).
    static let appGroup: String =
        (Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String).flatMap { $0.hasPrefix("group.") ? $0 : nil }
        ?? "group.com.streetlifting.gymtracker"

    /// Vrai si l'app est bien signée avec l'App Group : sinon les widgets ne voient pas l'historique.
    static var isSharedStorageAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) != nil
    }
    private static let key = "trainingSnapshot"

    static let empty = TrainingSnapshot(
        sessions: [],
        nextTitle: "Upper",
        weeklyGoal: 5,
        updated: .distantPast)

    private static var store: UserDefaults? { UserDefaults(suiteName: appGroup) }

    /// Fichier JSON dans le conteneur partagé : plus fiable que UserDefaults entre l'app et l'extension.
    private static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("training-snapshot.json")
    }

    /// Instantané partagé, ou nil si rien n'a pu être lu (App Group absent ou app jamais ouverte).
    static func loadShared() -> TrainingSnapshot? {
        let decoder = JSONDecoder()
        if let url = fileURL, let data = try? Data(contentsOf: url),
           let snapshot = try? decoder.decode(TrainingSnapshot.self, from: data) {
            return snapshot
        }
        if let data = store?.data(forKey: key),
           let snapshot = try? decoder.decode(TrainingSnapshot.self, from: data) {
            return snapshot
        }
        return nil
    }

    static func load() -> TrainingSnapshot { loadShared() ?? .empty }

    /// Enregistre l'instantané. Renvoie false si le conteneur partagé est inaccessible.
    @discardableResult
    func save() -> Bool {
        guard let data = try? JSONEncoder().encode(self) else { return false }
        Self.store?.set(data, forKey: Self.key)
        guard let url = Self.fileURL else { return false }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    // MARK: Lecture

    /// Index 0 = lundi … 6 = dimanche.
    static func weekdayIndex(_ date: Date) -> Int {
        (TrainingStats.calendar.component(.weekday, from: date) + 5) % 7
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
