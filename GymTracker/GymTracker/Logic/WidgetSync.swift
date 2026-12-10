import Foundation
import WidgetKit

/// Envoie le résumé des séances aux widgets.
enum WidgetSync {
    static func push(_ sessions: [WorkoutSession]) {
        let snapshot = TrainingSnapshot(
            sessions: sessions.filter(\.finished).map(\.date),
            nextTitle: Program.nextSession(after: sessions).title,
            weeklyGoal: Program.sessions.count,
            updated: .now)
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
