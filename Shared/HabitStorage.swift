//  HabitStorage.swift
//  ⚠️ Cible : Habits + HabitsWidgetExtension
//
//  Les données sont stockées dans un "App Group" pour que l'app ET le widget
//  lisent / écrivent les mêmes habitudes.

import Foundation
import WidgetKit

enum HabitStorage {
    /// 👉 Remplace par TON identifiant d'App Group (le même dans les deux cibles).
    static let appGroupID = "group.com.tonnom.habits"

    private static let key = "habits.v1"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static func load() -> [Habit] {
        guard let data = defaults.data(forKey: key),
              let habits = try? JSONDecoder().decode([Habit].self, from: data)
        else { return [] }
        return habits
    }

    static func save(_ habits: [Habit]) {
        if let data = try? JSONEncoder().encode(habits) {
            defaults.set(data, forKey: key)
        }
        // Rafraîchit le widget dès qu'une donnée change.
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func toggle(habitID: UUID, on date: Date = .now) {
        var habits = load()
        guard let index = habits.firstIndex(where: { $0.id == habitID }) else { return }
        habits[index].toggle(on: date)
        save(habits)
    }
}
