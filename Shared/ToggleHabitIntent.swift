//  ToggleHabitIntent.swift
//  ⚠️ Cible : Habits + HabitsWidgetExtension
//
//  Action lancée quand on touche une habitude directement dans le widget (iOS 17+).

import AppIntents
import WidgetKit

struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Cocher une habitude"
    static let description = IntentDescription("Marque une habitude comme faite (ou non) aujourd'hui.")

    @Parameter(title: "Habitude")
    var habitID: String

    init() {}

    init(habitID: UUID) {
        self.habitID = habitID.uuidString
    }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: habitID) {
            HabitStorage.toggle(habitID: id)
        }
        return .result()
    }
}
