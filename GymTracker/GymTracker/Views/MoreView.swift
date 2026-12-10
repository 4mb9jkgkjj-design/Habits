import SwiftUI
import SwiftData

struct MoreView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Progrès") {
                    NavigationLink { StatsView() } label: { Label("Statistiques", systemImage: "chart.xyaxis.line") }
                    NavigationLink { CyclesView() } label: { Label("Cycles tractions & dips", systemImage: "chart.line.uptrend.xyaxis") }
                    NavigationLink { TrackingView() } label: { Label("Poids, nutrition & bilans", systemImage: "scalemass") }
                }
                Section("Programme ULPPL — 5 jours") {
                    ForEach(Program.weekPlan, id: \.day) { item in
                        if item.type == .rest {
                            Label("\(item.day) — Repos", systemImage: DayType.rest.symbol).foregroundStyle(.secondary)
                        } else {
                            NavigationLink {
                                DayPlanView(day: item.type, dayName: item.day)
                            } label: {
                                Label("\(item.day) — \(item.type.title)", systemImage: item.type.symbol)
                            }
                        }
                    }
                }
                Section("Méthode") {
                    NavigationLink { OverloadView() } label: { Label("Surcharge progressive", systemImage: "arrow.up.right") }
                    NavigationLink { GoalsView() } label: { Label("Objectifs long terme", systemImage: "flag.checkered") }
                }
                Section("Hygiène de vie") {
                    NavigationLink { NutritionView() } label: { Label("Alimentation", systemImage: "fork.knife") }
                    NavigationLink { SupplementsView() } label: { Label("Compléments", systemImage: "pills") }
                    NavigationLink { RecoveryView() } label: { Label("Récupération", systemImage: "bed.double") }
                }
                Section {
                    NavigationLink { SafetyView() } label: { Label("Sécurité — dips & sternum", systemImage: "heart.text.square").foregroundStyle(.red) }
                    NavigationLink { SettingsView() } label: { Label("Réglages", systemImage: "gearshape") }
                }
            }
            .navigationTitle("Plus")
            .navigationDestination(for: WorkoutSession.self) { WorkoutView(session: $0) }
        }
    }
}

struct DayPlanView: View {
    let day: DayType
    let dayName: String
    var body: some View {
        List {
            Section {
                ForEach(day.exercises) { ex in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(ex.name).font(.headline)
                            Spacer()
                            Text(ex.repRangeText).monospacedDigit().foregroundStyle(.secondary)
                        }
                        if let note = ex.note { Text(note).font(.caption).foregroundStyle(.secondary) }
                        Text("Repos ≈ \(formatDuration(TimeInterval(ex.restSeconds)))").font(.caption2).foregroundStyle(.tertiary)
                    }
                }
            } footer: {
                switch day {
                case .upper, .push:
                    Text("Les exercices de poussée doivent être adaptés si une douleur sternale apparaît.")
                case .lower, .legs:
                    Text("Tiens compte de tes éventuelles douleurs de hanches ou d'adducteurs.")
                default:
                    EmptyView()
                }
            }
        }
        .navigationTitle("\(dayName) — \(day.title)")
    }
}

struct OverloadView: View {
    var body: some View {
        List {
            Section("Double progression") {
                Text("Exemple : développé couché haltères, 3×6–10.")
                TableHeader(columns: ["Séance", "Résultat"])
                TableRow(columns: ["1", "30 kg : 8 / 8 / 7"])
                TableRow(columns: ["2", "30 kg : 9 / 8 / 8"])
                TableRow(columns: ["3", "30 kg : 9 / 9 / 9"])
                TableRow(columns: ["4", "30 kg : 10 / 10 / 10"])
                TableRow(columns: ["5", "Augmenter la charge"], highlighted: true)
                Text("Tu augmentes la charge lorsque tu atteins le haut de la fourchette sur toutes les séries, avec une bonne technique et la marge prévue. L'app te le propose automatiquement (flèche verte).")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("Isolation : gagne 1 à 2 répétitions avant de prendre le poids supérieur.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Les règles") {
                ForEach(["Ne change pas les exercices chaque semaine.",
                         "Ne va pas à l'échec sur toutes les séries.",
                         "Note toutes tes charges et répétitions.",
                         "Augmente les charges par petits paliers.",
                         "Répète une semaine si tu ne valides pas les objectifs.",
                         "Allège le volume lorsque la fatigue s'accumule."], id: \.self) {
                    Label($0, systemImage: "checkmark.circle")
                }
            }
            Section("Recommandation") {
                Text("Garde ce programme 16 à 24 semaines sans changer les exercices. Les charges, répétitions et volumes évoluent ; la structure reste stable.")
                Label("Régularité : 5 séances bien exécutées plutôt qu'épuisantes", systemImage: "1.circle")
                Label("Progression mesurée : note chaque série et chaque charge", systemImage: "2.circle")
                Label("Récupération : sommeil et alimentation stables", systemImage: "3.circle")
            }
        }
        .navigationTitle("Surcharge progressive")
    }
}

struct GoalsView: View {
    var body: some View {
        List {
            Section("Streetlifting") {
                goal("Tractions", "20 reps", "Au poids du corps, strictes.", "figure.climbing")
                goal("Tractions lestées", "+15 kg × 10", "Force et endurance.", "scalemass")
                goal("Dips", "+50 kg", "Premier objectif de 1RM, puis +60 kg.", "arrow.up.and.down")
            }
            Section("Physique") {
                goal("Massif et athlétique", "", "Développer pectoraux, dos, épaules, bras et jambes, en contrôlant le tour de taille.", "figure.arms.open")
            }
            Section("Références de départ") {
                LabeledContent("Taille", value: "1,91 m")
                LabeledContent("Poids", value: "≈ 90 kg")
                LabeledContent("Tractions strictes max", value: "6–8")
                LabeledContent("Dernière séance tractions", value: "6 / 6 / 6 / 2")
                LabeledContent("Dips poids du corps", value: "4×6")
                LabeledContent("Dips lestés", value: "+5 kg 4×6")
                LabeledContent("Ancien record dips", value: "+40 kg 1RM")
                LabeledContent("Ancien volume dips", value: "+15 kg séries de 10")
            }
        }
        .navigationTitle("Objectifs")
    }

    private func goal(_ title: String, _ value: String, _ detail: String, _ icon: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).font(.headline)
                    Spacer()
                    Text(value).font(.headline).foregroundStyle(.orange)
                }
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        } icon: { Image(systemName: icon) }
    }
}

struct NutritionView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        let macroKcal = state.proteinTarget * 4 + state.carbsTarget * 4 + state.fatTarget * 9
        List {
            Section {
                Stepper("Calories : \(state.kcalTarget) kcal", value: $state.kcalTarget, in: 1800...4000, step: 50)
                Stepper("Protéines : \(state.proteinTarget) g", value: $state.proteinTarget, in: 100...250, step: 5)
                Stepper("Glucides : \(state.carbsTarget) g", value: $state.carbsTarget, in: 100...500, step: 5)
                Stepper("Lipides : \(state.fatTarget) g", value: $state.fatTarget, in: 40...150, step: 5)
                LabeledContent("Total des macros", value: "\(macroKcal) kcal")
            } header: {
                Text("Cible quotidienne — recomposition")
            } footer: {
                Text("2 700 kcal est un point de départ expérimental. Protéines ≈ 1,9 g/kg : pas besoin de 200 g pour progresser. Les \(max(0, state.kcalTarget - macroKcal)) kcal restantes se répartissent selon tes repas.")
            }

            Section("Répartition des protéines") {
                LabeledContent("Petit-déjeuner", value: "30–35 g")
                LabeledContent("Déjeuner", value: "40–45 g")
                LabeledContent("Collation", value: "25–30 g")
                LabeledContent("Dîner", value: "50–55 g")
            }

            Section("Exemple de journée") {
                meal("Petit-déjeuner", "3 œufs · flocons d'avoine · banane · lait végétal")
                meal("Déjeuner", "150–180 g de poulet halal · riz · légumes · huile d'olive")
                meal("Collation", "Whey · banane · quelques amandes")
                meal("Dîner", "Bœuf maigre halal ou poisson · pommes de terre · légumes · huile d'olive")
                Text("Remplace le poulet par des œufs, du thon, du poisson ou de la viande halal. Un grec par semaine peut parfaitement entrer dans le budget.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            Section("Pourquoi ces quantités ?") {
                Label("Protéines : récupération et masse musculaire", systemImage: "bolt.heart")
                Label("Glucides : carburant pour 5 séances par semaine", systemImage: "flame")
                Label("Lipides : fonction hormonale et santé générale", systemImage: "leaf")
            }
        }
        .navigationTitle("Alimentation")
    }

    private func meal(_ title: String, _ content: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            Text(content).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

struct SupplementsView: View {
    var body: some View {
        List {
            Section {
                LabeledContent("Whey", value: "Compléter les protéines")
                LabeledContent("Créatine monohydrate", value: "3–5 g / jour")
                LabeledContent("Vitamine D", value: "Selon besoins et avis médical")
                LabeledContent("Oméga-3", value: "Si peu de poissons gras")
            } footer: {
                Text("La créatine ne nécessite pas de phase de chargement : prends-la tous les jours, même les jours de repos (coche-la dans Suivi). Vérifie la composition et la certification halal des produits si c'est important pour toi.")
            }
        }
        .navigationTitle("Compléments")
    }
}

struct RecoveryView: View {
    @Environment(AppState.self) private var state
    var body: some View {
        List {
            Section("Objectifs") {
                LabeledContent("Sommeil", value: "7–9 h")
                LabeledContent("Hydratation", value: "2,5–3 L")
                LabeledContent("Jours de repos", value: "2 / semaine")
                LabeledContent("Repos mouvements lourds", value: "3 min")
            }
            Section {
                Text("Tu dormais parfois moins de 5 h : à ce niveau, la récupération limite davantage tes performances que le programme.")
                    .foregroundStyle(.orange)
            }
            Section("Règles") {
                ForEach(["Horaires de sommeil réguliers.",
                         "Évite les séances très tardives si elles dégradent ton sommeil.",
                         "Garde tes deux jours de repos.",
                         "Ne compense pas une mauvaise nuit par une séance à l'échec.",
                         "Semaine allégée toutes les 6 à 8 semaines, ou plus tôt si la fatigue l'impose.",
                         "Surveille performances, douleurs et motivation."], id: \.self) {
                    Label($0, systemImage: "checkmark.circle")
                }
            }
            Section("Semaine allégée") {
                LabeledContent("Depuis la dernière", value: "\(state.weeksSinceDeload) semaine(s)")
                Button("J'ai fait ma semaine allégée") { state.lastDeload = .now }
            }
        }
        .navigationTitle("Récupération")
    }
}

struct SafetyView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        List {
            Section {
                Text("Tu as décrit un pincement au milieu du sternum pendant les dips. Même si tu as réussi +5 kg sur 4×6, cela ne prouve pas que le problème est résolu.")
                Text("Ne poursuis pas la progression des dips lestés avant d'avoir fait évaluer cette douleur par un médecin. Une douleur thoracique provoquée par l'effort mérite un avis médical.")
                    .bold()
            }

            Section {
                Text("Si la douleur revient avec essoufflement, malaise, sueurs, oppression ou irradiation : appelle immédiatement.")
                HStack {
                    Button { call("15") } label: { Label("SAMU 15", systemImage: "phone.fill").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).tint(.red)
                    Button { call("112") } label: { Label("112", systemImage: "phone.fill").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).tint(.red)
                }
            } header: {
                Text("Urgence")
            }

            Section {
                Toggle("Évaluation médicale favorable", isOn: $state.dipsCleared)
                Toggle("Reprise sans aucun pincement au sternum", isOn: $state.dipsPainFree)
                    .disabled(!state.dipsCleared)
                LabeledContent("Dips", value: state.dipsUnlocked ? "Débloqués" : "Verrouillés")
                    .foregroundStyle(state.dipsUnlocked ? Color.green : Color.red)
            } header: {
                Text("Autorisation de reprise")
            } footer: {
                Text("Les dips (poids du corps et lestés) n'apparaissent dans tes séances que si les deux conditions sont remplies. Tout signalement de douleur pendant une séance les reverrouille automatiquement.")
            }
        }
        .navigationTitle("Sécurité")
    }

    private func call(_ n: String) {
        if let url = URL(string: "tel://\(n)") { UIApplication.shared.open(url) }
    }
}

struct SettingsView: View {
    @Environment(AppState.self) private var state
    @State private var confirmReset = false

    var body: some View {
        @Bindable var state = state
        Form {
            Section {
                HStack {
                    Text("Poids de corps")
                    Spacer()
                    TextField("90", value: $state.bodyweight, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 70)
                    Text("kg").foregroundStyle(.secondary)
                }
                DatePicker("Début du programme", selection: $state.programStart, displayedComponents: .date)
                    .environment(\.locale, Locale(identifier: "fr_FR"))
            } footer: {
                Text("Le poids de corps sert à estimer le 1RM des tractions et des dips lestés.")
            }
            Section {
                Button("Réinitialiser les cycles tractions et dips", role: .destructive) { confirmReset = true }
            }
        }
        .navigationTitle("Réglages")
        .confirmationDialog("Revenir en phase 1, semaine/niveau 1 ?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Réinitialiser", role: .destructive) {
                state.pullPhase = 1; state.pullWeek = 1; state.pullStep = 1
                state.dipsPhase = 1; state.dipsLevel = 1; state.dipsStep = 1
            }
        }
    }
}
