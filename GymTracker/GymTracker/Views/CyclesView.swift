import SwiftUI
import SwiftData

struct CyclesView: View {
    @State private var tab = 0
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $tab) {
                    Text("Tractions").tag(0)
                    Text("Dips").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)
                if tab == 0 { PullupCycleView() } else { DipsCycleView() }
            }
            .navigationTitle("Cycles")
        }
    }
}

// MARK: - Tractions

struct PullupCycleView: View {
    @Environment(AppState.self) private var state
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    private var pullSets: [SetLog] {
        sessions.filter(\.finished).flatMap { $0.sets(for: "tractions") }.filter(\.done)
    }
    private var bestBodyweightReps: Int { pullSets.filter { $0.weight == 0 }.map(\.reps).max() ?? 0 }
    private var bestAt15: Int { pullSets.filter { $0.weight >= Goals.weightedPullupLoad }.map(\.reps).max() ?? 0 }
    private var bestLoad: Double { pullSets.map(\.weight).max() ?? 0 }

    var body: some View {
        @Bindable var state = state
        List {
            Section("Objectifs") {
                GoalRow(title: "20 tractions strictes", detail: "Meilleure série : \(bestBodyweightReps) reps",
                        progress: Double(bestBodyweightReps) / Double(Goals.pullupReps))
                GoalRow(title: "+15 kg × 10", detail: bestAt15 > 0 ? "À +15 kg : \(bestAt15) reps" : "Lest max utilisé : +\(bestLoad.kg) kg",
                        progress: bestAt15 > 0 ? Double(bestAt15) / 10 : bestLoad / Goals.weightedPullupLoad * 0.5)
            }

            Section("Cette semaine") {
                PrescriptionRow(day: "Lundi · Upper", p: PullupCycle.prescription(day: .upper, state: state))
                PrescriptionRow(day: "Vendredi · Pull", p: PullupCycle.prescription(day: .pull, state: state))
            }

            Section {
                Picker("Phase", selection: $state.pullPhase) {
                    ForEach(1...3, id: \.self) { Text("\($0) · \(PullupCycle.phaseNames[$0]!)").tag($0) }
                }
                if state.pullPhase == 1 {
                    Stepper("Semaine \(state.pullWeek) / 8", value: $state.pullWeek, in: 1...8)
                } else if state.pullPhase == 2 {
                    Stepper("Palier \(state.pullStep) / \(PullupCycle.phase2MaxStep)", value: $state.pullStep, in: 1...PullupCycle.phase2MaxStep)
                }
                if state.pullPhase < 3 {
                    HStack {
                        Button("Valider → suivant") { PullupCycle.advance(state) }
                            .buttonStyle(.borderedProminent)
                        Spacer()
                        Text("Pas validé proprement ? Tu répètes.").font(.caption).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Position dans le cycle")
            } footer: {
                if state.pullPhase == 1 {
                    Text("Passe en phase 2 (lest) lorsque tu maîtrises 3×8 strictes. Semaine 8 : test maximal après récupération suffisante, sans douleur.")
                }
            }

            switch state.pullPhase {
            case 1:
                Section("Phase 1 — Consolidation au poids du corps") {
                    TableHeader(columns: ["Sem.", "Lundi (force)", "Vendredi (volume)"])
                    ForEach(1...7, id: \.self) { w in
                        let m = PullupCycle.mondayPhase1[w - 1]
                        let f = PullupCycle.fridayPhase1[w - 1]
                        TableRow(columns: ["\(w)", "\(m.0)×\(m.1)", "\(f.0)×\(f.1)\(w == 7 ? " (allégée)" : "")"],
                                 highlighted: w == state.pullWeek)
                    }
                    TableRow(columns: ["8", "Test max strict", "—"], highlighted: state.pullWeek == 8)
                }
            case 2:
                Section {
                    TableHeader(columns: ["Palier", "Charge", "Séries"])
                    ForEach(1...PullupCycle.phase2MaxStep, id: \.self) { s in
                        let p = PullupCycle.phase2(step: s)
                        TableRow(columns: ["\(s)", "+\(p.load.kg) kg", "4×\(p.reps)"], highlighted: s == state.pullStep)
                    }
                } header: {
                    Text("Phase 2 — Introduction du lest (lundi)")
                } footer: {
                    Text("Le vendredi, tu conserves les tractions au poids du corps en 4×6–8. Paliers 8+ : prolongement progressif vers +15 kg.")
                }
            default:
                Section("Phase 3 — Force et endurance") {
                    Label("Lundi : lesté, séries de 3 à 5", systemImage: "scalemass")
                    Label("Vendredi : poids du corps, séries de 6 à 10", systemImage: "figure.climbing")
                    Label("Périodiquement : test du maximum strict", systemImage: "flag.checkered")
                    Text("Ne cherche pas à développer simultanément ton max lesté et ton max de reps chaque semaine. Alterne les priorités selon les cycles.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Critères techniques") {
                ForEach(["Départ bras tendus", "Menton au-dessus de la barre", "Pas de balancement",
                         "Descente contrôlée", "2 à 3 minutes de repos", "1 à 2 répétitions en réserve"], id: \.self) {
                    Label($0, systemImage: "checkmark").font(.subheadline)
                }
            }
        }
    }
}

// MARK: - Dips

struct DipsCycleView: View {
    @Environment(AppState.self) private var state
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    private var best1RM: Double {
        sessions.filter(\.finished).flatMap { $0.sets(for: "dips_lestes") }.filter(\.done)
            .map { Progression.estimated1RM(weight: $0.weight, reps: $0.reps, bodyweightExercise: true, bodyweight: state.bodyweight) }
            .max() ?? 0
    }

    var body: some View {
        @Bindable var state = state
        List {
            if !state.dipsUnlocked {
                Section {
                    SafetyBanner()
                } footer: {
                    Text("Le cycle ci-dessous est ton plan de référence, à appliquer après évaluation favorable et reprise sans douleur. Ta performance à +5 kg 4×6 ne suffit pas à autoriser une nouvelle augmentation.")
                }
            }

            Section("Objectifs") {
                GoalRow(title: "+50 kg au 1RM", detail: "1RM estimé : +\(best1RM.kg) kg (ancien record +40 kg)",
                        progress: best1RM / Goals.dips1RM)
                GoalRow(title: "Puis +60 kg", detail: "Nouveau cycle après +50 kg", progress: best1RM / Goals.dips1RMNext)
            }

            Section("Séances") {
                PrescriptionRow(day: "Jeudi · principale", p: DipsCycle.prescription(state: state))
                PrescriptionRow(day: "Lundi · secondaire", p: DipsCycle.secondary)
            }

            Section("Position dans le cycle") {
                Picker("Phase", selection: $state.dipsPhase) {
                    ForEach(1...3, id: \.self) { Text("\($0) · \(DipsCycle.phaseNames[$0]!)").tag($0) }
                }
                if state.dipsPhase == 1 {
                    Stepper("Niveau \(state.dipsLevel) / 9", value: $state.dipsLevel, in: 1...9)
                } else if state.dipsPhase == 2 {
                    Stepper("Bloc \(state.dipsStep) / \(DipsCycle.phase2Blocks.count)", value: $state.dipsStep, in: 1...DipsCycle.phase2Blocks.count)
                }
                if state.dipsPhase < 3 {
                    Button("Valider → suivant") { DipsCycle.advance(state) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!state.dipsUnlocked)
                }
            }

            switch state.dipsPhase {
            case 1:
                Section("Phase 1 — Force et volume (jeudi)") {
                    TableHeader(columns: ["Niveau", "Charge", "Séries"])
                    ForEach(1...9, id: \.self) { l in
                        let p = DipsCycle.phase1(level: l)
                        TableRow(columns: ["\(l)", "+\(p.load.kg) kg", "4×\(p.reps)"], highlighted: l == state.dipsLevel)
                    }
                }
            case 2:
                Section {
                    ForEach(Array(DipsCycle.phase2Blocks.enumerated()), id: \.offset) { i, b in
                        TableRow(columns: ["\(i + 1)", b.label], highlighted: i + 1 == state.dipsStep)
                    }
                } header: {
                    Text("Phase 2 — Force maximale")
                } footer: {
                    Text("Augmente les charges progressivement, sans aller à l'échec.")
                }
            default:
                Section("Phase 3 — Préparation au 1RM") {
                    Label("Réduction du volume", systemImage: "arrow.down.right")
                    Label("Quelques répétitions lourdes mais maîtrisées", systemImage: "scalemass")
                    Label("Récupération accrue", systemImage: "bed.double")
                    Label("Test uniquement si médicalement autorisé et sans douleur", systemImage: "cross.case")
                }
            }

            Section {
                Text("La séance secondaire du lundi (3×8–12 au poids du corps) n'est pas censée rester facile : augmente les reps, puis éventuellement la difficulté, en gardant une marge de sécurité.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Composants

struct GoalRow: View {
    let title: String
    let detail: String
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Text("\(Int(min(1, max(0, progress)) * 100)) %").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            ProgressView(value: min(1, max(0, progress))).tint(progress >= 1 ? Color.green : Color.orange)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct PrescriptionRow: View {
    let day: String
    let p: Prescription
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(day).font(.subheadline.bold())
                Spacer()
                Text(p.summary).font(.subheadline.monospacedDigit())
            }
            Text(p.label).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct TableHeader: View {
    let columns: [String]
    var body: some View {
        HStack {
            ForEach(columns, id: \.self) { Text($0).frame(maxWidth: .infinity, alignment: .leading) }
        }
        .font(.caption.bold())
        .foregroundStyle(.secondary)
    }
}

struct TableRow: View {
    let columns: [String]
    var highlighted: Bool = false
    var body: some View {
        HStack {
            ForEach(Array(columns.enumerated()), id: \.offset) { _, c in
                Text(c).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.subheadline.monospacedDigit())
        .fontWeight(highlighted ? .bold : .regular)
        .foregroundStyle(highlighted ? Color.orange : Color.primary)
        .listRowBackground(highlighted ? Color.orange.opacity(0.12) : nil)
    }
}
