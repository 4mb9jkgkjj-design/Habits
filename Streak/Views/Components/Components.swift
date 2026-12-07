//  Components.swift — petits composants réutilisés
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI

extension Color {
    /// Fond des cartes (s'adapte au mode sombre).
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    /// Fond des écrans défilants.
    static let canvas = Color(uiColor: .systemGroupedBackground)
}

struct HabitGlyph: View {
    let habit: Habit
    var size: CGFloat = 40

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(habit.color.opacity(0.18))
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: HabitIcons.symbol(habit.icon))
                    .font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundStyle(habit.color)
            }
    }
}

/// Case d'un jour (flamme pleine / vide, valeur, ou ✕ pour un écart).
struct DayCell: View {
    let habit: Habit
    let day: Date
    var size: CGFloat = 28

    var body: some View {
        let done = habit.isCompletedOn(day)
        let scheduled = habit.isScheduledOn(day)
        let covered = habit.isCoveredOn(day)
        Group {
            if day > AppClock.today() {
                Circle().fill(Color.secondary.opacity(0.2)).frame(width: 6, height: 6)
            } else if habit.kind == .negative && habit.isRelapseOn(day) {
                Image(systemName: "xmark")
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(.secondary)
            } else if habit.quantified && habit.kind != .negative && habit.count(on: day) > 0 && !done {
                let ratio = habit.perDayTarget > 0 ? min(1, habit.count(on: day) / habit.perDayTarget) : 1
                Text(Amounts.compact(habit.count(on: day)))
                    .font(.system(size: size * 0.34, weight: .bold))
                    .foregroundStyle(ratio >= 0.6 ? .white : habit.color)
                    .frame(width: size * 0.8, height: size * 0.8)
                    .background(RoundedRectangle(cornerRadius: 7).fill(habit.color.opacity(0.35 + 0.65 * ratio)))
            } else if done {
                Image(systemName: "flame.fill")
                    .font(.system(size: size * 0.62))
                    .foregroundStyle(habit.color)
            } else {
                Image(systemName: "flame")
                    .font(.system(size: size * 0.5))
                    .foregroundStyle(habit.color.opacity(covered || !scheduled ? 0.12 : 0.3))
            }
        }
        .frame(width: size, height: size)
    }
}

struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 8
    var color: Color = Brand.primary

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.4), value: progress)
        }
    }
}

struct StatTile: View {
    let value: String
    let label: String
    var icon: String?
    var color: Color = Brand.primary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon).foregroundStyle(color)
                }
                Text(value)
                    .font(.title2.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Carte de chaleur annuelle (53 semaines), comme le widget Heatmap.
struct YearHeatmap: View {
    let levels: [Int]
    let color: Color
    var cell: CGFloat = 11
    var spacing: CGFloat = 3

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: spacing) {
                    ForEach(0..<(levels.count / 7), id: \.self) { week in
                        VStack(spacing: spacing) {
                            ForEach(0..<7, id: \.self) { day in
                                let level = levels[week * 7 + day]
                                RoundedRectangle(cornerRadius: 2.5)
                                    .fill(fill(level))
                                    .frame(width: cell, height: cell)
                            }
                        }
                        .id(week)
                    }
                }
                .padding(.vertical, 2)
            }
            .onAppear { proxy.scrollTo(levels.count / 7 - 1, anchor: .trailing) }
        }
    }

    private func fill(_ level: Int) -> Color {
        switch level {
        case ..<0: .clear
        case 0: Color.secondary.opacity(0.15)
        default: color.opacity(0.25 + 0.1875 * Double(level))
        }
    }
}

struct SectionCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Saisie d'une quantité (habitudes "Quantité").
struct AmountSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let habit: Habit
    let day: Date
    @State private var value: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("Quantité", value: $value, format: .number)
                            .keyboardType(.decimalPad)
                            .font(.title.bold())
                        Text(habit.countsMinutes ? "min" : habit.unitLabel).foregroundStyle(.secondary)
                    }
                } footer: {
                    if habit.hasGoal {
                        Text("Objectif : \(habit.amountText(habit.perDayTarget))")
                    }
                }
                Section {
                    HStack {
                        ForEach([-1.0, 1.0, 5.0, 10.0], id: \.self) { step in
                            Button(step > 0 ? "+\(Amounts.format(step * habit.incrementAmount))"
                                            : "−\(Amounts.format(habit.incrementAmount))") {
                                value = max(0, value + step * habit.incrementAmount)
                            }
                            .buttonStyle(.bordered)
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .navigationTitle(habit.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") {
                        store.setCount(habit.id, value, on: day)
                        dismiss()
                    }
                }
            }
            .onAppear { value = habit.count(on: day) }
        }
        .presentationDetents([.medium])
    }
}
