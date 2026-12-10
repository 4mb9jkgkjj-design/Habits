import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    /// Séance choisie ; par défaut, la suivante dans la rotation.
    @State private var chosen: DayType?
    @State private var openSession: WorkoutSession?

    private var todaysOpenSession: WorkoutSession? {
        sessions.first { !$0.finished && Calendar.current.isDateInToday($0.date) }
    }

    private var finishedDates: [Date] { sessions.filter(\.finished).map(\.date) }
    private var selectedDay: DayType { chosen ?? Program.nextSession(after: sessions) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    WeekStrip(dates: finishedDates)

                    if state.deloadDue { deloadNote }

                    VStack(spacing: 0) {
                        ForEach(selectedDay.exercises) { ex in
                            ExerciseLine(exercise: ex, day: selectedDay, history: sessions)
                            if ex.id != selectedDay.exercises.last?.id { Divider() }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 100)
            }
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { startButton }
            .navigationDestination(item: $openSession) { WorkoutView(session: $0) }
            .onChange(of: finishedDates.count) { chosen = nil }
        }
    }

    // MARK: En-tête

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))).capitalized)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(selectedDay.title)
                .font(.system(size: 44, weight: .bold, design: .rounded))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Program.sessions) { d in
                        Button {
                            chosen = d
                        } label: {
                            Text(d.title)
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(d == selectedDay ? Color.orange : Color.secondary.opacity(0.12)))
                                .foregroundStyle(d == selectedDay ? Color.white : Color.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, 8)
        }
        .padding(.top, 8)
    }

    private var deloadNote: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "battery.50percent").foregroundStyle(.yellow)
            VStack(alignment: .leading, spacing: 6) {
                Text("Semaine allégée conseillée").font(.subheadline.weight(.semibold))
                Text("\(state.weeksSinceDeload) semaines sans pause : ≈ −40 % de volume, mêmes charges.")
                    .font(.footnote).foregroundStyle(.secondary)
                Button("C'est fait") { state.lastDeload = .now }
                    .font(.footnote.weight(.semibold))
            }
        }
    }

    // MARK: Bouton principal

    @ViewBuilder
    private var startButton: some View {
        if let open = todaysOpenSession {
            mainButton(title: "Reprendre \(open.day.title) · \(open.doneSetsCount)/\(open.sets.count)",
                       symbol: "play.fill") { openSession = open }
        } else {
            mainButton(title: "Commencer", symbol: "play.fill") {
                openSession = Progression.startSession(day: selectedDay, state: state,
                                                       history: sessions, context: context)
            }
        }
    }

    private func mainButton(title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.orange, in: Capsule())
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }
}

/// Les 7 jours de la semaine en cours : pastille pleine = séance faite.
struct WeekStrip: View {
    let dates: [Date]

    var body: some View {
        let cells = TrainingStats.heatmap(dates, weeks: 1).first ?? []
        let count = cells.filter { $0.count > 0 }.count
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                ForEach(Array(cells.enumerated()), id: \.offset) { i, cell in
                    VStack(spacing: 6) {
                        Text(TrainingStats.weekdayLetters[i])
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(cell.isToday ? Color.primary : Color.secondary)
                        Circle()
                            .fill(cell.count > 0 ? Color.orange : Color.secondary.opacity(cell.isFuture ? 0.1 : 0.2))
                            .overlay(Circle().stroke(Color.primary, lineWidth: cell.isToday ? 1.5 : 0))
                            .frame(width: 26, height: 26)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text(count == 0 ? "Aucune séance cette semaine" : "\(count) séance\(count > 1 ? "s" : "") cette semaine")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

/// Une ligne sobre : exercice, séries × reps, charge conseillée.
struct ExerciseLine: View {
    @Environment(AppState.self) private var state
    let exercise: Exercise
    let day: DayType
    let history: [WorkoutSession]

    var body: some View {
        let s = Progression.suggestion(for: exercise, day: day, state: state, history: history)
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name).font(.body)
                if let label = s.cycleLabel {
                    Text(label).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            HStack(spacing: 4) {
                if s.increase {
                    Image(systemName: "arrow.up").font(.caption.weight(.bold)).foregroundStyle(.green)
                }
                Text(detail(s)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 12)
    }

    private func detail(_ s: Suggestion) -> String {
        let reps = s.repMin == s.repMax ? "\(s.repMin)" : "\(s.repMin)–\(s.repMax)"
        var text = "\(s.sets)×\(reps)"
        if exercise.isBodyweight {
            if s.weight > 0 { text += " · +\(s.weight.kg) kg" }
        } else if s.weight > 0 {
            text += " · \(s.weight.kg) kg"
        }
        return text
    }
}

struct SessionRow: View {
    let session: WorkoutSession
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: session.day.symbol).foregroundStyle(.orange).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.day.title).font(.body.weight(.medium))
                Text(session.date.formatted(.dateTime.weekday(.wide).day().month().hour().minute().locale(Locale(identifier: "fr_FR"))))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if session.finished {
                Text("\(session.doneSetsCount) séries").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("en cours").font(.caption).foregroundStyle(.orange)
            }
        }
    }
}
