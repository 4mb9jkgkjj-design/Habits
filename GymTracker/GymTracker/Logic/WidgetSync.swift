import Foundation
import WidgetKit

/// Envoie le résumé des séances aux widgets.
enum WidgetSync {
    @discardableResult
    static func push(_ sessions: [WorkoutSession]) -> Bool {
        let snapshot = TrainingSnapshot(
            sessions: sessions.filter(\.finished).map(\.date),
            nextTitle: Program.nextSession(after: sessions).title,
            weeklyGoal: Program.sessions.count,
            updated: .now)
        let saved = snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
        return saved
    }
}
