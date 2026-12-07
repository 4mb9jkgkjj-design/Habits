# Streak pour iOS — portage SwiftUI natif

Portage en **SwiftUI natif** (iOS 17+) de [Streak](https://github.com/InlitX/streak), le suivi d'habitudes
minimaliste écrit à l'origine en Flutter, **avec tous ses widgets iOS**.

> **Based on Streak by InlitX** — GPL-3.0-only, avec les conditions additionnelles de
> [`ADDITIONAL_TERMS.md`](ADDITIONAL_TERMS.md). Cette mention s'affiche aussi dans l'app
> (Réglages › À propos), comme l'exige l'article 2 de ces conditions.

## Ce qui est porté

| Partie | Contenu |
|---|---|
| **Habitudes** | à faire / à éviter / quantité, objectif par jour, unité, minutes ; rythme quotidien, X fois par semaine ou par mois, certains jours, tous les X jours ; icônes SF Symbols, 35 couleurs, catégories, archivage, réordonnancement, rappels |
| **Séries** | série actuelle, record, régularité sur 90 jours (même calcul que `habit.dart`), jours sans écart, argent économisé |
| **Fiche habitude** | calendrier mensuel cliquable, carte de chaleur sur 1 an, graphique des 12 dernières semaines |
| **Tâches** | échéance, heure, rappel, priorité, notes, « reporter à demain », tâches terminées |
| **Focus** | minuteur ou chronomètre lié à une habitude, pause de 5 min, historique ; **Live Activity + Dynamic Island** ; crédite automatiquement l'habitude |
| **Statistiques** | journées parfaites d'affilée, records, activité annuelle, taux de réussite sur 30 jours, réussite par jour de la semaine, classement par régularité |
| **Réglages** | thème, début de semaine, heure de début de journée (0–6 h), export/import JSON, effacement |
| **Widgets** | Habits (semaine), Today, Stats, Tasks, Heatmap (configurable), Focus, Live Activity : **le code Swift d'origine est repris quasiment tel quel** |

**Non porté pour l'instant** : la « chambre » décorative, l'île de bureau, l'écran d'accueil (onboarding),
les notes, les livres, les vacances et jours de repos, les sous-étapes, Santé (pas), les sons,
l'import depuis d'autres apps et la synchro par dossier.

## Comment les widgets communiquent avec l'app

Les widgets d'origine lisent un JSON (`habits_data`, `todos_data`, `widget_strings`) dans l'App Group,
et rangent les coches faites depuis le widget dans une file `pending_actions`.
`Streak/Store/WidgetSync.swift` écrit exactement ce format, et `AppStore.drainWidgetActions()` applique
la file à chaque retour dans l'app. Les liens `streak://open?...` ouvrent la bonne page.

## Structure

```
Shared/          → cibles Streak ET StreakWidgets
  AppGroup.swift  FocusAttributes.swift  Payload.swift  Style.swift
Streak/          → cible de l'app
  App/  Models/  Store/  Services/  Views/  Assets.xcassets
StreakWidgets/   → cible de l'extension de widgets
project.yml      → (facultatif) génération automatique du projet avec XcodeGen
```

## Installation dans Xcode

### Option A — automatique avec XcodeGen (recommandé)

1. Sur ton Mac : `brew install xcodegen`
2. Dans `project.yml` et `Shared/AppGroup.swift`, remplace `com.tonnom` et `group.com.streak.app`
   par tes propres identifiants.
3. Dans le dossier du dépôt : `xcodegen generate`, puis ouvre `Streak.xcodeproj`.
4. Pour chaque cible (*Signing & Capabilities*), choisis ta **Team**, puis lance l'app.

### Option B — à la main

1. **Projet** : *File › New › Project › iOS › App* → nom `Streak`, interface **SwiftUI**, langage **Swift**.
   Cible : *Minimum Deployments* **iOS 17.0**.
2. Supprime les fichiers générés `ContentView.swift`, `StreakApp.swift` et `Assets.xcassets`, puis glisse
   le contenu du dossier `Streak/` dans le projet (cible **Streak**).
3. **Widgets** : *File › New › Target › Widget Extension* → nom `StreakWidgets`.
   Coche **Include Live Activity**, décoche *Include Control* et *Include Configuration App Intent*.
   Supprime tous les fichiers `.swift` générés, puis glisse ceux de `StreakWidgets/` (cible **StreakWidgets** seulement).
4. **Fichiers partagés** : glisse le dossier `Shared/` et coche **les deux cibles**.
5. **App Group** : dans *Signing & Capabilities* de **chaque** cible → *+ Capability* → **App Groups** →
   ajoute le même identifiant (ex. `group.com.tonnom.streak`), puis recopie-le dans `Shared/AppGroup.swift`.
6. **Cible Streak › Info** : ajoute
   - `Supports Live Activities` (`NSSupportsLiveActivities`) = `YES`
   - *URL Types* : un type avec *URL Schemes* = `streak`
7. Si Xcode affiche des erreurs de concurrence (Xcode 26 et ultérieur), règle dans *Build Settings* des deux cibles :
   **Swift Language Version = Swift 5** et **Default Actor Isolation = nonisolated**.
8. Lance l'app, crée des habitudes, puis ajoute les widgets « Streak » depuis l'écran d'accueil.

## Dépannage

- **Les widgets affichent « Ouvre Streak pour synchroniser »** → l'App Group n'est pas le même dans les
  deux cibles, ou il ne correspond pas à `AppGroup.id`.
- **« Cannot find 'Payload' / 'Color(argb:)' in scope »** → un fichier de `Shared/` n'est pas coché pour
  l'une des deux cibles.
- **« 'main' attribute can only apply to one type »** → il reste un fichier généré par Xcode avec `@main`.
- **Pas de Live Activity** → la clé `NSSupportsLiveActivities` manque, ou les Activités en direct sont
  désactivées dans Réglages › Streak.

## Licence

GPL-3.0-only (voir [`LICENSE`](LICENSE)) avec la mention d'attribution de [`ADDITIONAL_TERMS.md`](ADDITIONAL_TERMS.md).
Les fichiers de `StreakWidgets/` et `Shared/` viennent de `ios/StreakWidgets` du projet d'origine
(seul `Payload.swift` a été modifié, pour lire l'identifiant d'App Group).
