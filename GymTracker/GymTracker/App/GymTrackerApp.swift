import SwiftUI
import SwiftData

@main
struct GymTrackerApp: App {
    @State private var state = AppState()
    @State private var timer = RestTimer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(state)
                .environment(timer)
                .onAppear { RestTimer.requestPermission() }
        }
        .modelContainer(for: [WorkoutSession.self, SetLog.self, DailyLog.self, WeeklyCheckIn.self])
    }
}

struct RootView: View {
    @Query(sort: \WorkoutSession.date) private var sessions: [WorkoutSession]
    @Environment(\.scenePhase) private var scenePhase

    /// Change dès qu'une séance est terminée ou supprimée : on met alors les widgets à jour.
    private var widgetKey: String {
        let done = sessions.filter(\.finished)
        return "\(done.count)-\(done.last?.date.timeIntervalSince1970 ?? 0)"
    }

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Aujourd'hui", systemImage: "dumbbell") }
            HistoryView()
                .tabItem { Label("Historique", systemImage: "calendar") }
            MoreView()
                .tabItem { Label("Plus", systemImage: "ellipsis") }
        }
        .tint(.orange)
        .task(id: widgetKey) { WidgetSync.push(sessions) }
        .onChange(of: scenePhase) { _, phase in
            // Au passage en arrière-plan, on s'assure que les widgets ont le dernier état.
            if phase != .active { WidgetSync.push(sessions) }
        }
    }
}
