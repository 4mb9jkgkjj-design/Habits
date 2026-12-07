//  TodosScreen.swift — liste de tâches (port réduit de lib/features/todos)
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI

struct TodosScreen: View {
    @EnvironmentObject private var store: AppStore
    @State private var editing: Todo?
    @State private var quickTitle = ""
    @State private var showDone = false
    @FocusState private var quickFocused: Bool

    private var today: Int { DayMath.epochDay(AppClock.today()) }

    private var pending: [Todo] { store.todos.filter { !$0.done }.sorted(by: TodoOrder.pending) }

    private var sections: [(String, [Todo])] {
        let overdue = pending.filter { ($0.dueEpochDay ?? .max) < today }
        let todayItems = pending.filter { $0.dueEpochDay == today }
        let upcoming = pending.filter { ($0.dueEpochDay ?? .min) > today && $0.dueEpochDay != nil }
        let someday = pending.filter { $0.dueEpochDay == nil }
        return [("En retard", overdue), ("Aujourd'hui", todayItems), ("À venir", upcoming), ("Sans date", someday)]
            .filter { !$0.1.isEmpty }
    }

    private var done: [Todo] {
        store.todos.filter(\.done).sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Image(systemName: "plus.circle.fill").foregroundStyle(Brand.primary)
                        TextField("Ajouter une tâche pour aujourd'hui", text: $quickTitle)
                            .focused($quickFocused)
                            .submitLabel(.done)
                            .onSubmit(addQuick)
                    }
                }

                if pending.isEmpty {
                    ContentUnavailableView("Rien à faire", systemImage: "checkmark.seal",
                                           description: Text("Ajoute une tâche ci-dessus ou avec le bouton +."))
                        .listRowBackground(Color.clear)
                }

                ForEach(sections, id: \.0) { section in
                    Section(section.0) {
                        ForEach(section.1) { todo in row(todo) }
                    }
                }

                if !done.isEmpty {
                    Section {
                        DisclosureGroup("Terminées (\(done.count))", isExpanded: $showDone) {
                            ForEach(done) { todo in row(todo) }
                        }
                    } footer: {
                        Button("Effacer les tâches terminées", role: .destructive) {
                            for todo in done { store.deleteTodo(todo.id) }
                        }
                        .font(.footnote)
                        .padding(.top, 4)
                    }
                }
            }
            .navigationTitle("Tâches")
            .toolbar {
                Button { editing = Todo(title: "", due: AppClock.today()) } label: {
                    Image(systemName: "plus.circle.fill").font(.title3)
                }
            }
            .sheet(item: $editing) { todo in TodoEditor(todo: todo) }
        }
    }

    private func row(_ todo: Todo) -> some View {
        HStack(spacing: 12) {
            Button { store.toggleTodo(todo.id) } label: {
                Image(systemName: todo.done ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(todo.done ? Brand.success : (todo.priority.color ?? .secondary))
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.success, trigger: todo.done)

            VStack(alignment: .leading, spacing: 3) {
                Text(todo.title)
                    .strikethrough(todo.done)
                    .foregroundStyle(todo.done ? .secondary : .primary)
                HStack(spacing: 8) {
                    if let due = todo.due {
                        Label(dueLabel(due), systemImage: "calendar")
                            .foregroundStyle(todo.isOverdue ? Brand.danger : .secondary)
                    }
                    if let time = todo.timeLabel {
                        Label(time, systemImage: todo.remind ? "bell.fill" : "clock")
                    }
                    if !todo.notes.isEmpty {
                        Image(systemName: "text.alignleft")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let color = todo.priority.color, !todo.done {
                Circle().fill(color).frame(width: 8, height: 8)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { editing = todo }
        .swipeActions {
            Button(role: .destructive) { store.deleteTodo(todo.id) } label: { Label("Supprimer", systemImage: "trash") }
        }
        .swipeActions(edge: .leading) {
            if !todo.done {
                Button {
                    var moved = todo
                    moved.due = DayMath.add(AppClock.today(), days: 1)
                    store.save(moved)
                } label: { Label("Demain", systemImage: "arrow.turn.up.right") }
                .tint(.orange)
            }
        }
    }

    private func dueLabel(_ day: Date) -> String {
        switch DayMath.epochDay(day) - today {
        case 0: "Aujourd'hui"
        case 1: "Demain"
        case -1: "Hier"
        default: day.formatted(.dateTime.day().month(.abbreviated))
        }
    }

    private func addQuick() {
        let title = quickTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        store.save(Todo(title: title, due: AppClock.today()))
        quickTitle = ""
        quickFocused = true
    }
}

struct TodoEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Todo
    @State private var time = Date()
    private let isNew: Bool

    init(todo: Todo) {
        _draft = State(initialValue: todo)
        isNew = todo.title.isEmpty
        let minutes = todo.minutes ?? 9 * 60
        _time = State(initialValue: DayMath.calendar.date(
            bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Titre", text: $draft.title)
                        .font(.headline)
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .lineLimit(3...8)
                }
                Section("Échéance") {
                    Toggle("Date", isOn: Binding(
                        get: { draft.due != nil },
                        set: { draft.due = $0 ? AppClock.today() : nil; if !$0 { draft.minutes = nil } }))
                    if draft.due != nil {
                        DatePicker("Jour", selection: Binding(
                            get: { draft.due ?? AppClock.today() },
                            set: { draft.due = DayMath.midnight($0) }), displayedComponents: .date)
                        Toggle("Heure", isOn: Binding(
                            get: { draft.minutes != nil },
                            set: { draft.minutes = $0 ? minutes(of: time) : nil }))
                        if draft.minutes != nil {
                            DatePicker("À", selection: $time, displayedComponents: .hourAndMinute)
                                .onChange(of: time) { _, value in draft.minutes = minutes(of: value) }
                            Toggle("Me le rappeler", isOn: $draft.remind)
                        }
                    }
                }
                Section("Priorité") {
                    Picker("Priorité", selection: $draft.priority) {
                        ForEach(TodoPriority.allCases) { priority in
                            Text(priority.label).tag(priority)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                if !isNew {
                    Section {
                        Button("Supprimer la tâche", role: .destructive) {
                            store.deleteTodo(draft.id)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "Nouvelle tâche" : "Tâche")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        draft.title = draft.title.trimmingCharacters(in: .whitespaces)
                        store.save(draft)
                        if draft.remind { Task { _ = await NotificationService.requestPermission() } }
                        dismiss()
                    }
                    .disabled(draft.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func minutes(of date: Date) -> Int {
        let c = DayMath.calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}
