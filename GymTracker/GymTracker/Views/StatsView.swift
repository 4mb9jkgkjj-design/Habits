import SwiftUI
import SwiftData
import Charts

struct StatsView: View {
    @Environment(AppState.self) private var state
    @Query(sort: \WorkoutSession.date) private var sessions: [WorkoutSession]
    @Query(sort: \DailyLog.day) private var logs: [DailyLog]

    @State private var exerciseId = "tractions"

    private struct Point: Identifiable {
        let id = UUID()
        let date: Date
        let topWeight: Double
        let e1rm: Double
        let bestReps: Int
        let volume: Double
    }

    private var exercise: Exercise? { Program.exercise(id: exerciseId) }

    private var points: [Point] {
        let bwEx = exercise?.isBodyweight ?? false
        return sessions.filter(\.finished).compactMap { s in
            let sets = s.sets(for: exerciseId).filter(\.done)
            guard !sets.isEmpty else { return nil }
            let e = sets.map { Progression.estimated1RM(weight: $0.weight, reps: $0.reps,
                                                         bodyweightExercise: bwEx, bodyweight: state.bodyweight) }.max() ?? 0
            return Point(date: s.date,
                         topWeight: sets.map(\.weight).max() ?? 0,
                         e1rm: (e * 10).rounded() / 10,
                         bestReps: sets.map(\.reps).max() ?? 0,
                         volume: sets.reduce(0) { $0 + ($1.weight + (bwEx ? state.bodyweight : 0)) * Double($1.reps) })
        }
    }

    private var weights: [DatedValue] { logs.compactMap { l in l.weight.map { DatedValue(date: l.day, value: $0) } } }
    private var waists: [DatedValue] { logs.compactMap { l in l.waist.map { DatedValue(date: l.day, value: $0) } } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Exercice", selection: $exerciseId) {
                        ForEach(Program.allExercises) { Text($0.name).tag($0.id) }
                    }
                }

                let pts = points
                if pts.isEmpty {
                    Section {
                        ContentUnavailableView("Pas encore de données", systemImage: "chart.xyaxis.line",
                                               description: Text("Termine une séance contenant cet exercice."))
                    }
                } else {
                    Section(exercise?.isBodyweight == true ? "Lest et 1RM estimé (lest équivalent)" : "Charge max et 1RM estimé") {
                        Chart {
                            ForEach(pts) { p in
                                LineMark(x: .value("Date", p.date), y: .value("kg", p.e1rm))
                                    .foregroundStyle(by: .value("Série", "1RM estimé"))
                                    .symbol(.circle)
                                LineMark(x: .value("Date", p.date), y: .value("kg", p.topWeight))
                                    .foregroundStyle(by: .value("Série", "Charge max"))
                                    .symbol(.square)
                            }
                            if exerciseId == "dips_lestes" {
                                RuleMark(y: .value("Objectif", Goals.dips1RM))
                                    .foregroundStyle(.green.opacity(0.6))
                                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                                    .annotation(position: .top, alignment: .leading) { Text("+50 kg").font(.caption2) }
                            }
                        }
                        .chartForegroundStyleScale(["1RM estimé": Color.orange, "Charge max": Color.blue])
                        .frame(height: 220)
                    }

                    Section("Meilleure série (reps)") {
                        Chart(pts) { p in
                            BarMark(x: .value("Date", p.date, unit: .day), y: .value("Reps", p.bestReps))
                                .foregroundStyle(.orange.gradient)
                            if exerciseId == "tractions" {
                                RuleMark(y: .value("Objectif", Goals.pullupReps))
                                    .foregroundStyle(.green.opacity(0.6))
                                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                            }
                        }
                        .frame(height: 160)
                    }

                    Section("Historique") {
                        ForEach(pts.reversed()) { p in
                            HStack {
                                Text(p.date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))))
                                Spacer()
                                Text("\(exercise?.isBodyweight == true ? "+" : "")\(p.topWeight.kg) kg · \(p.bestReps) reps · 1RM≈\(p.e1rm.kg)")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Poids de corps") {
                    if weights.isEmpty {
                        Text("Renseigne ton poids dans l'onglet Suivi.").foregroundStyle(.secondary)
                    } else {
                        Chart {
                            ForEach(weights) { p in
                                PointMark(x: .value("Jour", p.date), y: .value("kg", p.value))
                                    .foregroundStyle(.gray.opacity(0.5))
                                    .symbolSize(20)
                            }
                            ForEach(weeklyAverages(weights)) { p in
                                LineMark(x: .value("Semaine", p.date), y: .value("Moyenne", p.value))
                                    .foregroundStyle(.orange)
                                    .interpolationMethod(.catmullRom)
                            }
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 180)
                        Text("Points : pesées quotidiennes · Ligne : moyenne hebdomadaire").font(.caption).foregroundStyle(.secondary)
                    }
                }

                if !waists.isEmpty {
                    Section("Tour de taille") {
                        Chart(waists) { p in
                            LineMark(x: .value("Jour", p.date), y: .value("cm", p.value)).foregroundStyle(.purple)
                            PointMark(x: .value("Jour", p.date), y: .value("cm", p.value)).foregroundStyle(.purple)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 160)
                    }
                }
            }
            .navigationTitle("Statistiques")
        }
    }

    private func weeklyAverages(_ data: [DatedValue]) -> [DatedValue] {
        let grouped = Dictionary(grouping: data) { Calendar.startOfWeek($0.date) }
        return grouped.map { key, values in
            DatedValue(date: key.addingTimeInterval(3.5 * 86400),
                       value: values.map(\.value).reduce(0, +) / Double(values.count))
        }
        .sorted { $0.date < $1.date }
    }
}

struct DatedValue: Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}
