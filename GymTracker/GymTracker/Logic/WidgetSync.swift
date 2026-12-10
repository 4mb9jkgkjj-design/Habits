import Foundation
import WidgetKit

/// Envoie le résumé des séances aux widgets.
enum WidgetSync {
    static func push(_ sessions: [WorkoutSession]) {
        let plan = Program.weekPlan
        let snapshot = TrainingSnapshot(
            sessions: sessions.filter(\.finished).map(\.date),
            planTitles: plan.map { $0.type.title },
            planSymbols: plan.map { $0.type.symbol },
            weeklyGoal: plan.filter { $0.type != .rest }.count,
            updated: .now)
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
