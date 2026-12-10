import SwiftUI
import SwiftData

/// Combien de fois et quand tu t'es entraîné.
struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    @State private var month: Date = TrainingStats.calendar.dateInterval(of: .month, for: .now)?.start ?? .now

    private var dates: [Date] { sessions.filter(\.finished).map(\.date) }

    private var monthSessions: [WorkoutSession] {
        guard let interval = TrainingStats.calendar.dateInterval(of: .month, for: month) else { return [] }
        return sessions.filter { interval.contains($0.date) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 0) {
                        Counter(value: TrainingStats.count(dates, in: .weekOfYear), label: "Semaine")
                        Counter(value: TrainingStats.count(dates, in: .month), label: "Mois")
                        Counter(value: TrainingStats.count(dates, in: .year), label: "Année")
                        Counter(value: TrainingStats.weekStreak(dates), label: "Sem. de suite")
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HistoryGrid(grid: TrainingStats.heatmap(dates, weeks: 26))
                            .padding(.vertical, 6)
                    }
                    .defaultScrollAnchor(.trailing)
                } header: {
                    Text("6 derniers mois")
                } footer: {
                    Text("\(dates.count) séance\(dates.count > 1 ? "s" : "") au total")
                }

                Section {
                    MonthCalendar(month: $month, dates: dates)
                        .padding(.vertical, 6)
                }

                Section(listTitle) {
                    if monthSessions.isEmpty {
                        Text("Aucune séance ce mois-ci.").foregroundStyle(.secondary)
                    }
                    ForEach(monthSessions) { s in
                        NavigationLink(value: s) { SessionRow(session: s) }
                    }
                    .onDelete { idx in
                        let list = monthSessions
                        for i in idx {
                            if !list[i].finished { LiveWorkout.endAll() }
                            context.delete(list[i])
                        }
                        try? context.save()
                    }
                }
            }
            .navigationTitle("Historique")
            .navigationDestination(for: WorkoutSession.self) { WorkoutView(session: $0) }
        }
    }

    private var listTitle: String {
        let n = monthSessions.count
        return n == 0 ? "" : "\(n) séance\(n > 1 ? "s" : "") en \(monthName)"
    }

    private var monthName: String {
        month.formatted(.dateTime.month(.wide).locale(Locale(identifier: "fr_FR")))
    }
}

private struct Counter: View {
    let value: Int
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(.title, design: .rounded).weight(.bold))
                .monospacedDigit()
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Une colonne par semaine, une case par jour (lundi en haut).
struct HistoryGrid: View {
    let grid: [[HeatCell]]
    private let cell: CGFloat = 14
    private let spacing: CGFloat = 4

    var body: some View {
        HStack(alignment: .top, spacing: spacing) {
            VStack(spacing: spacing) {
                ForEach(0..<7, id: \.self) { i in
                    Text(i % 2 == 0 ? TrainingStats.weekdayLetters[i] : "")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .frame(width: 10, height: cell)
                }
            }
            ForEach(Array(grid.enumerated()), id: \.offset) { _, week in
                VStack(spacing: spacing) {
                    ForEach(week) { day in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(day.isFuture ? Color.clear
                                  : day.count > 0 ? Color.orange : Color.secondary.opacity(0.15))
                            .overlay(RoundedRectangle(cornerRadius: 3)
                                .stroke(Color.primary.opacity(day.isToday ? 0.7 : 0), lineWidth: 1))
                            .frame(width: cell, height: cell)
                    }
                }
            }
        }
    }
}

/// Calendrier du mois : les jours entraînés sont pleins.
struct MonthCalendar: View {
    @Binding var month: Date
    let dates: [Date]

    private let cal = TrainingStats.calendar
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        let trained = Set(dates.map { cal.startOfDay(for: $0) })
        VStack(spacing: 12) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "fr_FR"))).capitalized)
                    .font(.headline)
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
                    .disabled(isCurrentMonth)
            }
            .buttonStyle(.borderless)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(0..<7, id: \.self) { i in
                    Text(TrainingStats.weekdayLetters[i])
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        let done = trained.contains(day)
                        let today = cal.isDateInToday(day)
                        Text("\(cal.component(.day, from: day))")
                            .font(.subheadline.monospacedDigit().weight(done ? .semibold : .regular))
                            .foregroundStyle(done ? Color.white : (day > .now ? Color.secondary : Color.primary))
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(done ? Color.orange : Color.clear))
                            .overlay(Circle().stroke(Color.primary.opacity(today ? 0.7 : 0), lineWidth: 1.2))
                    } else {
                        Color.clear.frame(height: 32)
                    }
                }
            }
        }
    }

    private var isCurrentMonth: Bool { cal.isDate(month, equalTo: .now, toGranularity: .month) }

    /// Jours du mois, précédés de cases vides pour aligner le 1er sur son jour de la semaine.
    private var days: [Date?] {
        guard let interval = cal.dateInterval(of: .month, for: month),
              let count = cal.range(of: .day, in: .month, for: month)?.count else { return [] }
        let lead = TrainingSnapshot.weekdayIndex(interval.start)
        let list: [Date?] = (0..<count).map { cal.date(byAdding: .day, value: $0, to: interval.start) }
        return Array(repeating: nil, count: lead) + list
    }

    private func shift(_ value: Int) {
        if let d = cal.date(byAdding: .month, value: value, to: month) { month = d }
    }
}
