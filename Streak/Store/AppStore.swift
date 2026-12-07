//  AppStore.swift — état de l'app, sauvegarde JSON dans l'App Group, synchro widgets
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI
import WidgetKit

struct StoreData: Codable {
    var version = 1
    var habits: [Habit] = []
    var todos: [Todo] = []
    var sessions: [FocusSession] = []
}

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var habits: [Habit] = []
    @Published private(set) var todos: [Todo] = []
    @Published private(set) var sessions: [FocusSession] = []

    private let fileURL = AppGroup.container.appendingPathComponent("streak-data.json")

    init() {
        load()
    }

    // MARK: Lecture

    var activeHabits: [Habit] {
        habits.filter { !$0.isArchived }.sorted { $0.order < $1.order }
    }

    var archivedHabits: [Habit] {
        habits.filter(\.isArchived).sorted { $0.order < $1.order }
    }

    var categories: [String] {
        Array(Set(activeHabits.map(\.category).filter { !$0.isEmpty })).sorted()
    }

    func habit(_ id: String) -> Habit? { habits.first { $0.id == id } }

    /// Habitudes prévues aujourd'hui (hors "suivi simple").
    var dueToday: [Habit] {
        let today = AppClock.today()
        return activeHabits.filter { !$0.tracking && $0.isScheduledOn(today) }
    }

    var doneTodayCount: Int {
        let today = AppClock.today()
        return dueToday.filter { $0.isCompletedOn(today) || $0.isCoveredOn(today) }.count
    }

    // MARK: Habitudes

    func save(_ habit: Habit) {
        if let index = habits.firstIndex(where: { $0.id == habit.id }) {
            habits[index] = habit
        } else {
            var new = habit
            new.order = (habits.map(\.order).max() ?? -1) + 1
            habits.append(new)
        }
        persist()
    }

    func delete(_ habitId: String) {
        habits.removeAll { $0.id == habitId }
        persist()
    }

    func setArchived(_ habitId: String, _ archived: Bool) {
        mutate(habitId) { $0.archivedAt = archived ? Date() : nil }
    }

    func moveHabits(from source: IndexSet, to destination: Int) {
        var ordered = activeHabits
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, habit) in ordered.enumerated() {
            if let i = habits.firstIndex(where: { $0.id == habit.id }) { habits[i].order = index }
        }
        persist()
    }

    func toggle(_ habitId: String, on date: Date = AppClock.today()) {
        mutate(habitId) { $0.toggle(on: date) }
    }

    func add(_ habitId: String, _ delta: Double, on date: Date = AppClock.today()) {
        mutate(habitId) { $0.add(delta, on: date) }
    }

    func setCount(_ habitId: String, _ value: Double, on date: Date = AppClock.today()) {
        mutate(habitId) { $0.setCount(value, on: date) }
    }

    /// Action principale du bouton d'une habitude.
    func primaryAction(_ habit: Habit, on date: Date = AppClock.today()) {
        if habit.kind == .quantitative {
            add(habit.id, habit.incrementAmount, on: date)
        } else {
            toggle(habit.id, on: date)
        }
    }

    private func mutate(_ habitId: String, _ change: (inout Habit) -> Void) {
        guard let index = habits.firstIndex(where: { $0.id == habitId }) else { return }
        change(&habits[index])
        persist()
    }

    // MARK: Tâches

    func save(_ todo: Todo) {
        if let index = todos.firstIndex(where: { $0.id == todo.id }) {
            todos[index] = todo
        } else {
            todos.append(todo)
        }
        persist()
    }

    func deleteTodo(_ id: String) {
        todos.removeAll { $0.id == id }
        persist()
    }

    func toggleTodo(_ id: String) {
        guard let index = todos.firstIndex(where: { $0.id == id }) else { return }
        todos[index].done.toggle()
        todos[index].doneAt = todos[index].done ? Date() : nil
        persist()
    }

    // MARK: Focus

    func record(_ session: FocusSession) {
        guard session.seconds >= 60 else { return }
        sessions.append(session)
        // Crédite l'habitude liée.
        if let index = habits.firstIndex(where: { $0.id == session.habitId }) {
            let day = session.countedOn
            if habits[index].kind == .quantitative && habits[index].countsMinutes {
                habits[index].add(Double(session.seconds / 60), on: day)
            } else if habits[index].kind == .positive && session.completed && !habits[index].isCompletedOn(day) {
                habits[index].toggle(on: day)
            }
        }
        persist()
    }

    func deleteSession(_ id: String) {
        sessions.removeAll { $0.id == id }
        persist()
    }

    // MARK: Sauvegarde / import

    func exportData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(StoreData(habits: habits, todos: todos, sessions: sessions))
    }

    func importData(_ data: Data) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let imported = try decoder.decode(StoreData.self, from: data)
        habits = imported.habits
        todos = imported.todos
        sessions = imported.sessions
        persist()
    }

    func eraseAll() {
        habits = []
        todos = []
        sessions = []
        persist()
    }

    private func load() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: fileURL),
              let stored = try? decoder.decode(StoreData.self, from: data)
        else { return }
        habits = stored.habits
        todos = stored.todos
        sessions = stored.sessions
    }

    private func persist() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(StoreData(habits: habits, todos: todos, sessions: sessions))
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("Sauvegarde impossible : \(error)")
        }
        refreshExternal()
    }

    /// Met à jour widgets et rappels.
    func refreshExternal() {
        WidgetSync.sync(habits: activeHabits, todos: todos, sessions: sessions)
        NotificationService.reschedule(habits: activeHabits, todos: todos)
    }

    // MARK: Actions venues des widgets

    private func readWidgetQueue() -> [String] {
        guard let raw = AppGroup.defaults?.string(forKey: Shared.queueKey),
              let data = raw.data(using: .utf8)
        else { return [] }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String] ?? []
    }

    /// Applique les coches faites depuis les widgets (file "pending_actions").
    func drainWidgetActions() {
        let queue = readWidgetQueue()
        guard !queue.isEmpty else {
            refreshExternal()
            return
        }
        AppGroup.defaults?.removeObject(forKey: Shared.queueKey)

        for raw in queue {
            guard let components = URLComponents(string: raw) else { continue }
            let query = Dictionary(
                (components.queryItems ?? []).map { ($0.name, $0.value ?? "") },
                uniquingKeysWith: { _, last in last })

            if let todoId = query["todoId"] {
                if let index = todos.firstIndex(where: { $0.id == todoId }) {
                    todos[index].done.toggle()
                    todos[index].doneAt = todos[index].done ? Date() : nil
                }
                continue
            }
            guard let habitId = query["habitId"],
                  let index = habits.firstIndex(where: { $0.id == habitId }),
                  let day = DayMath.parse(query["day"] ?? "")
            else { continue }

            var habit = habits[index]
            let target = max(1, habit.perDayTarget)
            switch habit.kind {
            case .quantitative:
                habit.add(Double(query["delta"] ?? "") ?? habit.incrementAmount, on: day)
            case .negative:
                habit.toggle(on: day)
            case .positive:
                // Même règle que Optimistic.mutate dans le widget.
                if habit.count(on: day) < target {
                    habit.setCount(target, on: day)
                } else {
                    habit.setCount(0, on: day)
                }
            }
            habits[index] = habit
        }
        persist()
    }
}
