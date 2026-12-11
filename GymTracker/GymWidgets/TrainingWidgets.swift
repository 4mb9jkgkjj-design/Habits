import SwiftUI
import WidgetKit

// MARK: - Données

struct TrainingEntry: TimelineEntry {
    let date: Date
    let snapshot: TrainingSnapshot
    /// Faux si le widget n'a pas pu lire les séances de l'app (App Group non configuré sur l'iPhone).
    var linked: Bool = true

    var dates: [Date] { snapshot.sessions }
    var weekCount: Int { TrainingStats.count(dates, in: .weekOfYear, of: date) }
    var monthCount: Int { TrainingStats.count(dates, in: .month, of: date) }
    var streak: Int { TrainingStats.weekStreak(dates, now: date) }
    var goal: Int { max(1, snapshot.weeklyGoal) }
    var thisWeek: [HeatCell] { TrainingStats.heatmap(dates, weeks: 1, now: date).first ?? [] }

    var todayLine: String {
        if !linked { return "⚠︎ Non relié à l'app" }
        if snapshot.trained(on: date) { return "Séance faite ✓" }
        return "Prochaine : \(snapshot.nextTitle)"
    }
}

extension TrainingSnapshot {
    /// Données d'exemple pour la galerie de widgets.
    static var preview: TrainingSnapshot {
        let c = TrainingStats.calendar
        let days = stride(from: 0, to: 110, by: 1).compactMap { back -> Date? in
            guard let d = c.date(byAdding: .day, value: -back, to: .now) else { return nil }
            return [2, 3, 5, 6, 7].contains(c.component(.weekday, from: d)) && back % 9 != 4 ? d : nil
        }
        var s = TrainingSnapshot.empty
        s.sessions = days
        return s
    }
}

struct TrainingProvider: TimelineProvider {
    static func currentEntry() -> TrainingEntry {
        let shared = TrainingSnapshot.loadShared()
        return TrainingEntry(date: .now, snapshot: shared ?? .empty, linked: shared != nil)
    }

    func placeholder(in context: Context) -> TrainingEntry {
        TrainingEntry(date: .now, snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (TrainingEntry) -> Void) {
        if context.isPreview {
            completion(TrainingEntry(date: .now, snapshot: .preview))
        } else {
            completion(Self.currentEntry())
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TrainingEntry>) -> Void) {
        let entry = Self.currentEntry()
        // L'app recharge les widgets après chaque séance ; sinon on se met à jour à minuit.
        let tomorrow = Calendar.current.startOfDay(for: Date.now.addingTimeInterval(86_400))
        completion(Timeline(entries: [entry], policy: .after(tomorrow)))
    }
}

// MARK: - Widget « Semaine » (écran d'accueil petit + écran verrouillé)

struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WeekWidget", provider: TrainingProvider()) { entry in
            WeekWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Ma semaine")
        .description("Tes séances de la semaine.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WeekWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TrainingEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(min(entry.weekCount, entry.goal)), in: 0...Double(entry.goal)) {
                Image(systemName: "dumbbell.fill")
            } currentValueLabel: {
                Text("\(entry.weekCount)")
            }
            .gaugeStyle(.accessoryCircularCapacity)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.todayLine).font(.headline).lineLimit(1)
                Text("\(entry.weekCount)/\(entry.goal) cette semaine").font(.caption)
                WeekDots(cells: entry.thisWeek, size: 7, showLetters: false)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            Text("\(entry.weekCount)/\(entry.goal) séances · \(entry.todayLine)")
        default:
            VStack(alignment: .leading, spacing: 0) {
                Text("CETTE SEMAINE")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(entry.weekCount)")
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                    Text("/\(entry.goal)")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                WeekDots(cells: entry.thisWeek, size: 13, showLetters: true)
                Text(entry.todayLine)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Sept pastilles du lundi au dimanche : pleine = entraîné.
struct WeekDots: View {
    let cells: [HeatCell]
    let size: CGFloat
    let showLetters: Bool

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(cells.enumerated()), id: \.offset) { i, cell in
                VStack(spacing: 3) {
                    if showLetters {
                        Text(TrainingStats.weekdayLetters[i])
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    Circle()
                        .fill(cell.count > 0 ? Color.orange : Color.secondary.opacity(cell.isFuture ? 0.12 : 0.3))
                        .overlay(Circle().stroke(Color.primary.opacity(cell.isToday ? 0.8 : 0), lineWidth: 1.2))
                        .frame(width: size, height: size)
                        .widgetAccentable()
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Widget « Historique » (grille des 16 dernières semaines)

struct HistoryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HistoryWidget", provider: TrainingProvider()) { entry in
            HistoryWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Historique")
        .description("Tes entraînements des derniers mois.")
        .supportedFamilies([.systemMedium])
    }
}

struct HistoryWidgetView: View {
    let entry: TrainingEntry

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Metric(value: entry.weekCount, label: "semaine")
                Metric(value: entry.monthCount, label: "ce mois")
                Metric(value: entry.streak, label: "sem. de suite")
            }
            .frame(width: 78, alignment: .leading)
            HeatGrid(grid: TrainingStats.heatmap(entry.dates, weeks: 16, now: entry.date), cell: 10, spacing: 3)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private struct Metric: View {
        let value: Int
        let label: String
        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(value)").font(.system(.title2, design: .rounded).weight(.bold))
                Text(label).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

struct HeatGrid: View {
    let grid: [[HeatCell]]
    let cell: CGFloat
    let spacing: CGFloat

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(Array(grid.enumerated()), id: \.offset) { _, week in
                VStack(spacing: spacing) {
                    ForEach(week) { day in
                        RoundedRectangle(cornerRadius: 2.5)
                            .fill(color(day))
                            .frame(width: cell, height: cell)
                    }
                }
            }
        }
    }

    private func color(_ day: HeatCell) -> Color {
        if day.isFuture { return .clear }
        if day.count > 0 { return .orange }
        return Color.secondary.opacity(0.2)
    }
}
