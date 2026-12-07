//  HabitsWidget.swift
//  Cible : HabitsWidgetExtension
//
//  Widget interactif (iOS 17+) : on coche ses habitudes directement
//  depuis l'écran d'accueil ou l'écran verrouillé.

import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Données

struct HabitEntry: TimelineEntry {
    let date: Date
    let habits: [Habit]

    var done: Int { habits.filter { $0.isCompleted(on: date) }.count }
    var total: Int { habits.count }
    var progress: Double { total == 0 ? 0 : Double(done) / Double(total) }
}

struct HabitProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitEntry {
        HabitEntry(date: .now, habits: Habit.samples)
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitEntry) -> Void) {
        let habits = HabitStorage.load()
        // Dans la galerie de widgets, on montre des exemples si l'app est vide.
        completion(HabitEntry(date: .now, habits: habits.isEmpty && context.isPreview ? Habit.samples : habits))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitEntry>) -> Void) {
        let entry = HabitEntry(date: .now, habits: HabitStorage.load())
        // Remise à zéro automatique à minuit.
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: .now)!
        let midnight = calendar.startOfDay(for: tomorrow)
        completion(Timeline(entries: [entry], policy: .after(midnight)))
    }
}

// MARK: - Widget

struct HabitsWidget: Widget {
    let kind = "HabitsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HabitProvider()) { entry in
            HabitsWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Mes habitudes")
        .description("Coche tes habitudes du jour sans ouvrir l'app.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline,
        ])
    }
}

// MARK: - Vues

struct HabitsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HabitEntry

    var body: some View {
        if entry.habits.isEmpty && !family.isAccessory {
            VStack(spacing: 6) {
                Image(systemName: "plus.circle.fill").font(.title)
                Text("Ajoute des habitudes dans l'app")
                    .font(.caption)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(.secondary)
        } else {
            switch family {
            case .accessoryCircular:
                Gauge(value: entry.progress) {
                    Image(systemName: "checkmark")
                } currentValueLabel: {
                    Text("\(entry.done)/\(entry.total)")
                }
                .gaugeStyle(.accessoryCircularCapacity)

            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Text("Habitudes").font(.headline)
                    Text("\(entry.done)/\(entry.total) faites")
                    ProgressView(value: entry.progress)
                }

            case .accessoryInline:
                Text("✅ \(entry.done)/\(entry.total) habitudes")

            case .systemSmall:
                SmallHabitsView(entry: entry)

            case .systemLarge:
                HabitListWidgetView(entry: entry, maxItems: 8)

            default:
                HabitListWidgetView(entry: entry, maxItems: 4)
            }
        }
    }
}

/// Petit widget : anneau de progression + 3 habitudes en boutons.
struct SmallHabitsView: View {
    let entry: HabitEntry

    var body: some View {
        VStack(spacing: 10) {
            ProgressRing(progress: entry.progress, label: "\(entry.done)/\(entry.total)")
                .frame(width: 64, height: 64)

            HStack(spacing: 8) {
                ForEach(entry.habits.prefix(3)) { habit in
                    let done = habit.isCompleted(on: entry.date)
                    Button(intent: ToggleHabitIntent(habitID: habit.id)) {
                        Text(habit.emoji)
                            .font(.title3)
                            .frame(width: 36, height: 36)
                            .background(done ? habit.color.color.opacity(0.35) : Color.secondary.opacity(0.15),
                                        in: Circle())
                            .overlay(Circle().stroke(done ? habit.color.color : .clear, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Widget moyen / grand : liste d'habitudes cochables.
struct HabitListWidgetView: View {
    let entry: HabitEntry
    let maxItems: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Aujourd'hui").font(.headline)
                Spacer()
                Text("\(entry.done)/\(entry.total)")
                    .font(.subheadline.bold())
                    .foregroundStyle(entry.done == entry.total ? .green : .secondary)
            }

            ForEach(entry.habits.prefix(maxItems)) { habit in
                HabitWidgetRow(habit: habit, date: entry.date)
            }

            if entry.habits.count > maxItems {
                Text("+ \(entry.habits.count - maxItems) autres")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}

struct HabitWidgetRow: View {
    let habit: Habit
    let date: Date

    var body: some View {
        let done = habit.isCompleted(on: date)
        Button(intent: ToggleHabitIntent(habitID: habit.id)) {
            HStack(spacing: 8) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(habit.color.color)
                Text(habit.emoji)
                Text(habit.name)
                    .font(.subheadline)
                    .lineLimit(1)
                    .strikethrough(done, color: .secondary)
                    .foregroundStyle(done ? .secondary : .primary)
                Spacer(minLength: 0)
                if habit.currentStreak > 0 {
                    Label("\(habit.currentStreak)", systemImage: "flame.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ProgressRing: View {
    let progress: Double
    let label: String

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 7)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(.green, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(label).font(.caption.bold())
        }
    }
}

private extension WidgetFamily {
    var isAccessory: Bool {
        self == .accessoryCircular || self == .accessoryRectangular || self == .accessoryInline
    }
}

// MARK: - Aperçus Xcode

#Preview(as: .systemSmall) {
    HabitsWidget()
} timeline: {
    HabitEntry(date: .now, habits: Habit.samples)
}

#Preview(as: .systemMedium) {
    HabitsWidget()
} timeline: {
    HabitEntry(date: .now, habits: Habit.samples)
}

#Preview(as: .accessoryRectangular) {
    HabitsWidget()
} timeline: {
    HabitEntry(date: .now, habits: Habit.samples)
}
