//  HabitDetailView.swift
//  Cible : Habits

import SwiftUI

struct HabitDetailView: View {
    @EnvironmentObject private var store: HabitStore
    @Environment(\.dismiss) private var dismiss
    let habitID: UUID

    @State private var showingEdit = false
    @State private var showingDeleteAlert = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        if let habit = store.habit(with: habitID) {
            List {
                Section {
                    HStack {
                        Text(habit.emoji).font(.system(size: 48))
                        Text(habit.name).font(.title2.bold())
                    }
                }

                Section("Statistiques") {
                    HStack {
                        StatView(value: habit.currentStreak, label: "Série actuelle", icon: "flame.fill", color: .orange)
                        StatView(value: habit.bestStreak, label: "Record", icon: "trophy.fill", color: .yellow)
                        StatView(value: habit.totalCompletions, label: "Total", icon: "checkmark", color: habit.color.color)
                    }
                }

                Section {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(Day.lastDays(35), id: \.self) { day in
                            let done = habit.isCompleted(on: day)
                            Button {
                                store.toggle(habit, on: day)
                            } label: {
                                Text(day.formatted(.dateTime.day()))
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 34)
                                    .background(done ? habit.color.color : Color.secondary.opacity(0.15),
                                                in: RoundedRectangle(cornerRadius: 8))
                                    .foregroundStyle(done ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("35 derniers jours")
                } footer: {
                    Text("Touche un jour pour le cocher ou le décocher.")
                }

                Section {
                    Button("Supprimer l'habitude", role: .destructive) {
                        showingDeleteAlert = true
                    }
                }
            }
            .navigationTitle(habit.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Modifier") { showingEdit = true }
            }
            .sheet(isPresented: $showingEdit) {
                HabitFormView(habit: habit) { store.update($0) }
            }
            .alert("Supprimer « \(habit.name) » ?", isPresented: $showingDeleteAlert) {
                Button("Supprimer", role: .destructive) {
                    store.delete(habit)
                    dismiss()
                }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("L'historique sera perdu.")
            }
        } else {
            ContentUnavailableView("Habitude introuvable", systemImage: "questionmark")
        }
    }
}

private struct StatView: View {
    let value: Int
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon).foregroundStyle(color)
            Text("\(value)").font(.title2.bold())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
