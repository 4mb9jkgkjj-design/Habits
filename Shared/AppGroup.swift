//  AppGroup.swift — cibles : Streak + StreakWidgets
//
//  Based on Streak by InlitX — GPL-3.0-only (voir LICENSE et ADDITIONAL_TERMS.md).

import Foundation

enum AppGroup {
    /// 👉 Remplace par TON identifiant d'App Group (identique dans les deux cibles).
    static let id = "group.com.streak.app"

    static var defaults: UserDefaults? { UserDefaults(suiteName: id) }

    /// Dossier partagé entre l'app et les widgets.
    static var container: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }
}
