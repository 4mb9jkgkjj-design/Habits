import Foundation

/// Ce qu'il faut faire aujourd'hui pour un exercice piloté par un cycle.
struct Prescription {
    var sets: Int
    var repMin: Int
    var repMax: Int
    /// Lest imposé (kg). nil = charge libre, choisie selon tes sensations.
    var addedLoad: Double?
    var label: String
    var isTest: Bool = false
    var isDeload: Bool = false

    var repsText: String { repMin == repMax ? "\(repMin)" : "\(repMin)–\(repMax)" }
    var summary: String {
        if isTest { return label }
        var s = "\(sets)×\(repsText)"
        if let l = addedLoad { s += l > 0 ? " à +\(l.kg) kg" : " au poids du corps" }
        return s
    }
}

// MARK: - Tractions

enum PullupCycle {
    static let phaseNames = [1: "Consolidation au poids du corps", 2: "Introduction du lest", 3: "Force et endurance"]

    static let mondayPhase1: [(Int, Int)] = [(5, 3), (5, 3), (5, 4), (5, 4), (5, 4), (5, 5), (4, 3)]
    static let fridayPhase1: [(Int, Int)] = [(4, 4), (4, 5), (4, 5), (4, 6), (4, 6), (4, 6), (3, 4)]

    /// Phase 2 : +2,5 kg tous les 3 paliers, reps 3 → 4 → 5, jusqu'à +15 kg.
    static let phase2MaxStep = 18
    static func phase2(step: Int) -> (load: Double, reps: Int) {
        let s = max(1, step)
        let load = 2.5 * Double((s + 2) / 3)
        let reps = 3 + (s - 1) % 3
        return (load, reps)
    }

    static func prescription(day: DayType, state: AppState) -> Prescription {
        switch state.pullPhase {
        case 1:
            let w = state.pullWeek
            if w >= 8 {
                return day == .upper
                    ? Prescription(sets: 1, repMin: 1, repMax: 30, addedLoad: 0,
                                   label: "Semaine 8 — Test maximal strict (si reposé et sans douleur)", isTest: true)
                    : Prescription(sets: 3, repMin: 4, repMax: 4, addedLoad: 0, label: "Semaine 8 — Volume léger après le test")
            }
            let table = day == .upper ? mondayPhase1 : fridayPhase1
            let (sets, reps) = table[min(max(w, 1), 7) - 1]
            return Prescription(sets: sets, repMin: reps, repMax: reps, addedLoad: 0,
                                label: "Phase 1 · Semaine \(w)" + (w == 7 ? " (allégée)" : ""),
                                isDeload: w == 7)
        case 2:
            if day == .upper {
                let p = phase2(step: state.pullStep)
                return Prescription(sets: 4, repMin: p.reps, repMax: p.reps, addedLoad: p.load,
                                    label: "Phase 2 · Palier \(state.pullStep)")
            }
            return Prescription(sets: 4, repMin: 6, repMax: 8, addedLoad: 0, label: "Phase 2 · Volume au poids du corps")
        default:
            if day == .upper {
                return Prescription(sets: 4, repMin: 3, repMax: 5, addedLoad: nil, label: "Phase 3 · Lesté lourd")
            }
            return Prescription(sets: 4, repMin: 6, repMax: 10, addedLoad: 0, label: "Phase 3 · Poids du corps")
        }
    }

    static func advance(_ state: AppState) {
        switch state.pullPhase {
        case 1:
            if state.pullWeek < 8 { state.pullWeek += 1 }
        case 2:
            if state.pullStep < phase2MaxStep { state.pullStep += 1 } else { state.pullPhase = 3 }
        default: break
        }
    }
}

// MARK: - Dips

enum DipsCycle {
    static let phaseNames = [1: "Force et volume", 2: "Force maximale", 3: "Préparation au 1RM"]

    static func phase1(level: Int) -> (load: Double, reps: Int) {
        let l = min(max(level, 1), 9)
        return (5 + 2.5 * Double((l - 1) / 3), 6 + (l - 1) % 3)
    }

    static let phase2Blocks: [(sets: Int, reps: Int, label: String)] = [
        (5, 3, "5×3"), (4, 3, "4×3"), (4, 2, "4×2"), (5, 1, "Singles techniques")
    ]

    static func prescription(state: AppState) -> Prescription {
        switch state.dipsPhase {
        case 1:
            let p = phase1(level: state.dipsLevel)
            return Prescription(sets: 4, repMin: p.reps, repMax: p.reps, addedLoad: p.load,
                                label: "Phase 1 · Niveau \(state.dipsLevel)")
        case 2:
            let b = phase2Blocks[min(max(state.dipsStep, 1), phase2Blocks.count) - 1]
            return Prescription(sets: b.sets, repMin: b.reps, repMax: b.reps, addedLoad: nil,
                                label: "Phase 2 · \(b.label) — charge progressive, sans échec")
        default:
            return Prescription(sets: 3, repMin: 1, repMax: 2, addedLoad: nil,
                                label: "Phase 3 · Volume réduit, lourd mais maîtrisé")
        }
    }

    static let secondary = Prescription(sets: 3, repMin: 8, repMax: 12, addedLoad: 0,
                                        label: "Séance secondaire · poids du corps")

    static func advance(_ state: AppState) {
        switch state.dipsPhase {
        case 1:
            if state.dipsLevel < 9 { state.dipsLevel += 1 } else { state.dipsPhase = 2; state.dipsStep = 1 }
        case 2:
            if state.dipsStep < phase2Blocks.count { state.dipsStep += 1 } else { state.dipsPhase = 3 }
        default: break
        }
    }
}

// MARK: - Objectifs long terme

enum Goals {
    static let pullupReps = 20
    static let weightedPullupLoad = 15.0
    static let weightedPullupReps = 10
    static let dips1RM = 50.0
    static let dips1RMNext = 60.0
}

extension Double {
    /// Formatage court : 2.5 → "2,5", 30 → "30"
    var kg: String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 2
        return f.string(from: NSNumber(value: self)) ?? "\(self)"
    }
}
