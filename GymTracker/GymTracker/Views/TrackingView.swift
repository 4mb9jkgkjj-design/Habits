import SwiftUI
import SwiftData

struct TrackingView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var state
    @Query(sort: \DailyLog.day, order: .reverse) private var logs: [DailyLog]
    @Query(sort: \WeeklyCheckIn.weekStart, order: .reverse) private var checkIns: [WeeklyCheckIn]

    @State private var editingDay: Date = Calendar.current.startOfDay(for: .now)
    @State private var newCheckIn: WeeklyCheckIn?
    @State private var currentLog: DailyLog?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    DatePicker("Jour", selection: $editingDay, in: ...Date.now, displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "fr_FR"))
                    if let currentLog { DailyLogEditor(log: currentLog) }
                } header: {
                    Text("Journal du jour")
                } footer: {
                    Text("Pèse-toi le matin, dans des conditions similaires. Ne modifie pas les calories à partir d'une seule pesée.")
                }

                Section("Cette semaine") {
                    let week = WeekStats(logs: logs, weekStart: Calendar.startOfWeek(.now))
                    let prev = WeekStats(logs: logs, weekStart: Calendar.startOfWeek(.now.addingTimeInterval(-7 * 86400)))
                    StatLine(label: "Poids moyen", value: week.avgWeight.map { "\($0.kg) kg" },
                             delta: zip2(week.avgWeight, prev.avgWeight).map { $0.0 - $0.1 }, unit: "kg")
                    StatLine(label: "Tour de taille", value: week.lastWaist.map { "\($0.kg) cm" },
                             delta: zip2(week.lastWaist, prev.lastWaist).map { $0.0 - $0.1 }, unit: "cm")
                    StatLine(label: "Calories moyennes", value: week.avgKcal.map { "\($0) / \(state.kcalTarget) kcal" }, delta: nil, unit: "")
                    StatLine(label: "Protéines moyennes", value: week.avgProtein.map { "\($0) / \(state.proteinTarget) g" }, delta: nil, unit: "")
                    StatLine(label: "Sommeil moyen", value: week.avgSleep.map { "\($0.kg) h" }, delta: nil, unit: "")
                    StatLine(label: "Créatine", value: "\(week.creatineDays) / 7 jours", delta: nil, unit: "")
                }

                Section {
                    CalorieDecisionView(logs: logs)
                } header: {
                    Text("2 700 kcal : ça fonctionne ?")
                }

                Section {
                    Button {
                        newCheckIn = makeCheckIn()
                    } label: {
                        Label("Faire mon bilan de la semaine", systemImage: "square.and.pencil")
                    }
                    ForEach(checkIns) { c in
                        NavigationLink {
                            CheckInEditor(checkIn: c)
                        } label: {
                            VStack(alignment: .leading) {
                                Text("Semaine du \(c.weekStart.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "fr_FR"))))")
                                    .font(.headline)
                                Text([c.avgWeight.map { "\($0.kg) kg" }, c.waist.map { "\($0.kg) cm" },
                                      c.maxPullups.map { "\($0) tractions" }].compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { idx in for i in idx { context.delete(checkIns[i]) } }
                } header: {
                    Text("Bilans hebdomadaires")
                }
            }
            .navigationTitle("Suivi")
            .task(id: editingDay) { currentLog = log(for: editingDay) }
            .scrollDismissesKeyboard(.interactively)
            .sheet(item: $newCheckIn) { c in
                NavigationStack { CheckInEditor(checkIn: c) }
            }
        }
    }

    private func log(for day: Date) -> DailyLog {
        let d = Calendar.current.startOfDay(for: day)
        if let existing = logs.first(where: { $0.day == d }) { return existing }
        let l = DailyLog(day: d)
        context.insert(l)
        return l
    }

    /// Pré-remplit le bilan avec les moyennes du journal et les meilleures séries de la semaine.
    private func makeCheckIn() -> WeeklyCheckIn {
        let start = Calendar.startOfWeek(.now)
        if let existing = checkIns.first(where: { $0.weekStart == start }) { return existing }
        let c = WeeklyCheckIn(weekStart: start)
        let w = WeekStats(logs: logs, weekStart: start)
        c.avgWeight = w.avgWeight
        c.waist = w.lastWaist
        c.avgSleep = w.avgSleep
        c.avgKcal = w.avgKcal

        let end = start.addingTimeInterval(7 * 86400)
        let desc = FetchDescriptor<WorkoutSession>(predicate: #Predicate<WorkoutSession> { $0.date >= start && $0.date < end })
        let weekSessions = (try? context.fetch(desc)) ?? []
        let pull = weekSessions.flatMap { $0.sets(for: "tractions") }.filter(\.done)
        if let best = pull.max(by: { ($0.weight, $0.reps) < ($1.weight, $1.reps) }) {
            c.bestPullupSet = best.weight > 0 ? "+\(best.weight.kg) kg × \(best.reps)" : "\(best.reps) reps au poids du corps"
            let bw = pull.filter { $0.weight == 0 }.map(\.reps).max()
            c.maxPullups = bw
        }
        let dips = weekSessions.flatMap { $0.sets(for: "dips_lestes") }.filter(\.done)
        if !dips.isEmpty, let load = dips.map(\.weight).max() {
            c.dips = "+\(load.kg) kg : " + dips.filter { $0.weight == load }.map { "\($0.reps)" }.joined(separator: "/")
        }
        context.insert(c)
        return c
    }
}

private func zip2<A, B>(_ a: A?, _ b: B?) -> (A, B)? {
    guard let a, let b else { return nil }
    return (a, b)
}

struct WeekStats {
    let avgWeight: Double?
    let lastWaist: Double?
    let avgKcal: Int?
    let avgProtein: Int?
    let avgSleep: Double?
    let creatineDays: Int

    init(logs: [DailyLog], weekStart: Date) {
        let end = weekStart.addingTimeInterval(7 * 86400)
        let week = logs.filter { $0.day >= weekStart && $0.day < end }
        func avg(_ v: [Double]) -> Double? { v.isEmpty ? nil : (v.reduce(0, +) / Double(v.count) * 10).rounded() / 10 }
        avgWeight = avg(week.compactMap(\.weight))
        lastWaist = week.sorted { $0.day > $1.day }.compactMap(\.waist).first
        avgKcal = avg(week.compactMap(\.kcal).map(Double.init)).map { Int($0) }
        avgProtein = avg(week.compactMap(\.protein).map(Double.init)).map { Int($0) }
        avgSleep = avg(week.compactMap(\.sleepHours))
        creatineDays = week.filter(\.creatine).count
    }
}

struct StatLine: View {
    let label: String
    let value: String?
    let delta: Double?
    let unit: String

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            if let delta, abs(delta) >= 0.05 {
                Text("\(delta > 0 ? "+" : "")\(delta.kg) \(unit)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(value ?? "—").monospacedDigit().foregroundStyle(value == nil ? Color.secondary : Color.primary)
        }
    }
}

struct DailyLogEditor: View {
    @Bindable var log: DailyLog

    var body: some View {
        NumberField(label: "Poids (matin)", unit: "kg", value: $log.weight)
        NumberField(label: "Tour de taille", unit: "cm", value: $log.waist)
        IntField(label: "Calories", unit: "kcal", value: $log.kcal)
        IntField(label: "Protéines", unit: "g", value: $log.protein)
        NumberField(label: "Sommeil", unit: "h", value: $log.sleepHours)
        NumberField(label: "Eau", unit: "L", value: $log.waterLiters)
        Toggle("Créatine prise (3–5 g)", isOn: $log.creatine)
    }
}

struct NumberField: View {
    let label: String
    let unit: String
    @Binding var value: Double?
    var body: some View {
        HStack {
            Text(label)
            Spacer()
            TextField("—", value: $value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
            Text(unit).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
        }
    }
}

struct IntField: View {
    let label: String
    let unit: String
    @Binding var value: Int?
    var body: some View {
        HStack {
            Text(label)
            Spacer()
            TextField("—", value: $value, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
            Text(unit).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
        }
    }
}

/// Applique le tableau de décision du programme à partir des 2–3 dernières semaines.
struct CalorieDecisionView: View {
    let logs: [DailyLog]

    static let table: [[String]] = [
        ["Poids stable, taille en baisse", "Continuer"],
        ["Poids en baisse doucement, force stable", "Continuer"],
        ["Baisse très rapide, force en baisse", "+100–150 kcal"],
        ["Poids et taille en hausse", "Réduire légèrement"],
        ["Poids stable, taille stable", "Réévaluer"]
    ]

    private struct Verdict { let text: String; let color: Color; let detail: String }

    private var verdict: Verdict? {
        let now = Calendar.startOfWeek(.now)
        let recent = WeekStats(logs: logs, weekStart: now.addingTimeInterval(-7 * 86400))   // semaine écoulée
        let current = WeekStats(logs: logs, weekStart: now)
        let older = WeekStats(logs: logs, weekStart: now.addingTimeInterval(-21 * 86400))  // il y a 3 semaines
        let olderAlt = WeekStats(logs: logs, weekStart: now.addingTimeInterval(-14 * 86400))
        guard let wNew = current.avgWeight ?? recent.avgWeight,
              let wOld = older.avgWeight ?? olderAlt.avgWeight else { return nil }
        let weeks = older.avgWeight != nil ? (current.avgWeight != nil ? 3.0 : 2.0) : (current.avgWeight != nil ? 2.0 : 1.0)
        let perWeek = (wNew - wOld) / weeks
        let waistNew = current.lastWaist ?? recent.lastWaist
        let waistOld = older.lastWaist ?? olderAlt.lastWaist
        let waistDelta = zip2(waistNew, waistOld).map { $0.0 - $0.1 }

        let detail = "Poids : \(perWeek >= 0 ? "+" : "")\(((perWeek * 100).rounded() / 100).kg) kg/sem" +
            (waistDelta.map { " · Taille : \($0 >= 0 ? "+" : "")\($0.kg) cm" } ?? " · Taille : —")

        let stable = abs(perWeek) < 0.2
        if perWeek <= -0.9 {
            return Verdict(text: "Baisse très rapide : si ta force baisse, ajoute 100–150 kcal.", color: .orange, detail: detail)
        }
        if perWeek < -0.2 {
            return Verdict(text: "Baisse douce : continue (vérifie que ta force reste stable).", color: .green, detail: detail)
        }
        if let wd = waistDelta {
            if stable && wd <= -0.5 { return Verdict(text: "Poids stable, taille en baisse : continue.", color: .green, detail: detail) }
            if perWeek >= 0.2 && wd >= 0.5 { return Verdict(text: "Poids et taille en hausse : réduis légèrement.", color: .red, detail: detail) }
            if stable && abs(wd) < 0.5 { return Verdict(text: "Poids et taille stables : réévalue l'apport et l'activité.", color: .yellow, detail: detail) }
        }
        if perWeek >= 0.2 {
            return Verdict(text: "Poids en hausse : surveille le tour de taille avant d'ajuster.", color: .yellow, detail: detail)
        }
        return Verdict(text: "Poids stable : renseigne ton tour de taille pour décider.", color: .secondary, detail: detail)
    }

    var body: some View {
        if let v = verdict {
            VStack(alignment: .leading, spacing: 4) {
                Label(v.text, systemImage: "lightbulb.fill").foregroundStyle(v.color)
                Text(v.detail).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        } else {
            Text("Pas encore assez de données : il faut 2 à 3 semaines de pesées pour comparer les moyennes hebdomadaires.")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        DisclosureGroup("Tableau de décision") {
            ForEach(Self.table.indices, id: \.self) { i in
                HStack(alignment: .top) {
                    Text(Self.table[i][0]).font(.caption)
                    Spacer()
                    Text(Self.table[i][1]).font(.caption.bold())
                }
            }
        }
    }
}

struct CheckInEditor: View {
    @Bindable var checkIn: WeeklyCheckIn
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        Form {
            Section("Semaine du \(checkIn.weekStart.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "fr_FR"))))") {
                NumberField(label: "Poids moyen", unit: "kg", value: $checkIn.avgWeight)
                NumberField(label: "Tour de taille", unit: "cm", value: $checkIn.waist)
                IntField(label: "Tractions strictes max", unit: "reps", value: $checkIn.maxPullups)
                HStack {
                    Text("Meilleure série tractions")
                    TextField("ex. 6/6/6/2", text: $checkIn.bestPullupSet).multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("Dips lestés")
                    TextField("ex. +5 kg 4×6", text: $checkIn.dips).multilineTextAlignment(.trailing)
                }
                NumberField(label: "Sommeil moyen", unit: "h", value: $checkIn.avgSleep)
                IntField(label: "Calories moyennes", unit: "kcal", value: $checkIn.avgKcal)
            }
            Section("Notes") {
                TextField("Douleurs, fatigue, motivation…", text: $checkIn.notes, axis: .vertical).lineLimit(2...6)
            }
            Section {
                Button {
                    UIPasteboard.general.string = checkIn.shareText
                    copied = true
                } label: {
                    Label(copied ? "Bilan copié !" : "Copier mon bilan", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                ShareLink(item: checkIn.shareText) { Label("Partager", systemImage: "square.and.arrow.up") }
            }
        }
        .navigationTitle("Bilan hebdomadaire")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("OK") { dismiss() } }
    }
}
