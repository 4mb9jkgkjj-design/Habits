import Foundation
import ActivityKit

/// Live Activity d'une séance en cours (écran verrouillé + Dynamic Island).
struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Exercice en cours.
        var exercise: String
        var doneSets: Int
        var totalSets: Int
        /// Repos en cours (début → fin), nil s'il n'y en a pas.
        var restStart: Date?
        var restEnd: Date?

        var progress: Double { totalSets > 0 ? Double(doneSets) / Double(totalSets) : 0 }

        /// Intervalle de repos valide (début strictement avant la fin), sinon nil.
        var rest: ClosedRange<Date>? {
            guard let s = restStart, let e = restEnd, s < e else { return nil }
            return s...e
        }
    }

    /// "Upper", "Push"…
    var title: String
    var symbol: String
    var startedAt: Date
}
