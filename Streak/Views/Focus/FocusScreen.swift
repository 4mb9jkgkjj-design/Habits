//  FocusScreen.swift — minuteur Focus (port réduit de lib/features/focus)
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI

struct FocusScreen: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var focus: FocusTimer
    @EnvironmentObject private var router: Router

    @State private var habitId = ""
    @State private var minutes = 25
    @State private var mode: FocusTimer.Mode = .countdown
    @State private var confirmDiscard = false

    private var selectedHabit: Habit? { store.habit(habitId) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if focus.isActive {
                        running
                    } else {
                        if focus.justFinished { finishedBanner }
                        setup
                    }
                    summary
                    history
                }
                .padding()
            }
            .background(Color.canvas)
            .navigationTitle("Focus")
            .onAppear(perform: applyRoute)
            .onChange(of: router.focusHabitId) { _, _ in applyRoute() }
            .onChange(of: router.autoStartFocus) { _, _ in applyRoute() }
            .confirmationDialog("Abandonner cette session sans l'enregistrer ?", isPresented: $confirmDiscard,
                                titleVisibility: .visible) {
                Button("Abandonner", role: .destructive) { focus.stop(save: false) }
            }
        }
    }

    private func applyRoute() {
        if let id = router.focusHabitId, let habit = store.habit(id) {
            habitId = id
            minutes = habit.focusMinutes
            router.focusHabitId = nil
        }
        if router.autoStartFocus {
            router.autoStartFocus = false
            if !focus.isActive { start() }
        }
    }

    private func start() {
        focus.start(habit: selectedHabit, minutes: minutes, mode: mode)
    }

    // MARK: Réglage

    private var setup: some View {
        VStack(spacing: 16) {
            Picker("Mode", selection: $mode) {
                Text("Minuteur").tag(FocusTimer.Mode.countdown)
                Text("Chronomètre").tag(FocusTimer.Mode.stopwatch)
            }
            .pickerStyle(.segmented)

            HStack {
                Text("Habitude")
                Spacer()
                Picker("Habitude", selection: $habitId) {
                    Text("Aucune").tag("")
                    ForEach(store.activeHabits.filter { $0.kind != .negative }) { habit in
                        Label(habit.name, systemImage: HabitIcons.symbol(habit.icon)).tag(habit.id)
                    }
                }
                .onChange(of: habitId) { _, id in
                    if let habit = store.habit(id) { minutes = habit.focusMinutes }
                }
            }

            if mode == .countdown {
                VStack(spacing: 10) {
                    Text("\(minutes) min").font(.system(size: 56, weight: .bold, design: .rounded))
                    HStack {
                        ForEach([15, 25, 45, 60], id: \.self) { preset in
                            Button("\(preset)") { minutes = preset }
                                .buttonStyle(.bordered)
                                .tint(minutes == preset ? Brand.primary : .secondary)
                        }
                        Stepper("", value: $minutes, in: 1...240).labelsHidden()
                    }
                }
            }

            Button(action: start) {
                Label("Démarrer", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(selectedHabit?.color ?? Brand.primary)
        }
        .padding()
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var finishedBanner: some View {
        HStack {
            Image(systemName: "checkmark.seal.fill").font(.title).foregroundStyle(Brand.success)
            VStack(alignment: .leading) {
                Text("Session terminée !").font(.headline)
                Text("Elle a été enregistrée.").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Pause 5 min") { focus.start(habit: nil, minutes: 5, mode: .countdown, phase: .rest) }
                .buttonStyle(.bordered)
        }
        .padding()
        .background(Brand.success.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: En cours

    private var running: some View {
        let color = focus.state?.phase == .rest ? Brand.success : (store.habit(focus.state?.habitId ?? "")?.color ?? Brand.primary)
        return VStack(spacing: 24) {
            Text(focus.state?.title ?? "").font(.title2.bold())
            ZStack {
                ProgressRing(progress: focus.state?.mode == .countdown ? focus.progress : 1, lineWidth: 14, color: color)
                VStack(spacing: 4) {
                    Text(Format.clock(focus.displaySeconds))
                        .font(.system(size: 54, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(focus.isRunning ? (focus.state?.phase == .rest ? "Pause" : "Concentration") : "En pause")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 260, height: 260)

            HStack(spacing: 16) {
                Button { confirmDiscard = true } label: {
                    Image(systemName: "xmark").font(.title2).frame(width: 60, height: 60)
                }
                .buttonStyle(.bordered)
                .clipShape(Circle())

                Button { focus.isRunning ? focus.pause() : focus.resume() } label: {
                    Image(systemName: focus.isRunning ? "pause.fill" : "play.fill").font(.largeTitle).frame(width: 84, height: 84)
                }
                .buttonStyle(.borderedProminent)
                .tint(color)
                .clipShape(Circle())

                Button { focus.stop() } label: {
                    Image(systemName: "stop.fill").font(.title2).frame(width: 60, height: 60)
                }
                .buttonStyle(.bordered)
                .clipShape(Circle())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical)
    }

    // MARK: Résumé

    private var summary: some View {
        let totals = WidgetSync.focusTotals(store.sessions, today: AppClock.today(), weekStart: AppClock.weekStart)
        return HStack(spacing: 10) {
            StatTile(value: Format.duration(seconds: totals[0]), label: "Aujourd'hui", icon: "sun.max.fill", color: .orange)
            StatTile(value: Format.duration(seconds: totals[1]), label: "Semaine", icon: "calendar")
            StatTile(value: "\(totals[3]) j", label: "Série", icon: "flame.fill", color: .red)
        }
    }

    private var history: some View {
        let recent = store.sessions.sorted { $0.startedAt > $1.startedAt }.prefix(20)
        return SectionCard(title: "Sessions récentes") {
            if recent.isEmpty {
                Text("Aucune session pour l'instant.").foregroundStyle(.secondary)
            } else {
                ForEach(Array(recent)) { session in
                    HStack {
                        if let habit = store.habit(session.habitId) {
                            HabitGlyph(habit: habit, size: 30)
                        } else {
                            Image(systemName: "timer").frame(width: 30, height: 30)
                        }
                        VStack(alignment: .leading) {
                            Text(session.label.isEmpty ? "Focus" : session.label).font(.subheadline.weight(.medium))
                            Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Format.duration(seconds: session.seconds)).font(.subheadline.bold())
                        if session.completed {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.success)
                        }
                    }
                    .contextMenu {
                        Button("Supprimer", role: .destructive) { store.deleteSession(session.id) }
                    }
                }
            }
        }
    }
}
