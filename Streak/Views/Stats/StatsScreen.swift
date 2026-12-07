//  StatsScreen.swift — statistiques globales (port réduit de lib/features/statistics)
//  Based on Streak by InlitX — GPL-3.0-only.

import Charts
import SwiftUI

struct StatsScreen: View {
    @EnvironmentObject private var store: AppStore

    private var counted: [Habit] { store.activeHabits.filter { !$0.tracking } }

    var body: some View {
        NavigationStack {
            ScrollView {
                if store.activeHabits.isEmpty {
                    ContentUnavailableView("Pas encore de statistiques", systemImage: "chart.bar",
                                           description: Text("Crée une habitude pour voir tes progrès ici."))
                        .padding(.top, 80)
                } else {
                    VStack(spacing: 16) {
                        tiles
                        SectionCard(title: "Activité sur un an") {
                            YearHeatmap(levels: WidgetSync.overallHeatmap(counted, today: AppClock.today()),
                                        color: Brand.primary)
                        }
                        SectionCard(title: "Taux de réussite — 30 jours") { rateChart }
                        SectionCard(title: "Par jour de la semaine") { weekdayChart }
                        SectionCard(title: "Régularité par habitude") { ranking }
                    }
                    .padding()
                }
            }
            .background(Color.canvas)
            .navigationTitle("Statistiques")
        }
    }

    // MARK: Tuiles

    private var tiles: some View {
        let total = store.activeHabits.reduce(0) { $0 + $1.completions.count }
        let focusSeconds = store.sessions.reduce(0) { $0 + $1.seconds }
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            StatTile(value: "\(store.doneTodayCount)/\(store.dueToday.count)", label: "Aujourd'hui",
                     icon: "checkmark.circle.fill", color: Brand.success)
            StatTile(value: "\(perfectStreak) j", label: "Journées parfaites d'affilée", icon: "star.fill", color: .yellow)
            StatTile(value: "\(store.activeHabits.map(\.currentStreak).max() ?? 0)", label: "Meilleure série en cours",
                     icon: "flame.fill", color: .orange)
            StatTile(value: "\(store.activeHabits.map(\.longestStreak).max() ?? 0)", label: "Record absolu",
                     icon: "trophy.fill", color: .yellow)
            StatTile(value: "\(total)", label: "Jours cochés au total", icon: "sum")
            StatTile(value: Format.duration(seconds: focusSeconds), label: "Temps de Focus", icon: "timer")
        }
    }

    private func dayRate(_ day: Date) -> Double? {
        let due = counted.filter { $0.kind != .negative && $0.isScheduledOn(day) && day >= DayMath.midnight($0.startedAt) }
        guard !due.isEmpty else { return nil }
        let done = due.filter { $0.isCompletedOn(day) || $0.isCoveredOn(day) }.count
        return Double(done) / Double(due.count)
    }

    private var perfectStreak: Int {
        var day = AppClock.today()
        if (dayRate(day) ?? 0) < 1 { day = DayMath.add(day, days: -1) }
        var streak = 0
        while let rate = dayRate(day), rate >= 1 {
            streak += 1
            day = DayMath.add(day, days: -1)
        }
        return streak
    }

    // MARK: Graphiques

    private struct RatePoint: Identifiable {
        let day: Date
        let rate: Double
        var id: Date { day }
    }

    private var rateChart: some View {
        let today = AppClock.today()
        let points = (0..<30).reversed().compactMap { back -> RatePoint? in
            let day = DayMath.add(today, days: -back)
            return dayRate(day).map { RatePoint(day: day, rate: $0 * 100) }
        }
        return Chart(points) { point in
            AreaMark(x: .value("Jour", point.day, unit: .day), y: .value("Taux", point.rate))
                .foregroundStyle(Brand.primary.opacity(0.15).gradient)
                .interpolationMethod(.catmullRom)
            LineMark(x: .value("Jour", point.day, unit: .day), y: .value("Taux", point.rate))
                .foregroundStyle(Brand.primary)
                .interpolationMethod(.catmullRom)
        }
        .chartYScale(domain: 0...100)
        .chartYAxis {
            AxisMarks(values: [0, 50, 100]) { value in
                AxisGridLine()
                AxisValueLabel { Text("\(value.as(Int.self) ?? 0) %") }
            }
        }
        .frame(height: 170)
    }

    private struct WeekdayPoint: Identifiable {
        let label: String
        let rate: Double
        var id: String { label }
    }

    private var weekdayChart: some View {
        let today = AppClock.today()
        var sums = Array(repeating: 0.0, count: 7)
        var counts = Array(repeating: 0, count: 7)
        for back in 0..<84 {
            let day = DayMath.add(today, days: -back)
            if let rate = dayRate(day) {
                sums[DayMath.weekday(day) - 1] += rate
                counts[DayMath.weekday(day) - 1] += 1
            }
        }
        let labels = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"]
        let points = (0..<7).map { WeekdayPoint(label: labels[$0], rate: counts[$0] == 0 ? 0 : sums[$0] / Double(counts[$0]) * 100) }
        return Chart(points) { point in
            BarMark(x: .value("Jour", point.label), y: .value("Taux", point.rate))
                .foregroundStyle(Brand.primary.gradient)
                .cornerRadius(5)
        }
        .chartYScale(domain: 0...100)
        .frame(height: 150)
    }

    private var ranking: some View {
        VStack(spacing: 12) {
            ForEach(store.activeHabits.sorted { $0.consistency > $1.consistency }) { habit in
                NavigationLink {
                    HabitDetailScreen(habitId: habit.id)
                } label: {
                    HStack(spacing: 10) {
                        HabitGlyph(habit: habit, size: 32)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(habit.name).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                                Spacer()
                                Text("\(habit.consistency) %").font(.subheadline.bold()).foregroundStyle(.primary)
                            }
                            ProgressView(value: habit.strength).tint(habit.color)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}
