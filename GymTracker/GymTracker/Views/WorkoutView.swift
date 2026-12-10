import SwiftUI
import SwiftData

struct WorkoutView: View {
    @Bindable var session: WorkoutSession
    @Environment(AppState.self) private var state
    @Environment(RestTimer.self) private var timer
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WorkoutSession.date, order: .reverse) private var history: [WorkoutSession]

    @State private var showPainAlert = false
    @State private var showSummary = false

    private var previous: [WorkoutSession] { history.filter { $0.id != session.id } }

    var body: some View {
        List {
            ForEach(session.exerciseIds, id: \.self) { exId in
                let ex = Program.exercise(id: exId)
                ExerciseSection(session: session, exerciseId: exId, exercise: ex,
                                suggestion: session.finished ? nil : ex.map { Progression.suggestion(for: $0, day: session.day, state: state, history: previous) })
            }

            if session.day == .upper || session.day == .push {
                Section {
                    Toggle(isOn: Binding(
                        get: { session.sternumPain },
                        set: { newValue in
                            session.sternumPain = newValue
                            if newValue {
                                state.reportSternumPain()
                                showPainAlert = true
                            }
                        })) {
                        Label("Pincement / douleur au sternum ressenti", systemImage: "heart.text.square")
                    }
                } footer: {
                    Text("Si une douleur sternale apparaît sur une poussée, arrête l'exercice. Les dips seront reverrouillés.")
                }
            }

            Section("Notes") {
                TextField("Sensations, douleurs (hanches, adducteurs…), sommeil…", text: $session.notes, axis: .vertical)
                    .lineLimit(2...6)
            }

            if !session.finished {
                Section {
                    Button {
                        session.finished = true
                        timer.stop()
                        try? context.save()
                        LiveWorkout.endAll()
                        showSummary = true
                    } label: {
                        Label("Terminer la séance", systemImage: "checkmark.seal.fill")
                            .frame(maxWidth: .infinity).font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }
        }
        .navigationTitle("\(session.day.title) · \(session.date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))))")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            if timer.endDate != nil { RestTimerBar() }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("OK") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .alert("Douleur au sternum", isPresented: $showPainAlert) {
            Button("Appeler le 15", role: .destructive) { call("15") }
            Button("Appeler le 112", role: .destructive) { call("112") }
            Button("Compris", role: .cancel) {}
        } message: {
            Text("Arrête les dips et les poussées douloureuses. Une douleur thoracique à l'effort mérite un avis médical.\n\nSi elle s'accompagne d'essoufflement, malaise, sueurs, oppression ou irradiation : appelle immédiatement le 15 ou le 112.")
        }
        .onAppear { syncLiveActivity(starting: true) }
        .onChange(of: timer.endDate) { syncLiveActivity(starting: false) }
        .onChange(of: session.doneSetsCount) { syncLiveActivity(starting: false) }
        .onChange(of: session.sets.count) { syncLiveActivity(starting: false) }
        .sheet(isPresented: $showSummary) {
            SessionSummaryView(session: session)
                .presentationDetents([.medium, .large])
        }
    }

    /// Met à jour l'écran verrouillé et la Dynamic Island.
    private func syncLiveActivity(starting: Bool) {
        guard !session.finished else { return }
        if starting {
            LiveWorkout.start(session: session, restStart: timer.startDate, restEnd: timer.endDate)
        } else {
            LiveWorkout.update(session: session, restStart: timer.startDate, restEnd: timer.endDate)
        }
    }

    private func call(_ number: String) {
        if let url = URL(string: "tel://\(number)") { UIApplication.shared.open(url) }
    }
}

struct ExerciseSection: View {
    let session: WorkoutSession
    let exerciseId: String
    let exercise: Exercise?
    let suggestion: Suggestion?

    @Environment(RestTimer.self) private var timer
    @Environment(\.modelContext) private var context

    var sets: [SetLog] { session.sets(for: exerciseId) }

    var body: some View {
        Section {
            ForEach(sets) { set in
                SetRow(set: set, isBodyweight: exercise?.isBodyweight ?? false, step: stepFor(exercise)) {
                    if set.done { timer.start(seconds: exercise?.restSeconds ?? 120) }
                }
            }
            .onDelete { idx in
                let list = sets
                for i in idx { context.delete(list[i]) }
                try? context.save()
            }
            Button {
                addSet()
            } label: {
                Label("Ajouter une série", systemImage: "plus.circle").font(.subheadline)
            }
        } header: {
            VStack(alignment: .leading, spacing: 2) {
                Text(sets.first?.exerciseName ?? exerciseId).font(.headline).foregroundStyle(.primary).textCase(nil)
                if let s = sets.first {
                    let reps = s.targetMin == s.targetMax ? "\(s.targetMin)" : "\(s.targetMin)–\(s.targetMax)"
                    Text("Objectif \(sets.count)×\(reps)\(exercise?.perSide == true ? " par jambe" : "")\(suggestion?.cycleLabel.map { " · \($0)" } ?? "")")
                        .textCase(nil)
                }
            }
        } footer: {
            if let s = suggestion { Text(s.message) }
        }
    }

    private func stepFor(_ ex: Exercise?) -> Double {
        guard let ex else { return 2.5 }
        return ex.increment > 0 ? ex.increment : 2.5
    }

    private func addSet() {
        guard let ex = exercise ?? Program.exercise(id: exerciseId) else { return }
        let last = sets.last
        let order = last?.exerciseOrder ?? 0
        let new = SetLog(exercise: ex, order: order, index: (last?.index ?? -1) + 1,
                         weight: last?.weight ?? 0, reps: last?.reps ?? ex.repMin,
                         targetMin: last?.targetMin ?? ex.repMin, targetMax: last?.targetMax ?? ex.repMax)
        context.insert(new)
        new.session = session
    }
}

struct SetRow: View {
    @Bindable var set: SetLog
    let isBodyweight: Bool
    let step: Double
    var onToggle: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text("\(set.index + 1)")
                .font(.subheadline.bold().monospacedDigit())
                .frame(width: 22, height: 22)
                .background(Circle().fill(set.done ? Color.green.opacity(0.25) : Color.secondary.opacity(0.15)))

            HStack(spacing: 2) {
                if isBodyweight { Text("+").foregroundStyle(.secondary) }
                TextField("0", value: $set.weight, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 52)
                    .font(.body.monospacedDigit())
                Text("kg").font(.caption).foregroundStyle(.secondary)
            }
            .contextMenu {
                Button("+\(step.kg) kg") { set.weight += step }
                Button("−\(step.kg) kg") { set.weight = max(0, set.weight - step) }
            }

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Button { if set.reps > 0 { set.reps -= 1 } } label: { Image(systemName: "minus.circle") }
                Text("\(set.reps)")
                    .font(.body.bold().monospacedDigit())
                    .frame(minWidth: 26)
                    .foregroundStyle(repColor)
                Button { set.reps += 1 } label: { Image(systemName: "plus.circle") }
                Text("reps").font(.caption).foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)

            Button {
                set.done.toggle()
                if set.done { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
                onToggle()
            } label: {
                Image(systemName: set.done ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(set.done ? Color.green : Color.secondary)
            }
            .buttonStyle(.borderless)
        }
    }

    private var repColor: Color {
        guard set.done else { return .primary }
        if set.reps >= set.targetMax { return .green }
        if set.reps >= set.targetMin { return .primary }
        return .orange
    }
}

struct RestTimerBar: View {
    @Environment(RestTimer.self) private var timer
    @State private var notified = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
            let remaining = timer.remaining(at: ctx.date)
            HStack(spacing: 14) {
                Image(systemName: remaining > 0 ? "timer" : "bell.fill")
                    .font(.title2)
                    .foregroundStyle(remaining > 0 ? Color.orange : Color.green)
                VStack(alignment: .leading, spacing: 4) {
                    Text(remaining > 0 ? "Repos" : "Repos terminé — série suivante")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(formatDuration(remaining)).font(.title2.bold().monospacedDigit())
                    ProgressView(value: timer.duration > 0 ? 1 - remaining / timer.duration : 1)
                        .tint(.orange)
                }
                Button("+30 s") { timer.add(30) }.buttonStyle(.bordered)
                Button { timer.stop() } label: { Image(systemName: "xmark") }.buttonStyle(.bordered)
            }
            .padding()
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal)
            .onChange(of: remaining == 0) { _, isDone in
                if isDone && !notified { notified = true; timer.finishedFeedback() }
                if !isDone { notified = false }
            }
        }
    }
}

/// Résumé de fin de séance : valide une semaine/palier de cycle si les objectifs sont atteints.
struct SessionSummaryView: View {
    let session: WorkoutSession
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var pullValidated = false
    @State private var dipsValidated = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Séries réalisées", value: "\(session.doneSetsCount) / \(session.sets.count)")
                    LabeledContent("Tonnage", value: "\(Int(session.tonnage)) kg")
                }

                let pull = session.sets(for: "tractions")
                if !pull.isEmpty {
                    Section("Tractions") {
                        cycleResult(hit: Progression.hitTargets(pull), sets: pull)
                        if state.pullPhase == 1 && state.pullWeek >= 8 {
                            Text("Semaine de test : note ton maximum dans le bilan. Passe en phase 2 (onglet Cycles) dès que tu maîtrises 3×8 strictes.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else if state.pullPhase == 3 {
                            Text("Phase 3 : alterne les priorités (lesté / répétitions) selon les cycles.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else if (state.pullPhase == 1 && session.day == .pull) || (state.pullPhase == 2 && session.day == .upper) {
                            if pullValidated {
                                Label("Cycle avancé", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                            } else if Progression.hitTargets(pull) {
                                Button(state.pullPhase == 1 ? "Valider la semaine \(state.pullWeek) → suivante" : "Valider le palier → suivant") {
                                    PullupCycle.advance(state); pullValidated = true
                                }
                            } else {
                                Text("Semaine non validée proprement : tu la répètes.").foregroundStyle(.secondary)
                            }
                        } else {
                            Text(state.pullPhase == 1
                                 ? "La semaine se valide après la séance Pull du vendredi."
                                 : "Le palier lesté se valide après la séance Upper du lundi.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                let dips = session.sets(for: "dips_lestes")
                if !dips.isEmpty {
                    Section("Dips lestés") {
                        cycleResult(hit: Progression.hitTargets(dips), sets: dips)
                        if session.sternumPain {
                            Label("Douleur signalée : pas de progression. Consulte un médecin.", systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                        } else if dipsValidated {
                            Label("Niveau suivant débloqué", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        } else if Progression.hitTargets(dips) {
                            Button("Valider et passer au niveau suivant") { DipsCycle.advance(state); dipsValidated = true }
                        } else {
                            Text("Objectif non atteint : répète ce niveau.").foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    Text("Note toutes tes charges et répétitions. Ne compense pas une mauvaise nuit par une séance à l'échec.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Séance terminée 💪")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fermer") { dismiss() } }
        }
    }

    @ViewBuilder
    private func cycleResult(hit: Bool, sets: [SetLog]) -> some View {
        let detail = sets.filter(\.done).map { "\($0.reps)" }.joined(separator: " / ")
        Label(detail.isEmpty ? "Aucune série validée" : detail,
              systemImage: hit ? "checkmark.seal.fill" : "arrow.triangle.2.circlepath")
            .foregroundStyle(hit ? Color.green : Color.orange)
    }
}
