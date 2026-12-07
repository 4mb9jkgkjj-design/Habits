# Habits — app iOS de suivi d'habitudes + widget

App SwiftUI (iOS 17+) pour suivre ses habitudes quotidiennes, avec un **widget interactif** :
on coche ses habitudes directement depuis l'écran d'accueil ou l'écran verrouillé.

## Fonctionnalités

- Ajouter, modifier, supprimer et réordonner des habitudes (nom, emoji, couleur)
- Cocher une habitude du jour, progression du jour en anneau
- Séries (série en cours, record), total, historique des 7 et 35 derniers jours
- Widget **petit / moyen / grand** avec boutons pour cocher sans ouvrir l'app
- Widgets **écran verrouillé** (circulaire, rectangulaire, en ligne)
- Remise à zéro automatique du widget à minuit

## Structure

```
Shared/            → à cocher dans les DEUX cibles (app + widget)
  Habit.swift
  HabitStorage.swift
  ToggleHabitIntent.swift
Habits/            → cible de l'app
  HabitsApp.swift
  HabitStore.swift
  ContentView.swift
  HabitDetailView.swift
  HabitFormView.swift
HabitsWidget/      → cible du widget
  HabitsWidgetBundle.swift
  HabitsWidget.swift
```

## Installation dans Xcode (pas à pas)

1. **Créer le projet** : Xcode → *File › New › Project › iOS › App*
   - Product Name : `Habits` · Interface : **SwiftUI** · Language : **Swift** · Storage : **None**
   - Dans la cible, *Minimum Deployments* : **iOS 17.0**
2. **Supprimer** les fichiers `ContentView.swift` et `HabitsApp.swift` générés par Xcode
   (*Move to Trash*), puis glisser les fichiers du dossier `Habits/` dans le projet.
3. **Ajouter le widget** : *File › New › Target › Widget Extension*
   - Product Name : `HabitsWidget`
   - **Décocher** « Include Live Activity », « Include Control » et « Include Configuration App Intent »
   - Cliquer *Activate* si Xcode le propose
   - Supprimer les fichiers Swift générés dans le dossier `HabitsWidget` et glisser à la place ceux de ce dépôt
     (cible : **HabitsWidgetExtension** uniquement)
4. **Fichiers partagés** : glisser le dossier `Shared/` dans le projet et, dans la fenêtre d'ajout,
   cocher **les deux cibles** `Habits` **et** `HabitsWidgetExtension`.
   (Ou ensuite : sélectionner chaque fichier → panneau de droite → *Target Membership*.)
5. **App Group** (pour que l'app et le widget partagent les données) :
   - Cible `Habits` → *Signing & Capabilities* → **+ Capability** → **App Groups** → `+` →
     `group.com.TONNOM.habits`
   - Cible `HabitsWidgetExtension` → même chose, **en cochant le même groupe**
   - Dans `Shared/HabitStorage.swift`, remplacer `appGroupID` par cet identifiant exact.
   - Choisir ta *Team* dans *Signing* pour les deux cibles.
6. **Lancer** l'app sur un iPhone ou le simulateur (iOS 17+), ajouter quelques habitudes,
   puis sur l'écran d'accueil : appui long → **+** → chercher « Habits » → ajouter le widget.

## Dépannage

- **Le widget est vide alors que l'app a des habitudes** → l'App Group n'est pas identique dans
  les deux cibles, ou `appGroupID` ne correspond pas.
- **« Cannot find 'Habit' in scope » dans le widget** → les fichiers de `Shared/` ne sont pas
  cochés pour la cible `HabitsWidgetExtension`.
- **« 'main' attribute can only apply to one type »** → il reste un fichier généré par Xcode
  avec `@main` (ancien `HabitsApp.swift` ou `HabitsWidgetBundle.swift`) : le supprimer.
