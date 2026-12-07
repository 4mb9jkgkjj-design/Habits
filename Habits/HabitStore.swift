//  HabitStore.swift
//  Cible : Habits

import SwiftUI

@MainActor
final class HabitStore: ObservableObject {
    @Published private(set) var habits: [Habit] = []

    init() {
        reload()
    }

    /// Relit les données (utile quand une habitude a été cochée depuis le widget).
    func reload() {
        habits = HabitStorage.load()
    }

    func habit(with id: UUID) -> Habit? {
        habits.first { $0.id == id }
    }

    var completedToday: Int {
        habits.filter { $0.isCompleted() }.count
    }

    func add(_ habit: Habit) {
        habits.append(habit)
        persist()
    }

    func update(_ habit: Habit) {
        guard let index = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        habits[index] = habit
        persist()
    }

    func toggle(_ habit: Habit, on date: Date = .now) {
        guard let index = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        habits[index].toggle(on: date)
        persist()
    }

    func delete(_ habit: Habit) {
        habits.removeAll { $0.id == habit.id }
        persist()
    }

    func delete(at offsets: IndexSet) {
        habits.remove(atOffsets: offsets)
        persist()
    }

    func move(from source: IndexSet, to destination: Int) {
        habits.move(fromOffsets: source, toOffset: destination)
        persist()
    }

    private func persist() {
        HabitStorage.save(habits)
    }
}
