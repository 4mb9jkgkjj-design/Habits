//  HabitPalette.swift — couleurs (port de app_palette.dart) et icônes SF Symbols
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI

enum Brand {
    static let primary = Color(argb: 0xFF7C3AED)
    static let soft = Color(argb: 0xFFA78BFA)
    static let success = Color(argb: 0xFF22C55E)
    static let danger = Color(argb: 0xFFEF4444)
    static let warning = Color(argb: 0xFFF59E0B)
}

enum HabitPalette {
    static let defaultColor = 0xFF7C3AED

    static let colors: [Int] = [
        0xFFFF3B30, 0xFFFF6B6B, 0xFFC0392B, 0xFFFF375F, 0xFFFF2D92,
        0xFFFF9500, 0xFFFF6D00, 0xFFFF8C42, 0xFFE67E22,
        0xFFFFCC00, 0xFFFFD60A, 0xFFF4D03F,
        0xFFA8E063, 0xFF7ED321,
        0xFF30D158, 0xFF34C759, 0xFF00C853, 0xFF2ECC71, 0xFF1ABC9C,
        0xFF4ECDC4, 0xFF006689, 0xFF26C6DA, 0xFF00BCD4, 0xFF5AC8FA,
        0xFF0A84FF, 0xFF007AFF, 0xFF2196F3, 0xFF3498DB,
        0xFF5856D6, 0xFF7C3AED, 0xFF9B59B6, 0xFF6C3483,
        0xFFBF5AF2, 0xFFE91E8C, 0xFFFF6EB4,
    ]
}

enum HabitIcons {
    /// "target" est l'icône par défaut de Streak ; on la traduit en SF Symbol.
    static func symbol(_ name: String) -> String {
        name == "target" ? "target" : (UIImage(systemName: name) == nil ? "target" : name)
    }

    static let groups: [(String, [String])] = [
        ("Sport", ["figure.run", "figure.walk", "dumbbell.fill", "bicycle", "figure.pool.swim",
                   "figure.yoga", "figure.strengthtraining.traditional", "sportscourt.fill",
                   "trophy.fill", "medal.fill", "flame.fill", "bolt.fill", "flag.fill", "timer"]),
        ("Santé", ["heart.fill", "drop.fill", "pills.fill", "cross.case.fill", "bed.double.fill",
                   "moon.zzz.fill", "lungs.fill", "brain.head.profile", "leaf.fill", "carrot.fill",
                   "fork.knife", "cup.and.saucer.fill", "mouth.fill", "allergens"]),
        ("Esprit", ["book.fill", "books.vertical.fill", "pencil", "graduationcap.fill", "brain",
                    "lightbulb.fill", "character.book.closed.fill", "globe", "puzzlepiece.fill",
                    "music.note", "guitars.fill", "paintbrush.fill", "camera.fill", "sparkles"]),
        ("Maison", ["house.fill", "bed.double", "shower.fill", "washer.fill", "trash.fill",
                    "leaf.arrow.triangle.circlepath", "hammer.fill", "wrench.fill", "tshirt.fill",
                    "cart.fill", "pawprint.fill", "dog.fill", "cat.fill", "sun.max.fill"]),
        ("Travail", ["briefcase.fill", "laptopcomputer", "chart.line.uptrend.xyaxis", "envelope.fill",
                     "phone.fill", "calendar", "checklist", "target", "eurosign.circle.fill",
                     "banknote.fill", "creditcard.fill", "clock.fill", "keyboard", "doc.text.fill"]),
        ("À éviter", ["nosign", "smoke.fill", "wineglass.fill", "iphone.slash", "gamecontroller.fill",
                      "tv.fill", "birthday.cake.fill", "takeoutbag.and.cup.and.straw.fill",
                      "hand.raised.fill", "xmark.octagon.fill", "bolt.slash.fill", "moon.fill",
                      "exclamationmark.triangle.fill", "dollarsign.circle.fill"]),
    ]
}
