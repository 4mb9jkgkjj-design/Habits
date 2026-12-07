//  HomeScreen.swift — écran principal (port de home_page.dart)
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI

struct HomeScreen: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @AppStorage(SettingsKey.showArchived) private var showArchived = false
    @State private var showingForm = false
    @State private var category: String?
    @State private var amountTarget: AmountTarget?

    struct AmountTarget: Identifiable {
        let habit: Habit
        let day: Date
        var id: String { habit.id + DayMath.key(day) }
    }

    private var week: [Date] {
        let today = AppClock.today()
        return (0..<7).map { DayMath.add(today, days: $0 - 6) }
    }

    private var visible: [Habit] {
        store.activeHabits.filter { category == nil || $0.category == category }
    }

    var body: some View {
        NavigationStack(path: $router.habitPath) {
            List {
                Section {
                    TodayHeader()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                if !store.categories.isEmpty {
                    Section {
                        categoryChips
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }

                if store.activeHabits.isEmpty {
                    Section {
                        ContentUnavailableView {
                            Label("Aucune habitude", systemImage: "flame")
                        } description: {
                            Text("Crée ta première habitude et commence ta série.")
                        } actions: {
                            Button("Nouvelle habitude") { showingForm = true }
                                .buttonStyle(.borderedProminent)
                        }
                        .listRowBackground(Color.clear)
                    }
                } else {
                    Section {
                        ForEach(visible) { habit in
                            HabitCard(
                                habit: habit, week: week,
                                onOpen: { router.habitPath.append(habit.id) },
                                onTap: { day in tap(habit, day) },
                                onEnterAmount: { day in amountTarget = AmountTarget(habit: habit, day: day) })
                            .swipeActions(edge: .trailing) {
                                Button { store.setArchived(habit.id, true) } label: {
                                    Label("Archiver", systemImage: "archivebox")
                                }
                                .tint(.gray)
                            }
                        }
                        .onMove { store.moveHabits(from: $0, to: $1) }
                    } header: {
                        WeekHeader(days: week)
                    }
                }

                if showArchived && !store.archivedHabits.isEmpty {
                    Section("Archivées") {
                        ForEach(store.archivedHabits) { habit in
                            NavigationLink(value: habit.id) {
                                HStack {
                                    HabitGlyph(habit: habit, size: 32)
                                    Text(habit.name).foregroundStyle(.secondary)
                                }
                            }
                            .swipeActions {
                                Button { store.setArchived(habit.id, false) } label: {
                                    Label("Restaurer", systemImage: "arrow.uturn.backward")
                                }
                                .tint(Brand.primary)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Streak")
            .navigationDestination(for: String.self) { id in
                HabitDetailScreen(habitId: id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !store.activeHabits.isEmpty { EditButton() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingForm = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                }
            }
            .sheet(isPresented: $showingForm) {
                HabitFormScreen(habit: nil)
            }
            .sheet(item: $amountTarget) { target in
                AmountSheet(habit: target.habit, day: target.day)
            }
        }
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Toutes", selected: category == nil) { category = nil }
                ForEach(store.categories, id: \.self) { name in
                    chip(name, selected: category == name) { category = category == name ? nil : name }
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(selected ? Brand.primary : Color.secondary.opacity(0.15), in: Capsule())
                .foregroundStyle(selected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func tap(_ habit: Habit, _ day: Date) {
        guard day <= AppClock.today() else { return }
        if habit.kind == .quantitative && DayMath.key(day) != DayMath.key(AppClock.today()) {
            amountTarget = AmountTarget(habit: habit, day: day)
        } else {
            store.primaryAction(habit, on: day)
        }
    }
}

// MARK: - En-tête du jour

private struct TodayHeader: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        let total = store.dueToday.count
        let done = store.doneTodayCount
        let best = store.activeHabits.map(\.currentStreak).max() ?? 0
        HStack(spacing: 16) {
            ZStack {
                ProgressRing(progress: total == 0 ? 0 : Double(done) / Double(total), lineWidth: 9)
                VStack(spacing: 0) {
                    Text("\(done)/\(total)").font(.headline.bold())
                    Text("faites").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 76, height: 76)

            VStack(alignment: .leading, spacing: 6) {
                Text(AppClock.today().formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalized)
                    .font(.title3.bold())
                Text(total > 0 && done == total ? "Journée parfaite 🎉" : "Continue sur ta lancée")
                    .foregroundStyle(.secondary)
                if best > 0 {
                    Label("Meilleure série en cours : \(best)", systemImage: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct WeekHeader: View {
    let days: [Date]

    var body: some View {
        HStack(spacing: 0) {
            Text("Cette semaine")
            Spacer()
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .fontWeight(DayMath.key(day) == DayMath.key(AppClock.today()) ? .heavy : .regular)
                        .foregroundStyle(DayMath.key(day) == DayMath.key(AppClock.today()) ? Brand.primary : .secondary)
                        .frame(width: 30)
                }
            }
        }
    }
}

// MARK: - Carte d'habitude

struct HabitCard: View {
    @EnvironmentObject private var store: AppStore
    let habit: Habit
    let week: [Date]
    let onOpen: () -> Void
    let onTap: (Date) -> Void
    let onEnterAmount: (Date) -> Void

    private var today: Date { AppClock.today() }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button(action: onOpen) {
                    HStack(spacing: 12) {
                        HabitGlyph(habit: habit, size: 42)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(habit.name)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if habit.currentStreak > 0 {
                    HStack(spacing: 2) {
                        Image(systemName: "flame.fill").foregroundStyle(habit.color)
                        Text("\(habit.currentStreak)").fontWeight(.bold)
                    }
                    .font(.subheadline)
                }
                mainButton
            }
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                ForEach(week, id: \.self) { day in
                    Button { onTap(day) } label: {
                        DayCell(habit: habit, day: day, size: 28)
                            .frame(width: 30, height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(day > today)
                }
            }
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.success, trigger: habit.isCompletedOn(today))
    }

    private var subtitle: String {
        switch habit.kind {
        case .negative:
            return "\(habit.cleanDays) jour\(habit.cleanDays > 1 ? "s" : "") sans écart"
        case .quantitative:
            let count = habit.count(on: today)
            return habit.hasGoal
                ? "\(habit.amountText(count)) / \(habit.amountText(habit.perDayTarget))"
                : habit.amountText(count)
        case .positive:
            switch habit.interval {
            case .weekly: return "\(habit.doneInPeriod(of: today))/\(habit.targetFrequency) cette semaine"
            case .monthly: return "\(habit.doneInPeriod(of: today))/\(habit.targetFrequency) ce mois-ci"
            default:
                if habit.perDayTarget > 1 {
                    return "\(Amounts.format(habit.count(on: today)))/\(Amounts.format(habit.perDayTarget)) aujourd'hui"
                }
                if !habit.isScheduledOn(today) { return "Repos aujourd'hui" }
                return habit.category.isEmpty ? habit.interval.label : habit.category
            }
        }
    }

    @ViewBuilder
    private var mainButton: some View {
        let done = habit.isCompletedOn(today)
        Button {
            store.primaryAction(habit)
        } label: {
            ZStack {
                switch habit.kind {
                case .quantitative:
                    let ratio = habit.hasGoal ? habit.count(on: today) / habit.perDayTarget : (done ? 1 : 0)
                    ProgressRing(progress: ratio, lineWidth: 4, color: habit.color)
                    Image(systemName: done ? "checkmark" : "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(habit.color)
                case .negative:
                    Circle().fill(habit.isRelapseOn(today) ? Color.secondary.opacity(0.15) : habit.color)
                    Image(systemName: habit.isRelapseOn(today) ? "xmark" : "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(habit.isRelapseOn(today) ? Color.primary : Color.white)
                case .positive:
                    if habit.perDayTarget > 1 && !done {
                        ProgressRing(progress: habit.count(on: today) / habit.perDayTarget, lineWidth: 4, color: habit.color)
                    } else {
                        Circle().fill(done ? habit.color : habit.color.opacity(0.15))
                    }
                    Image(systemName: done ? "checkmark" : (habit.perDayTarget > 1 ? "plus" : "checkmark"))
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(done ? Color.white : habit.color.opacity(habit.perDayTarget > 1 ? 1 : 0.5))
                }
            }
            .frame(width: 38, height: 38)
            .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .contextMenu {
            if habit.kind == .quantitative || habit.perDayTarget > 1 {
                Button { onEnterAmount(today) } label: { Label("Saisir une quantité", systemImage: "number") }
            }
            Button(action: onOpen) { Label("Détails", systemImage: "chart.bar") }
        }
    }
}
