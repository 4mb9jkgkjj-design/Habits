//  FocusLiveActivity.swift — Live Activity / Dynamic Island du minuteur
//  Version native de ios/Runner/FocusLiveActivity.swift (sans Flutter).
//  Based on Streak by InlitX — GPL-3.0-only.

import ActivityKit
import Foundation

enum FocusLiveActivity {
    static func show(habitId: String, state: FocusAttributes.ContentState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let content = ActivityContent(state: state, staleDate: nil)
        if let current = Activity<FocusAttributes>.activities.first {
            Task { await current.update(content) }
            return
        }
        _ = try? Activity.request(
            attributes: FocusAttributes(habitId: habitId), content: content, pushType: nil)
    }

    static func end() {
        for activity in Activity<FocusAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
