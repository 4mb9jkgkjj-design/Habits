import ActivityKit
import Foundation

/// Pilote la Live Activity (écran verrouillé + Dynamic Island) de la séance en cours.
enum LiveWorkout {
    private static var activities: [Activity<WorkoutActivityAttributes>] {
        Activity<WorkoutActivityAttributes>.activities
    }

    /// Démarre (ou reprend) l'activité de cette séance. Termine celles d'autres séances.
    static func start(session: WorkoutSession, restStart: Date?, restEnd: Date?) {
        for activity in activities where activity.attributes.startedAt != session.date {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        if activities.contains(where: { $0.attributes.startedAt == session.date }) {
            update(session: session, restStart: restStart, restEnd: restEnd)
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = WorkoutActivityAttributes(title: session.day.title,
                                                   symbol: session.day.symbol,
                                                   startedAt: session.date)
        let content = ActivityContent(state: state(for: session, restStart: restStart, restEnd: restEnd),
                                      staleDate: nil)
        do {
            _ = try Activity<WorkoutActivityAttributes>.request(attributes: attributes, content: content, pushType: nil)
        } catch {
            print("Live Activity indisponible : \(error.localizedDescription)")
        }
    }

    static func update(session: WorkoutSession, restStart: Date?, restEnd: Date?) {
        let content = ActivityContent(state: state(for: session, restStart: restStart, restEnd: restEnd),
                                      staleDate: nil)
        for activity in activities where activity.attributes.startedAt == session.date {
            Task { await activity.update(content) }
        }
    }

    static func endAll() {
        for activity in activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    private static func state(for session: WorkoutSession, restStart: Date?, restEnd: Date?) -> WorkoutActivityAttributes.ContentState {
        let sets = session.orderedSets
        let current = sets.first { !$0.done } ?? sets.last
        let restIsLive = (restEnd ?? .distantPast) > .now
        return WorkoutActivityAttributes.ContentState(
            exercise: current?.exerciseName ?? session.day.title,
            doneSets: sets.filter(\.done).count,
            totalSets: sets.count,
            restStart: restIsLive ? restStart : nil,
            restEnd: restIsLive ? restEnd : nil)
    }
}
