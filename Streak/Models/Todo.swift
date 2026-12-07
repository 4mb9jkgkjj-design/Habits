//  Todo.swift — port réduit de lib/features/todos/data/todo.dart
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI

enum TodoPriority: Int, Codable, CaseIterable, Identifiable {
    case none, low, medium, high
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .none: "Aucune"
        case .low: "Basse"
        case .medium: "Moyenne"
        case .high: "Haute"
        }
    }

    /// Mêmes couleurs que TodosView.priorities dans le widget.
    var color: Color? {
        switch self {
        case .none: nil
        case .low: Color(argb: 0xFF3B82F6)
        case .medium: Color(argb: 0xFFF59E0B)
        case .high: Color(argb: 0xFFEF4444)
        }
    }
}

struct Todo: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var title: String
    var notes: String = ""
    var done: Bool = false
    /// Jour d'échéance (minuit local).
    var due: Date?
    /// Heure d'échéance, en minutes depuis minuit.
    var minutes: Int?
    var priority: TodoPriority = .none
    var remind: Bool = false
    var createdAt: Date = Date()
    var doneAt: Date?

    var dueEpochDay: Int? { due.map(DayMath.epochDay) }

    var dueDate: Date? {
        guard let due else { return nil }
        guard let minutes else { return due }
        return DayMath.calendar.date(byAdding: .minute, value: minutes, to: DayMath.midnight(due))
    }

    var isOverdue: Bool {
        guard !done, let day = dueEpochDay else { return false }
        return day < DayMath.epochDay(AppClock.today())
    }

    var timeLabel: String? {
        minutes.map { String(format: "%02d:%02d", $0 / 60, $0 % 60) }
    }
}

struct FocusSession: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var habitId: String
    var label: String = ""
    var targetMinutes: Int
    var seconds: Int
    var completed: Bool
    var startedAt: Date

    /// Jour auquel la session compte (avec l'heure de bascule).
    var countedOn: Date { AppClock.today(startedAt) }
}
