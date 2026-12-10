import Foundation
import SwiftData

/// Conseil de charge / répétitions pour la prochaine séance d'un exercice.
struct Suggestion {
    var weight: Double
    var sets: Int
    var repMin: Int
    var repMax: Int
    var targetReps: Int
    var message: String
    var increase: Bool = false
    var cycleLabel: String? = nil
}

enum Progression {
    /// Séries réalisées lors de la dernière séance terminée contenant cet exercice.
    static func lastDoneSets(exerciseId: String, history: [WorkoutSession]) -> [SetLog] {
        for s in history.sorted(by: { $0.date > $1.date }) where s.finished {
            let done = s.sets(for: exerciseId).filter(\.done)
            if !done.isEmpty { return done }
        }
        return []
    }

    /// Double progression : on augmente la charge quand le haut de la fourchette
    /// est atteint sur toutes les séries.
    static func doubleProgression(_ ex: Exercise, history: [WorkoutSession]) -> Suggestion {
        let last = lastDoneSets(exerciseId: ex.id, history: history)
        guard !last.isEmpty else {
            return Suggestion(weight: 0, sets: ex.sets, repMin: ex.repMin, repMax: ex.repMax, targetReps: ex.repMin,
                              message: "Première séance : choisis une charge qui laisse 1–2 reps en réserve.")
        }
        let w = last.map(\.weight).max() ?? 0
        let atTop = last.count >= ex.sets && last.allSatisfy { $0.reps >= ex.repMax }
        let repsText = last.map { "\($0.reps)" }.joined(separator: " / ")

        if atTop {
            if ex.increment > 0 {
                return Suggestion(weight: w + ex.increment, sets: ex.sets, repMin: ex.repMin, repMax: ex.repMax,
                                  targetReps: ex.repMin,
                                  message: "Dernière fois \(w.kg) kg : \(repsText). Haut de fourchette atteint → +\(ex.increment.kg) kg.",
                                  increase: true)
            }
            return Suggestion(weight: w, sets: ex.sets, repMin: ex.repMin, repMax: ex.repMax, targetReps: ex.repMax,
                              message: "Haut de fourchette atteint : ralentis le tempo ou ajoute un lest léger.",
                              increase: true)
        }
        let minReps = last.map(\.reps).min() ?? ex.repMin
        let target = min(ex.repMax, max(ex.repMin, minReps + 1))
        let tip = ex.kind == .isolation
            ? "Gagne 1–2 reps avant de prendre le poids supérieur."
            : "Même charge, vise +1 rep sur les séries les plus faibles."
        return Suggestion(weight: w, sets: ex.sets, repMin: ex.repMin, repMax: ex.repMax, targetReps: target,
                          message: "Dernière fois \(w.kg) kg : \(repsText). \(tip)")
    }

    static func suggestion(for ex: Exercise, day: DayType, state: AppState, history: [WorkoutSession]) -> Suggestion {
        switch ex.kind {
        case .compound, .isolation:
            return doubleProgression(ex, history: history)
        case .pullup:
            let p = PullupCycle.prescription(day: day, state: state)
            return fromPrescription(p, exerciseId: ex.id, history: history)
        case .dipsWeighted:
            return fromPrescription(DipsCycle.prescription(state: state), exerciseId: ex.id, history: history)
        case .dipsBodyweight:
            let last = lastDoneSets(exerciseId: ex.id, history: history)
            var s = fromPrescription(DipsCycle.secondary, exerciseId: ex.id, history: history)
            if let minR = last.map(\.reps).min() {
                s.targetReps = min(12, max(8, minR + 1))
                s.message = "Dernière fois : \(last.map { "\($0.reps)" }.joined(separator: " / ")). Ajoute des reps en gardant une marge."
            }
            return s
        }
    }

    private static func fromPrescription(_ p: Prescription, exerciseId: String, history: [WorkoutSession]) -> Suggestion {
        let lastLoad = lastDoneSets(exerciseId: exerciseId, history: history).map(\.weight).max() ?? 0
        let weight = p.addedLoad ?? lastLoad
        let msg: String
        if p.isTest {
            msg = "Test : une seule série, stricte, bras tendus, menton au-dessus de la barre, sans balancement."
        } else if p.addedLoad == nil {
            msg = "Charge libre : dernière charge +\(lastLoad.kg) kg. Monte par petits paliers, jamais à l'échec."
        } else {
            msg = "Repos 2–3 min · 1–2 reps en réserve · descente contrôlée."
        }
        return Suggestion(weight: weight, sets: p.sets, repMin: p.repMin, repMax: p.repMax,
                          targetReps: p.isTest ? 0 : p.repMax, message: msg, cycleLabel: p.label)
    }

    /// Crée une séance pré-remplie avec les charges et répétitions conseillées.
    @discardableResult
    static func startSession(day: DayType, state: AppState, history: [WorkoutSession], context: ModelContext) -> WorkoutSession {
        let session = WorkoutSession(day: day)
        context.insert(session)
        for (order, ex) in day.exercises.enumerated() {
            if ex.requiresDipsClearance && !state.dipsUnlocked { continue }
            let s = suggestion(for: ex, day: day, state: state, history: history)
            for i in 0..<s.sets {
                let log = SetLog(exercise: ex, order: order, index: i, weight: s.weight, reps: s.targetReps,
                                 targetMin: s.repMin, targetMax: s.repMax)
                context.insert(log)
                log.session = session
            }
        }
        try? context.save()
        return session
    }

    /// 1RM estimé (Epley). Pour les mouvements au poids du corps, renvoie le lest équivalent.
    static func estimated1RM(weight: Double, reps: Int, bodyweightExercise: Bool, bodyweight: Double) -> Double {
        guard reps > 0 else { return 0 }
        let total = bodyweightExercise ? bodyweight + weight : weight
        let e = reps == 1 ? total : total * (1 + Double(reps) / 30)
        return bodyweightExercise ? e - bodyweight : e
    }

    /// Vrai si toutes les séries prévues ont atteint la cible — pour valider une semaine de cycle.
    static func hitTargets(_ sets: [SetLog]) -> Bool {
        !sets.isEmpty && sets.allSatisfy { $0.done && $0.reps >= $0.targetMax }
    }
}
