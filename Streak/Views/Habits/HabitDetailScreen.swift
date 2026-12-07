//  HabitDetailScreen.swift — fiche d'une habitude (port de habit_details_page.dart / habit_stats_page.dart)
//  Based on Streak by InlitX — GPL-3.0-only.

import Charts
import SwiftUI

struct HabitDetailScreen: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss
    let habitId: String

    @State private var showingEdit = false
    @State private var confirmDelete = false
    @State private var month = DayMath.startOfMonth(AppClock.today())
    @State private var amountDay: Date?

    var body: some View {
        if let habit = store.habit(habitId) {
            ScrollView {
                VStack(spacing: 16) {
                    header(habit)
                    tiles(habit)
                    SectionCard(title: "Calendrier") {
                        MonthCalendar(habit: habit, month: $month) { day in
                            if habit.kind == .quantitative { amountDay = day } else { store.toggle(habit.id, on: day) }
                        }
                    }
                    SectionCard(title: "Année") {
                        YearHeatmap(levels: WidgetSync.heatmapDays(AppClock.today()).map(habit.level(on:)),
                                    color: habit.color)
                    }
                    SectionCard(title: "12 dernières semaines") {
                        WeeklyChart(habit: habit)
                    }
                    actions(habit)
                }
                .padding()
            }
            .background(Color.canvas)
            .navigationTitle(habit.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Modifier") { showingEdit = true }
            }
            .sheet(isPresented: $showingEdit) { HabitFormScreen(habit: habit) }
            .sheet(item: Binding(get: { amountDay.map(IdentifiedDay.init) }, set: { amountDay = $0?.day })) { item in
                AmountSheet(habit: habit, day: item.day)
            }
            .confirmationDialog("Supprimer « \(habit.name) » et tout son historique ?",
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) {
                    store.delete(habit.id)
                    dismiss()
                }
            }
        } else {
            ContentUnavailableView("Habitude introuvable", systemImage: "questionmark.circle")
        }
    }

    private func header(_ habit: Habit) -> some View {
        HStack(spacing: 14) {
            HabitGlyph(habit: habit, size: 60)
            VStack(alignment: .leading, spacing: 4) {
                Text(habit.name).font(.title2.bold())
                if !habit.description.isEmpty {
                    Text(habit.description).foregroundStyle(.secondary)
                }
                Text([habit.kind.label, habit.interval.label, habit.category].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private func tiles(_ habit: Habit) -> some View {
        let unit = habit.interval == .weekly ? "sem." : habit.interval == .monthly ? "mois" : "j"
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            StatTile(value: "\(habit.currentStreak) \(unit)", label: "Série actuelle", icon: "flame.fill", color: habit.color)
            StatTile(value: "\(habit.longestStreak) \(unit)", label: "Record", icon: "trophy.fill", color: .yellow)
            StatTile(value: "\(habit.consistency) %", label: "Régularité (90 j)", icon: "waveform.path.ecg", color: Brand.success)
            switch habit.kind {
            case .negative:
                if habit.dailyCost > 0 {
                    StatTile(value: habit.moneySaved.formatted(.currency(code: "EUR")), label: "Économisé",
                             icon: "eurosign.circle.fill", color: .green)
                } else {
                    StatTile(value: "\(habit.cleanDays)", label: "Jours sans écart", icon: "checkmark.shield.fill")
                }
            case .quantitative:
                StatTile(value: habit.amountText(habit.totalDone), label: "Total", icon: "sum")
            case .positive:
                StatTile(value: Amounts.format(habit.totalDone), label: "Fois au total", icon: "checkmark.circle.fill")
            }
        }
    }

    private func actions(_ habit: Habit) -> some View {
        VStack(spacing: 10) {
            Button {
                router.focusHabitId = habit.id
                router.tab = .focus
            } label: {
                Label("Lancer une session Focus (\(habit.focusMinutes) min)", systemImage: "timer")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(habit.color)

            HStack {
                Button {
                    store.setArchived(habit.id, !habit.isArchived)
                    if !habit.isArchived { dismiss() }
                } label: {
                    Label(habit.isArchived ? "Restaurer" : "Archiver", systemImage: "archivebox")
                        .frame(maxWidth: .infinity)
                }
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Supprimer", systemImage: "trash").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)
        }
    }
}

private struct IdentifiedDay: Identifiable {
    let day: Date
    var id: String { DayMath.key(day) }
}

// MARK: - Calendrier mensuel

struct MonthCalendar: View {
    let habit: Habit
    @Binding var month: Date
    let onTap: (Date) -> Void

    private var days: [Date?] {
        let first = DayMath.startOfMonth(month)
        let lead = (DayMath.weekday(first) - AppClock.weekStart + 7) % 7
        let count = DayMath.calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        return Array(repeating: nil, count: lead) + (0..<count).map { DayMath.add(first, days: $0) }
    }

    private var weekdayLabels: [String] {
        let labels = ["L", "M", "M", "J", "V", "S", "D"]
        let shift = AppClock.weekStart - 1
        return Array(labels[shift...] + labels[..<shift])
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Button { month = DayMath.addMonths(month, -1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year()).capitalized).font(.subheadline.bold())
                Spacer()
                Button { month = DayMath.addMonths(month, 1) } label: { Image(systemName: "chevron.right") }
                    .disabled(DayMath.addMonths(month, 1) > AppClock.today())
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                ForEach(weekdayLabels.indices, id: \.self) { i in
                    Text(weekdayLabels[i]).font(.caption2.bold()).foregroundStyle(.secondary)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { item in
                    if let day = item.element {
                        cell(day)
                    } else {
                        Color.clear.frame(height: 34)
                    }
                }
            }
        }
    }

    private func cell(_ day: Date) -> some View {
        let future = day > AppClock.today()
        let done = habit.isCompletedOn(day)
        let covered = habit.isCoveredOn(day)
        let relapse = habit.isRelapseOn(day)
        let isToday = DayMath.key(day) == DayMath.key(AppClock.today())
        let fill: Color = done ? habit.color : covered ? habit.color.opacity(0.3) : Color.secondary.opacity(future ? 0.05 : 0.12)
        return Button { onTap(day) } label: {
            Text(day.formatted(.dateTime.day()))
                .font(.caption.weight(isToday ? .heavy : .semibold))
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay {
                    if relapse {
                        RoundedRectangle(cornerRadius: 9).stroke(Brand.danger, lineWidth: 1.5)
                    } else if isToday {
                        RoundedRectangle(cornerRadius: 9).stroke(habit.color, lineWidth: 1.5)
                    }
                }
                .foregroundStyle(done ? Color.white : future ? Color.secondary : Color.primary)
                .opacity(habit.isScheduledOn(day) ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(future)
    }
}

// MARK: - Graphique hebdomadaire

struct WeeklyChart: View {
    let habit: Habit

    private struct Point: Identifiable {
        let week: Date
        let value: Double
        var id: Date { week }
    }

    private var points: [Point] {
        let thisWeek = DayMath.startOfWeek(AppClock.today(), weekStart: AppClock.weekStart)
        return (0..<12).reversed().map { back in
            let start = DayMath.add(thisWeek, days: -7 * back)
            let days = (0..<7).map { DayMath.add(start, days: $0) }
            let value: Double = habit.kind == .quantitative
                ? days.reduce(0) { $0 + habit.count(on: $1) }
                : Double(days.filter(habit.isCompletedOn).count)
            return Point(week: start, value: value)
        }
    }

    var body: some View {
        Chart(points) { point in
            BarMark(x: .value("Semaine", point.week, unit: .weekOfYear), y: .value("Valeur", point.value))
                .foregroundStyle(habit.color.gradient)
                .cornerRadius(4)
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .weekOfYear, count: 3)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
            }
        }
        .frame(height: 160)
    }
}
