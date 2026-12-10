import Foundation
import Observation

/// Réglages et position dans les cycles, persistés dans UserDefaults.
@Observable
final class AppState {
    private let d = UserDefaults.standard

    var pullPhase: Int { didSet { d.set(pullPhase, forKey: "pullPhase") } }
    var pullWeek: Int { didSet { d.set(pullWeek, forKey: "pullWeek") } }
    var pullStep: Int { didSet { d.set(pullStep, forKey: "pullStep") } }

    var dipsCleared: Bool { didSet { d.set(dipsCleared, forKey: "dipsCleared") } }
    var dipsPainFree: Bool { didSet { d.set(dipsPainFree, forKey: "dipsPainFree") } }
    var dipsPhase: Int { didSet { d.set(dipsPhase, forKey: "dipsPhase") } }
    var dipsLevel: Int { didSet { d.set(dipsLevel, forKey: "dipsLevel") } }
    var dipsStep: Int { didSet { d.set(dipsStep, forKey: "dipsStep") } }

    var bodyweight: Double { didSet { d.set(bodyweight, forKey: "bodyweight") } }
    var programStart: Date { didSet { d.set(programStart, forKey: "programStart") } }
    var lastDeload: Date? { didSet { d.set(lastDeload, forKey: "lastDeload") } }

    var kcalTarget: Int { didSet { d.set(kcalTarget, forKey: "kcalTarget") } }
    var proteinTarget: Int { didSet { d.set(proteinTarget, forKey: "proteinTarget") } }
    var carbsTarget: Int { didSet { d.set(carbsTarget, forKey: "carbsTarget") } }
    var fatTarget: Int { didSet { d.set(fatTarget, forKey: "fatTarget") } }

    /// Les dips ne sont débloqués qu'avec un avis médical favorable ET aucune douleur.
    var dipsUnlocked: Bool { dipsCleared && dipsPainFree }

    init() {
        let d = UserDefaults.standard
        d.register(defaults: [
            "pullPhase": 1, "pullWeek": 1, "pullStep": 1,
            "dipsCleared": false, "dipsPainFree": false,
            "dipsPhase": 1, "dipsLevel": 1, "dipsStep": 1,
            "bodyweight": 90.0,
            "kcalTarget": 2700, "proteinTarget": 170, "carbsTarget": 320, "fatTarget": 75
        ])
        pullPhase = d.integer(forKey: "pullPhase")
        pullWeek = d.integer(forKey: "pullWeek")
        pullStep = d.integer(forKey: "pullStep")
        dipsCleared = d.bool(forKey: "dipsCleared")
        dipsPainFree = d.bool(forKey: "dipsPainFree")
        dipsPhase = d.integer(forKey: "dipsPhase")
        dipsLevel = d.integer(forKey: "dipsLevel")
        dipsStep = d.integer(forKey: "dipsStep")
        bodyweight = d.double(forKey: "bodyweight")
        kcalTarget = d.integer(forKey: "kcalTarget")
        proteinTarget = d.integer(forKey: "proteinTarget")
        carbsTarget = d.integer(forKey: "carbsTarget")
        fatTarget = d.integer(forKey: "fatTarget")
        lastDeload = d.object(forKey: "lastDeload") as? Date
        if let start = d.object(forKey: "programStart") as? Date {
            programStart = start
        } else {
            let start = Calendar.startOfWeek(.now)
            programStart = start
            d.set(start, forKey: "programStart")
        }
    }

    /// Semaine du programme (1, 2, …) depuis la date de début.
    var programWeek: Int {
        let days = Calendar.current.dateComponents([.day], from: Calendar.startOfWeek(programStart),
                                                   to: Calendar.startOfWeek(.now)).day ?? 0
        return max(1, days / 7 + 1)
    }

    /// Semaines écoulées depuis la dernière semaine allégée (ou le début).
    var weeksSinceDeload: Int {
        let ref = lastDeload ?? programStart
        let days = Calendar.current.dateComponents([.day], from: ref, to: .now).day ?? 0
        return max(0, days / 7)
    }

    /// Une semaine allégée est conseillée toutes les 6 à 8 semaines.
    var deloadDue: Bool { weeksSinceDeload >= 6 }

    /// Signalement d'une douleur sternale : on reverrouille immédiatement les dips.
    func reportSternumPain() {
        dipsPainFree = false
    }
}
