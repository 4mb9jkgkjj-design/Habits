import Foundation

/// Type d'exercice : détermine la logique de progression et le temps de repos.
enum ExerciseKind: String, Codable {
    case compound      // polyarticulaire : double progression, repos 2–3 min
    case isolation     // isolation : +1–2 reps avant d'augmenter, repos 90 s
    case pullup        // tractions : prescription issue du cycle tractions
    case dipsWeighted  // dips lestés : prescription issue du cycle dips
    case dipsBodyweight
}

struct Exercise: Identifiable, Hashable {
    let id: String
    let name: String
    let sets: Int
    let repMin: Int
    let repMax: Int
    let kind: ExerciseKind
    var perSide: Bool = false
    /// Pas d'augmentation de charge (kg)
    var increment: Double = 2.5
    var note: String? = nil

    var requiresDipsClearance: Bool { kind == .dipsWeighted || kind == .dipsBodyweight }
    /// La charge saisie correspond à un lest (poids du corps + lest)
    var isBodyweight: Bool { kind == .pullup || requiresDipsClearance }

    var restSeconds: Int {
        switch kind {
        case .pullup, .dipsWeighted: return 180
        case .compound, .dipsBodyweight: return 150
        case .isolation: return 90
        }
    }

    var repRangeText: String {
        let reps = repMin == repMax ? "\(repMin)" : "\(repMin)–\(repMax)"
        return "\(sets)×\(reps)" + (perSide ? " / jambe" : "")
    }
}

enum DayType: String, CaseIterable, Codable, Identifiable {
    case upper, lower, push, pull, legs, rest
    var id: String { rawValue }

    var title: String {
        switch self {
        case .upper: return "Upper"
        case .lower: return "Lower"
        case .push: return "Push"
        case .pull: return "Pull"
        case .legs: return "Legs"
        case .rest: return "Repos"
        }
    }

    var symbol: String {
        switch self {
        case .upper: return "figure.strengthtraining.traditional"
        case .lower: return "figure.step.training"
        case .push: return "arrow.up.circle.fill"
        case .pull: return "arrow.down.circle.fill"
        case .legs: return "figure.run"
        case .rest: return "bed.double.fill"
        }
    }

    /// Jour de la semaine (lundi = 1 … dimanche = 7)
    static func forWeekday(_ isoWeekday: Int) -> DayType {
        switch isoWeekday {
        case 1: return .upper
        case 2: return .lower
        case 4: return .push
        case 5: return .pull
        case 6: return .legs
        default: return .rest
        }
    }

    static func forDate(_ date: Date) -> DayType {
        forWeekday(Calendar.isoWeekday(of: date))
    }

    var exercises: [Exercise] { Program.exercises(for: self) }
}

enum Program {
    static let weekPlan: [(day: String, type: DayType)] = [
        ("Lundi", .upper), ("Mardi", .lower), ("Mercredi", .rest),
        ("Jeudi", .push), ("Vendredi", .pull), ("Samedi", .legs), ("Dimanche", .rest)
    ]

    static func exercises(for day: DayType) -> [Exercise] {
        switch day {
        case .upper:
            return [
                Exercise(id: "tractions", name: "Tractions pronation", sets: 5, repMin: 3, repMax: 4, kind: .pullup,
                         note: "Prescription selon ton cycle tractions (force technique)."),
                Exercise(id: "dips_pdc", name: "Dips (poids du corps)", sets: 3, repMin: 8, repMax: 12, kind: .dipsBodyweight,
                         note: "Uniquement après autorisation médicale."),
                Exercise(id: "dc_halteres", name: "Développé couché haltères", sets: 3, repMin: 6, repMax: 10, kind: .compound, increment: 2),
                Exercise(id: "rowing_appuye", name: "Rowing poitrine appuyée", sets: 3, repMin: 8, repMax: 12, kind: .compound),
                Exercise(id: "di_halteres", name: "Développé incliné haltères", sets: 2, repMin: 8, repMax: 12, kind: .compound, increment: 2),
                Exercise(id: "elev_laterales", name: "Élévations latérales", sets: 3, repMin: 12, repMax: 20, kind: .isolation, increment: 1)
            ]
        case .lower:
            return [
                Exercise(id: "belt_squat", name: "Belt squat", sets: 3, repMin: 6, repMax: 10, kind: .compound, increment: 5),
                Exercise(id: "sdt_roumain", name: "Soulevé de terre roumain", sets: 3, repMin: 8, repMax: 10, kind: .compound, increment: 5),
                Exercise(id: "leg_curl_assis", name: "Leg curl assis", sets: 3, repMin: 10, repMax: 15, kind: .isolation),
                Exercise(id: "leg_extension", name: "Leg extension", sets: 3, repMin: 10, repMax: 15, kind: .isolation),
                Exercise(id: "mollets_debout", name: "Mollets debout", sets: 3, repMin: 10, repMax: 15, kind: .isolation, increment: 5),
                Exercise(id: "crunch_poulie", name: "Crunch poulie", sets: 3, repMin: 10, repMax: 15, kind: .isolation)
            ]
        case .push:
            return [
                Exercise(id: "dips_lestes", name: "Dips lestés", sets: 4, repMin: 5, repMax: 8, kind: .dipsWeighted,
                         note: "Prescription selon ton cycle dips — après autorisation."),
                Exercise(id: "di_halteres", name: "Développé incliné haltères", sets: 3, repMin: 8, repMax: 12, kind: .compound, increment: 2),
                Exercise(id: "dev_epaules_machine", name: "Développé épaules machine", sets: 3, repMin: 8, repMax: 12, kind: .compound),
                Exercise(id: "elev_laterales", name: "Élévations latérales", sets: 3, repMin: 12, repMax: 20, kind: .isolation, increment: 1),
                Exercise(id: "ext_triceps_poulie", name: "Extension triceps poulie", sets: 3, repMin: 10, repMax: 15, kind: .isolation)
            ]
        case .pull:
            return [
                Exercise(id: "tractions", name: "Tractions pronation", sets: 4, repMin: 4, repMax: 6, kind: .pullup,
                         note: "Prescription selon ton cycle tractions (volume)."),
                Exercise(id: "tirage_vertical", name: "Tirage vertical", sets: 3, repMin: 8, repMax: 12, kind: .compound),
                Exercise(id: "rowing_poulie_basse", name: "Rowing poulie basse", sets: 3, repMin: 8, repMax: 12, kind: .compound),
                Exercise(id: "oiseau_machine", name: "Oiseau machine", sets: 3, repMin: 12, repMax: 20, kind: .isolation),
                Exercise(id: "curl_incline", name: "Curl incliné haltères", sets: 3, repMin: 8, repMax: 12, kind: .isolation, increment: 2),
                Exercise(id: "curl_marteau", name: "Curl marteau", sets: 2, repMin: 10, repMax: 15, kind: .isolation, increment: 2)
            ]
        case .legs:
            return [
                Exercise(id: "hip_thrust", name: "Hip thrust", sets: 3, repMin: 8, repMax: 12, kind: .compound, increment: 5),
                Exercise(id: "bulgarian", name: "Bulgarian split squat", sets: 3, repMin: 8, repMax: 10, kind: .compound, perSide: true, increment: 2),
                Exercise(id: "leg_curl", name: "Leg curl", sets: 3, repMin: 10, repMax: 15, kind: .isolation),
                Exercise(id: "presse", name: "Presse à cuisses", sets: 3, repMin: 10, repMax: 15, kind: .compound, increment: 10),
                Exercise(id: "abducteurs", name: "Abducteurs machine", sets: 2, repMin: 12, repMax: 20, kind: .isolation),
                Exercise(id: "releves_genoux", name: "Relevés de genoux suspendu", sets: 3, repMin: 10, repMax: 15, kind: .isolation, increment: 0)
            ]
        case .rest:
            return []
        }
    }

    /// Tous les exercices uniques (pour les statistiques)
    static var allExercises: [Exercise] {
        var seen = Set<String>()
        var result: [Exercise] = []
        for day in DayType.allCases {
            for ex in exercises(for: day) where !seen.contains(ex.id) {
                seen.insert(ex.id)
                result.append(ex)
            }
        }
        return result
    }

    static func exercise(id: String) -> Exercise? {
        allExercises.first { $0.id == id }
    }
}

extension Calendar {
    /// Lundi = 1 … Dimanche = 7
    static func isoWeekday(of date: Date) -> Int {
        let w = Calendar.current.component(.weekday, from: date) // dimanche = 1
        return w == 1 ? 7 : w - 1
    }

    static var iso: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.locale = Locale(identifier: "fr_FR")
        c.timeZone = .current
        return c
    }

    static func startOfWeek(_ date: Date) -> Date {
        let c = Calendar.iso
        return c.date(from: c.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)) ?? c.startOfDay(for: date)
    }
}
