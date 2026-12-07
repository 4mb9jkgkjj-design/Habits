//  StreakApp.swift — point d'entrée de l'app (remplace main.dart / Runner Flutter)
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI
import UserNotifications

@main
struct StreakApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var focus = FocusTimer()
    @StateObject private var router = Router()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.appearance) private var appearance = 0

    init() {
        UNUserNotificationCenter.current().delegate = NotificationHandler.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(focus)
                .environmentObject(router)
                .preferredColorScheme(appearance == 1 ? .light : appearance == 2 ? .dark : nil)
                .tint(Brand.primary)
                .onAppear {
                    focus.store = store
                    NotificationHandler.shared.attach(router)
                }
                .onOpenURL { router.handle($0) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.drainWidgetActions() }
        }
    }
}

/// Ouvre la bonne page quand on touche une notification.
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotificationHandler()

    @MainActor private weak var router: Router?
    @MainActor private var pending: URL?

    @MainActor func attach(_ router: Router) {
        self.router = router
        if let pending {
            router.handle(pending)
            self.pending = nil
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let raw = response.notification.request.content.userInfo["url"] as? String
        completionHandler()
        guard let raw, let url = URL(string: raw) else { return }
        Task { @MainActor in
            if let router = self.router { router.handle(url) } else { self.pending = url }
        }
    }
}

/// Navigation entre onglets et liens profonds streak://open?…
@MainActor
final class Router: ObservableObject {
    enum Tab: Hashable { case habits, todos, focus, stats, settings }

    @Published var tab: Tab = .habits
    @Published var habitPath: [String] = []
    @Published var focusHabitId: String?
    @Published var autoStartFocus = false

    func handle(_ url: URL) {
        guard url.scheme == "streak" else { return }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let query = Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { _, b in b })

        if let id = query["habit"] {
            tab = .habits
            habitPath = [id]
        } else if let id = query["focus"] {
            focusHabitId = id
            tab = .focus
        } else if let page = query["page"] {
            switch page {
            case "stats": tab = .stats
            case "todos": tab = .todos
            case "focusStart":
                autoStartFocus = true
                tab = .focus
            case "focusPage": tab = .focus
            default: tab = .habits
            }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var router: Router

    var body: some View {
        TabView(selection: $router.tab) {
            HomeScreen()
                .tabItem { Label("Habitudes", systemImage: "flame.fill") }
                .tag(Router.Tab.habits)
            TodosScreen()
                .tabItem { Label("Tâches", systemImage: "checklist") }
                .tag(Router.Tab.todos)
            FocusScreen()
                .tabItem { Label("Focus", systemImage: "timer") }
                .tag(Router.Tab.focus)
            StatsScreen()
                .tabItem { Label("Stats", systemImage: "chart.bar.fill") }
                .tag(Router.Tab.stats)
            SettingsScreen()
                .tabItem { Label("Réglages", systemImage: "gearshape.fill") }
                .tag(Router.Tab.settings)
        }
    }
}
