import Foundation
import SwiftData

@Model
final class WorkoutSession {
    var date: Date
    var dayRaw: String
    var finished: Bool
    var sternumPain: Bool
    var notes: String
    @Relationship(deleteRule: .cascade, inverse: \SetLog.session)
    var sets: [SetLog] = []

    init(date: Date = .now, day: DayType) {
        self.date = date
        self.dayRaw = day.rawValue
        self.finished = false
        self.sternumPain = false
        self.notes = ""
    }

    var day: DayType { DayType(rawValue: dayRaw) ?? .rest }

    var orderedSets: [SetLog] {
        sets.sorted { ($0.exerciseOrder, $0.index) < ($1.exerciseOrder, $1.index) }
    }

    /// Exercices de la séance, dans l'ordre
    var exerciseIds: [String] {
        var seen = Set<String>()
        return orderedSets.compactMap { seen.insert($0.exerciseId).inserted ? $0.exerciseId : nil }
    }

    func sets(for exerciseId: String) -> [SetLog] {
        orderedSets.filter { $0.exerciseId == exerciseId }
    }

    var tonnage: Double {
        sets.filter(\.done).reduce(0) { $0 + $1.weight * Double($1.reps) }
    }

    var doneSetsCount: Int { sets.filter(\.done).count }
}

@Model
final class SetLog {
    var exerciseId: String
    var exerciseName: String
    var exerciseOrder: Int
    var index: Int
    /// Charge en kg (pour tractions / dips : lest ajouté)
    var weight: Double
    var reps: Int
    var targetMin: Int
    var targetMax: Int
    var done: Bool
    var session: WorkoutSession?

    init(exercise: Exercise, order: Int, index: Int, weight: Double, reps: Int, targetMin: Int, targetMax: Int) {
        self.exerciseId = exercise.id
        self.exerciseName = exercise.name
        self.exerciseOrder = order
        self.index = index
        self.weight = weight
        self.reps = reps
        self.targetMin = targetMin
        self.targetMax = targetMax
        self.done = false
    }
}

/// Journal quotidien : pesée du matin, alimentation, récupération.
@Model
final class DailyLog {
    @Attribute(.unique) var day: Date
    var weight: Double?
    var waist: Double?
    var kcal: Int?
    var protein: Int?
    var sleepHours: Double?
    var waterLiters: Double?
    var creatine: Bool

    init(day: Date) {
        self.day = Calendar.current.startOfDay(for: day)
        self.creatine = false
    }
}

/// Bilan hebdomadaire (section 9 du programme).
@Model
final class WeeklyCheckIn {
    var weekStart: Date
    var avgWeight: Double?
    var waist: Double?
    var maxPullups: Int?
    var bestPullupSet: String
    var dips: String
    var avgSleep: Double?
    var avgKcal: Int?
    var notes: String

    init(weekStart: Date) {
        self.weekStart = weekStart
        self.bestPullupSet = ""
        self.dips = ""
        self.notes = ""
    }

    var shareText: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "fr_FR")
        df.dateStyle = .medium
        func o<T>(_ v: T?, _ f: (T) -> String) -> String { v.map(f) ?? "—" }
        return """
        Bilan hebdomadaire — semaine du \(df.string(from: weekStart))
        • Poids moyen : \(o(avgWeight) { "\($0.kg) kg" })
        • Tour de taille : \(o(waist) { "\($0.kg) cm" })
        • Tractions strictes max : \(o(maxPullups) { "\($0)" })
        • Meilleure série de tractions : \(bestPullupSet.isEmpty ? "—" : bestPullupSet)
        • Dips lestés : \(dips.isEmpty ? "—" : dips)
        • Sommeil moyen : \(o(avgSleep) { "\($0.kg) h" })
        • Calories moyennes : \(o(avgKcal) { "\($0) kcal" })
        \(notes.isEmpty ? "" : "Notes : \(notes)")
        """
    }
}
