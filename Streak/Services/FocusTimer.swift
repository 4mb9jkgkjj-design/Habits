//  FocusTimer.swift — minuteur Focus (pomodoro ou chronomètre)
//  Port simplifié de lib/services/focus_service.dart.
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI

@MainActor
final class FocusTimer: ObservableObject {
    enum Mode: String, Codable { countdown, stopwatch }
    enum Phase: String, Codable { focus, rest }

    struct State: Codable, Equatable {
        var habitId: String = ""
        var title: String = ""
        var mode: Mode = .countdown
        var phase: Phase = .focus
        var targetMinutes: Int = 25
        var startedAt: Date = Date()
        var accumulated: TimeInterval = 0
        var runStart: Date?
    }

    @Published private(set) var state: State?
    @Published private(set) var now = Date()
    /// Dernière session terminée (pour proposer une pause).
    @Published var justFinished = false

    weak var store: AppStore?
    private var ticker: Task<Void, Never>?
    private let key = "focus.timer"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(State.self, from: data) {
            state = saved
            startTicker()
        }
    }

    // MARK: Lecture

    var isActive: Bool { state != nil }
    var isRunning: Bool { state?.runStart != nil }

    var elapsed: TimeInterval {
        guard let state else { return 0 }
        return state.accumulated + (state.runStart.map { now.timeIntervalSince($0) } ?? 0)
    }

    var targetSeconds: TimeInterval { Double((state?.targetMinutes ?? 0) * 60) }

    var remaining: TimeInterval { max(0, targetSeconds - elapsed) }

    /// Valeur affichée (secondes).
    var displaySeconds: Int {
        guard let state else { return 0 }
        return Int(state.mode == .countdown ? remaining.rounded(.up) : elapsed)
    }

    var progress: Double {
        guard let state, state.mode == .countdown, targetSeconds > 0 else { return 0 }
        return min(1, elapsed / targetSeconds)
    }

    // MARK: Commandes

    func start(habit: Habit?, minutes: Int, mode: Mode, phase: Phase = .focus) {
        justFinished = false
        state = State(
            habitId: habit?.id ?? "",
            title: phase == .rest ? "Pause" : (habit?.name ?? "Focus"),
            mode: phase == .rest ? .countdown : mode,
            phase: phase,
            targetMinutes: max(1, minutes),
            startedAt: Date(),
            accumulated: 0,
            runStart: Date())
        changed()
    }

    func pause() {
        guard var current = state, let runStart = current.runStart else { return }
        current.accumulated += Date().timeIntervalSince(runStart)
        current.runStart = nil
        state = current
        changed()
    }

    func resume() {
        guard var current = state, current.runStart == nil else { return }
        current.runStart = Date()
        state = current
        changed()
    }

    /// Arrête et enregistre la session (si au moins une minute).
    func stop(save: Bool = true) {
        guard let current = state else { return }
        now = Date()
        if save && current.phase == .focus {
            let seconds = Int(current.mode == .countdown ? min(elapsed, targetSeconds) : elapsed)
            store?.record(FocusSession(
                habitId: current.habitId,
                label: current.title,
                targetMinutes: current.mode == .countdown ? current.targetMinutes : 0,
                seconds: seconds,
                completed: current.mode == .stopwatch || seconds >= Int(targetSeconds),
                startedAt: current.startedAt))
        }
        state = nil
        changed()
    }

    // MARK: Interne

    private func complete() {
        guard let current = state else { return }
        let wasFocus = current.phase == .focus
        stop(save: true)
        justFinished = wasFocus
    }

    private func changed() {
        if let state, let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
        startTicker()
        updateSystem()
    }

    private func startTicker() {
        ticker?.cancel()
        guard state != nil else { return }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.now = Date()
                if let state = self.state, state.mode == .countdown, state.runStart != nil, self.remaining <= 0 {
                    self.complete()
                    return
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    private func updateSystem() {
        NotificationService.cancelFocusEnd()
        guard let state else {
            FocusLiveActivity.end()
            return
        }
        now = Date()
        let running = state.runStart != nil
        let countDown = state.mode == .countdown
        let anchor: Date = countDown
            ? now.addingTimeInterval(remaining)
            : now.addingTimeInterval(-elapsed)
        if running && countDown {
            NotificationService.scheduleFocusEnd(at: anchor, title: state.title)
        }
        FocusLiveActivity.show(
            habitId: state.habitId,
            state: FocusAttributes.ContentState(
                title: state.title,
                state: running ? (state.phase == .rest ? "Pause en cours" : "Concentration") : "En pause",
                phase: running ? "running" : "paused",
                running: running,
                countDown: countDown,
                seconds: displaySeconds,
                anchor: running ? anchor.timeIntervalSince1970 * 1000 : 0))
    }
}
