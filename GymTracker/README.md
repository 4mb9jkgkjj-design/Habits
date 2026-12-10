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

Trois onglets, épurés :

| Onglet | Contenu |
| --- | --- |
| **Aujourd'hui** | La séance du jour en grand, tes 7 pastilles de la semaine, la liste des exercices (séries × reps, charge conseillée) et un seul bouton **Commencer / Reprendre**. Le bouton ⇄ en haut à droite change de séance. |
| **Historique** | Compteurs (semaine, mois, année, semaines d'affilée), grille des 6 derniers mois, calendrier du mois et liste des séances. |
| **Plus** | Statistiques, cycles tractions & dips, poids / nutrition / bilans, programme détaillé, sécurité, réglages. |

Pendant une séance : saisie série par série, minuteur de repos, et une **Live Activity** (écran verrouillé +
**Dynamic Island**) qui affiche l'exercice en cours, les séries faites, le chrono de séance et le compte à rebours du repos.

### Widgets

- **Ma semaine** : petit widget d'accueil + écran verrouillé (cercle, rectangle, ligne) : séances de la semaine sur 5 et séance du jour.
- **Historique** : widget moyen avec la grille des 16 dernières semaines.

Les widgets lisent les séances via l'App Group `group.com.streetlifting.gymtracker` (activé pour le simulateur).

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
├── Shared/                          code commun app + widgets (historique, Live Activity)
├── GymWidgets/                      extension WidgetKit : widgets + Live Activity
└── Config/                          Info.plist de l'extension, entitlements (App Group)
```

Pour modifier un exercice ou une fourchette de reps, édite `Model/Program.swift` (garde le même `id` pour
conserver l'historique).
