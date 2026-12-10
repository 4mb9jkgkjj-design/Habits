import SwiftUI
import WidgetKit

@main
struct GymWidgetsBundle: WidgetBundle {
    var body: some Widget {
        WeekWidget()
        HistoryWidget()
        WorkoutLiveActivity()
    }
}
