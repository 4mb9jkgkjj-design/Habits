//  HabitFormView.swift
//  Cible : Habits

import SwiftUI

/// Formulaire de création / modification d'une habitude.
struct HabitFormView: View {
    @Environment(\.dismiss) private var dismiss

    private let original: Habit?
    private let onSave: (Habit) -> Void

    @State private var name: String
    @State private var emoji: String
    @State private var color: HabitColor

    private let suggestedEmojis = ["💧", "🏃", "📚", "🧘", "🥗", "😴", "✍️", "🎸", "💊", "🧹", "📵", "🚶"]

    init(habit: Habit? = nil, onSave: @escaping (Habit) -> Void) {
        self.original = habit
        self.onSave = onSave
        _name = State(initialValue: habit?.name ?? "")
        _emoji = State(initialValue: habit?.emoji ?? "✅")
        _color = State(initialValue: habit?.color ?? .blue)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nom") {
                    TextField("Ex : Boire 2L d'eau", text: $name)
                }

                Section("Emoji") {
                    TextField("Emoji", text: $emoji)
                        .onChange(of: emoji) { _, new in
                            // On garde seulement le dernier caractère saisi.
                            if new.count > 1, let last = new.last { emoji = String(last) }
                        }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(suggestedEmojis, id: \.self) { e in
                                Button(e) { emoji = e }
                                    .font(.title2)
                                    .padding(6)
                                    .background(emoji == e ? color.color.opacity(0.25) : .clear,
                                                in: RoundedRectangle(cornerRadius: 8))
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Section("Couleur") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8)) {
                        ForEach(HabitColor.allCases) { c in
                            Circle()
                                .fill(c.color)
                                .frame(width: 30, height: 30)
                                .overlay {
                                    if c == color {
                                        Image(systemName: "checkmark")
                                            .font(.caption.bold())
                                            .foregroundStyle(.white)
                                    }
                                }
                                .onTapGesture { color = c }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(original == nil ? "Nouvelle habitude" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        var habit = original ?? Habit(name: "", emoji: "", color: .blue)
                        habit.name = trimmedName
                        habit.emoji = emoji.isEmpty ? "✅" : emoji
                        habit.color = color
                        onSave(habit)
                        dismiss()
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
    }
}

#Preview {
    HabitFormView { _ in }
}
