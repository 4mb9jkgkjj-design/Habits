import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    @State private var selectedDay: DayType = DayType.forDate(.now)
    @State private var openSession: WorkoutSession?

    private var todaysOpenSession: WorkoutSession? {
        sessions.first { !$0.finished && Calendar.current.isDateInToday($0.date) }
    }

    var body: some View {
        NavigationStack {
            List {
                header

                if !state.dipsUnlocked {
                    Section { SafetyBanner() }
                }

                if state.deloadDue {
                    Section {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Semaine allégée conseillée").font(.headline)
                                Text("\(state.weeksSinceDeload) semaines depuis la dernière. Réduis le volume (≈ −40 %) et garde les charges.")
                                    .font(.subheadline).foregroundStyle(.secondary)
                                Button("J'ai fait ma semaine allégée") { state.lastDeload = .now }
                                    .font(.subheadline.bold())
                            }
                        } icon: { Image(systemName: "battery.50percent").foregroundStyle(.yellow) }
                    }
                }

                if let open = todaysOpenSession {
                    Section {
                        Button {
                            openSession = open
                        } label: {
                            Label("Reprendre la séance \(open.day.title) (\(open.doneSetsCount)/\(open.sets.count) séries)",
                                  systemImage: "play.circle.fill")
                                .font(.headline)
                        }
                    }
                }

                Section {
                    Picker("Séance", selection: $selectedDay) {
                        ForEach(DayType.allCases) { d in
                            Text(d.title).tag(d)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                if selectedDay == .rest {
                    RestDayCard()
                } else {
                    Section("Au programme — \(selectedDay.title)") {
                        ForEach(selectedDay.exercises) { ex in
                            ExercisePreviewRow(exercise: ex, day: selectedDay, history: sessions)
                        }
                    }
                    Section {
                        Button {
                            openSession = Progression.startSession(day: selectedDay, state: state,
                                                                   history: sessions, context: context)
                        } label: {
                            Label("Commencer la séance \(selectedDay.title)", systemImage: "figure.strengthtraining.traditional")
                                .frame(maxWidth: .infinity)
                                .font(.headline)
                        }
                        .buttonStyle(.borderedProminent)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    } footer: {
                        Text("Durée indicative : 60 à 75 minutes. Pas d'échec sur toutes les séries.")
                    }
                }

                Section("Dernières séances") {
                    if sessions.filter(\.finished).isEmpty {
                        Text("Aucune séance enregistrée pour l'instant.").foregroundStyle(.secondary)
                    }
                    ForEach(sessions.filter(\.finished).prefix(5)) { s in
                        NavigationLink(value: s) { SessionRow(session: s) }
                    }
                    NavigationLink("Tout l'historique") { HistoryView() }
                }
            }
            .navigationTitle("Aujourd'hui")
            .navigationDestination(for: WorkoutSession.self) { WorkoutView(session: $0) }
            .navigationDestination(item: $openSession) { WorkoutView(session: $0) }
        }
    }

    private var header: some View {
        Section {
            HStack(spacing: 14) {
                Image(systemName: DayType.forDate(.now).symbol)
                    .font(.largeTitle)
                    .foregroundStyle(.orange)
                    .frame(width: 50)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))).capitalized)
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text(DayType.forDate(.now) == .rest ? "Jour de repos" : "Séance \(DayType.forDate(.now).title)")
                        .font(.title2.bold())
                    Text("Semaine \(state.programWeek) du programme · objectif 16–24 semaines")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct ExercisePreviewRow: View {
    @Environment(AppState.self) private var state
    let exercise: Exercise
    let day: DayType
    let history: [WorkoutSession]

    var body: some View {
        let locked = exercise.requiresDipsClearance && !state.dipsUnlocked
        let s = Progression.suggestion(for: exercise, day: day, state: state, history: history)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(exercise.name).font(.headline)
                Spacer()
                if locked {
                    Label("Verrouillé", systemImage: "lock.fill").font(.caption).foregroundStyle(.red)
                } else {
                    Text("\(s.sets)×\(s.repMin == s.repMax ? "\(s.repMin)" : "\(s.repMin)–\(s.repMax)")\(exercise.perSide ? "/j" : "")")
                        .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            if locked {
                Text("En attente d'une évaluation médicale favorable et d'une reprise sans douleur.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                if let label = s.cycleLabel {
                    Text(label).font(.caption.bold()).foregroundStyle(.orange)
                }
                HStack(spacing: 6) {
                    if s.increase { Image(systemName: "arrow.up.circle.fill").foregroundStyle(.green) }
                    if s.weight > 0 || exercise.isBodyweight {
                        Text(exercise.isBodyweight ? (s.weight > 0 ? "+\(s.weight.kg) kg" : "Poids du corps") : "\(s.weight.kg) kg")
                            .font(.caption.bold())
                    }
                    Text(s.message).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
        .opacity(locked ? 0.6 : 1)
    }
}

struct SessionRow: View {
    let session: WorkoutSession
    var body: some View {
        HStack {
            Image(systemName: session.day.symbol).foregroundStyle(.orange).frame(width: 28)
            VStack(alignment: .leading) {
                Text(session.day.title).font(.headline)
                Text(session.date.formatted(.dateTime.weekday().day().month().locale(Locale(identifier: "fr_FR"))))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text("\(session.doneSetsCount) séries").font(.caption)
                Text("\(Int(session.tonnage)) kg").font(.caption).foregroundStyle(.secondary)
            }
            if session.sternumPain {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
            }
        }
    }
}

struct RestDayCard: View {
    var body: some View {
        Section("Jour de repos") {
            Label("Sommeil 7–9 h, horaires réguliers", systemImage: "moon.zzz.fill")
            Label("Hydratation 2,5–3 L", systemImage: "drop.fill")
            Label("Créatine 3–5 g, même les jours de repos", systemImage: "pills.fill")
            Label("Protéines ≈ 170 g réparties sur 4 repas", systemImage: "fork.knife")
            Text("Tu peux quand même lancer une séance en choisissant un autre jour ci-dessus.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct SafetyBanner: View {
    var body: some View {
        NavigationLink {
            SafetyView()
        } label: {
            Label {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Dips en pause").font(.headline)
                    Text("Pincement au sternum : fais évaluer cette douleur par un médecin avant toute progression des dips lestés.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "heart.text.square.fill").foregroundStyle(.red)
            }
        }
    }
}

struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    var body: some View {
        List {
            ForEach(sessions) { s in
                NavigationLink(value: s) {
                    SessionRow(session: s)
                        .overlay(alignment: .topTrailing) {
                            if !s.finished { Text("en cours").font(.caption2).foregroundStyle(.orange) }
                        }
                }
            }
            .onDelete { idx in
                for i in idx { context.delete(sessions[i]) }
                try? context.save()
            }
        }
        .navigationTitle("Historique")
        .overlay {
            if sessions.isEmpty {
                ContentUnavailableView("Aucune séance", systemImage: "dumbbell",
                                       description: Text("Tes séances apparaîtront ici."))
            }
        }
    }
}
