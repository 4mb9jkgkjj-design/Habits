# Gym Tracker — ULPPL & Streetlifting (iOS natif)

App SwiftUI native (iOS 17+, SwiftData, Swift Charts, sans dépendance) qui embarque ton programme :
musculation ULPPL sur 5 jours, cycles tractions et dips, surcharge progressive, alimentation et récupération.

## Ouvrir et lancer

1. Sur un Mac avec **Xcode 16 ou plus récent**, ouvre `GymTracker/GymTracker.xcodeproj`.
2. Cible `GymTracker` → *Signing & Capabilities* → choisis ton équipe (un Apple ID gratuit suffit pour ton iPhone).
3. Change si besoin le *Bundle Identifier* (`com.streetlifting.gymtracker`).
4. Branche ton iPhone (ou choisis un simulateur) et lance avec ⌘R.

Les données restent sur le téléphone (SwiftData), aucun compte ni serveur.

## Ce que fait l'app

| Onglet | Contenu |
| --- | --- |
| **Aujourd'hui** | Séance du jour (Lundi Upper, Mardi Lower, Jeudi Push, Vendredi Pull, Samedi Legs), charges et répétitions proposées, lancement d'une séance, historique, rappel de semaine allégée toutes les 6 semaines. |
| **Séance** | Saisie série par série (charge, reps, validée), minuteur de repos automatique (3 min tractions et dips lestés, 2 min 30 polyarticulaires, 90 s isolation) avec notification, ajout ou suppression de séries, notes, signalement d'un pincement au sternum. |
| **Cycles** | Tractions : phase 1 (semaines 1–7 lundi et vendredi, test en semaine 8), phase 2 (lest +2,5 → +15 kg), phase 3. Dips : niveaux 1–9 (+5 → +10 kg), force maximale (5×3 → singles), préparation au 1RM. Objectifs 20 tractions, +15 kg ×10, dips +50 puis +60 kg. |
| **Suivi** | Journal quotidien (poids du matin, tour de taille, kcal, protéines, sommeil, eau, créatine), moyennes de la semaine, aide à la décision « 2 700 kcal : ça fonctionne ? » d'après le tableau du programme, bilan hebdomadaire pré-rempli avec **Copier mon bilan** et partage. |
| **Stats** | Par exercice : charge max, 1RM estimé (lest équivalent pour tractions et dips), meilleure série, ligne d'objectif. Courbes du poids (pesées et moyenne hebdo) et du tour de taille. |
| **Plan** | Programme détaillé jour par jour, règles de surcharge progressive, objectifs, alimentation (cibles modifiables, répartition des protéines, journée type halal), compléments, récupération, sécurité, réglages. |

### Double progression automatique

Pour chaque exercice, l'app regarde ta dernière séance terminée :
- toutes les séries en haut de fourchette → **charge + palier** (flèche verte) ;
- sinon même charge, objectif +1 rep sur les séries les plus faibles (isolation : 1–2 reps avant d'augmenter).

Tractions et dips lestés suivent leur cycle. En fin de séance, l'app propose de **valider la semaine ou le palier**
si toutes les séries ont atteint la cible ; sinon tu répètes.

### Sécurité dips (sternum)

Les dips (poids du corps et lestés) sont **verrouillés** tant que les deux cases *Évaluation médicale favorable*
et *Reprise sans aucun pincement* ne sont pas cochées (Plan → Sécurité). Signaler une douleur pendant une séance
les reverrouille et affiche les numéros d'urgence (15 / 112). L'app ne remplace pas un avis médical.

## Structure

```
GymTracker/
├── GymTracker.xcodeproj
└── GymTracker/
    ├── App/GymTrackerApp.swift      point d'entrée, onglets
    ├── Model/Program.swift          exercices, séries × reps, jours
    ├── Model/Cycles.swift           cycles tractions et dips, objectifs
    ├── Model/AppState.swift         position dans les cycles, réglages
    ├── Model/Records.swift          SwiftData : séances, séries, journal, bilans
    ├── Logic/Progression.swift      double progression, 1RM estimé, création de séance
    ├── Logic/RestTimer.swift        minuteur de repos et notification
    └── Views/                       écrans SwiftUI
```

Pour modifier un exercice ou une fourchette de reps, édite `Model/Program.swift` (garde le même `id` pour
conserver l'historique).
