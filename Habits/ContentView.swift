//  ContentView.swift
//  Cible : Habits

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: HabitStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            Group {
                if store.habits.isEmpty {
                    ContentUnavailableView {
                        Label("Aucune habitude", systemImage: "checklist")
                    } description: {
                        Text("Ajoute ta première habitude avec le bouton +.")
                    } actions: {
                        Button("Ajouter une habitude") { showingAdd = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    habitList
                }
            }
            .navigationTitle("Habitudes")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !store.habits.isEmpty { EditButton() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAdd = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                HabitDetailView(habitID: id)
            }
            .sheet(isPresented: $showingAdd) {
                HabitFormView { store.add($0) }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.reload() }
        }
    }

    private var habitList: some View {
        List {
            Section {
                TodayProgressView(done: store.completedToday, total: store.habits.count)
            }
            Section("Aujourd'hui") {
                ForEach(store.habits) { habit in
                    NavigationLink(value: habit.id) {
                        HabitRow(habit: habit) { store.toggle(habit) }
                    }
                }
                .onDelete { store.delete(at: $0) }
                .onMove { store.move(from: $0, to: $1) }
            }
        }
    }
}

// MARK: - Progression du jour

struct TodayProgressView: View {
    let done: Int
    let total: Int

    private var progress: Double { total == 0 ? 0 : Double(done) / Double(total) }

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(.quaternary, lineWidth: 8)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(.green, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring, value: progress)
                Text("\(Int(progress * 100))%")
                    .font(.caption.bold())
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text(done == total ? "Tout est fait ! 🎉" : "Continue comme ça")
                    .font(.headline)
                Text("\(done) sur \(total) habitudes faites aujourd'hui")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Ligne d'habitude

struct HabitRow: View {
    let habit: Habit
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: habit.isCompleted() ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(habit.color.color)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.success, trigger: habit.isCompleted())

            Text(habit.emoji).font(.title2)

            VStack(alignment: .leading, spacing: 4) {
                Text(habit.name)
                    .font(.body.weight(.medium))
                    .strikethrough(habit.isCompleted(), color: .secondary)
                HStack(spacing: 4) {
                    ForEach(Day.lastDays(7), id: \.self) { day in
                        Circle()
                            .fill(habit.isCompleted(on: day) ? habit.color.color : Color.secondary.opacity(0.2))
                            .frame(width: 8, height: 8)
                    }
                }
            }

            Spacer()

            if habit.currentStreak > 0 {
                Label("\(habit.currentStreak)", systemImage: "flame.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    ContentView()
        .environmentObject(HabitStore())
}
