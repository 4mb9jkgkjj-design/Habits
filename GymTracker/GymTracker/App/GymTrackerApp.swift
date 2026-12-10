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
    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Aujourd'hui", systemImage: "dumbbell.fill") }
            CyclesView()
                .tabItem { Label("Cycles", systemImage: "chart.line.uptrend.xyaxis") }
            TrackingView()
                .tabItem { Label("Suivi", systemImage: "scalemass.fill") }
            StatsView()
                .tabItem { Label("Stats", systemImage: "chart.bar.xaxis") }
            MoreView()
                .tabItem { Label("Plan", systemImage: "list.bullet.rectangle") }
        }
        .tint(.orange)
    }
}
