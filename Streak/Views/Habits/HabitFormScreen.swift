//  HabitFormScreen.swift — création / modification (port de habit_form_page.dart)
//  Based on Streak by InlitX — GPL-3.0-only.

import SwiftUI

struct HabitFormScreen: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Habit
    @State private var showingIcons = false
    @State private var newReminder = DayMath.calendar.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
    private let isNew: Bool

    init(habit: Habit?) {
        isNew = habit == nil
        _draft = State(initialValue: habit ?? Habit(name: "", colorARGB: HabitPalette.colors.randomElement() ?? HabitPalette.defaultColor))
    }

    private var canSave: Bool { !draft.name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                identity
                kindSection
                frequencySection
                remindersSection
                Section("Focus") {
                    Stepper("Session : \(draft.focusMinutes) min", value: $draft.focusMinutes, in: 1...180, step: 5)
                }
                Section {
                    Toggle("Suivi simple (hors objectifs du jour)", isOn: $draft.tracking)
                }
            }
            .navigationTitle(isNew ? "Nouvelle habitude" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        draft.name = draft.name.trimmingCharacters(in: .whitespaces)
                        draft.category = draft.category.trimmingCharacters(in: .whitespaces)
                        store.save(draft)
                        if !draft.reminders.isEmpty {
                            Task { _ = await NotificationService.requestPermission() }
                        }
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
            .sheet(isPresented: $showingIcons) {
                IconPicker(selection: $draft.icon, color: draft.color)
            }
        }
    }

    // MARK: Sections

    private var identity: some View {
        Section {
            HStack(spacing: 12) {
                Button { showingIcons = true } label: { HabitGlyph(habit: draft, size: 52) }
                    .buttonStyle(.plain)
                TextField("Nom de l'habitude", text: $draft.name)
                    .font(.title3.weight(.semibold))
            }
            TextField("Description (facultatif)", text: $draft.description, axis: .vertical)
            TextField("Catégorie (facultatif)", text: $draft.category)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(HabitPalette.colors, id: \.self) { argb in
                        Circle()
                            .fill(Color(argb: argb))
                            .frame(width: 30, height: 30)
                            .overlay {
                                if argb == draft.colorARGB {
                                    Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                                }
                            }
                            .onTapGesture { draft.colorARGB = argb }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var kindSection: some View {
        Section {
            Picker("Type", selection: $draft.kind) {
                ForEach(HabitKind.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            switch draft.kind {
            case .positive:
                Stepper("Fois par jour : \(Int(max(1, draft.perDayTarget)))",
                        value: Binding(get: { max(1, draft.perDayTarget) }, set: { draft.perDayTarget = $0 }),
                        in: 1...50)
            case .negative:
                HStack {
                    Text("Économie par jour")
                    Spacer()
                    TextField("0", value: $draft.dailyCost, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                    Text("€")
                }
            case .quantitative:
                Toggle("En minutes (crédité par le Focus)", isOn: $draft.countsMinutes)
                if !draft.countsMinutes {
                    TextField("Unité (ex : verres, pages, km)", text: $draft.unitLabel)
                }
                numberRow("Objectif par jour", $draft.perDayTarget)
                numberRow("Ajout par appui", $draft.incrementAmount)
            }
        } header: {
            Text("Type")
        } footer: {
            switch draft.kind {
            case .positive: Text("Une habitude à faire : coche-la chaque jour prévu.")
            case .negative: Text("Une habitude à éviter : chaque jour sans écart compte dans la série.")
            case .quantitative: Text("Compte une quantité. Objectif à 0 = n'importe quelle quantité valide la journée.")
            }
        }
    }

    private func numberRow(_ title: String, _ value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
        }
    }

    private var frequencySection: some View {
        Section("Fréquence") {
            Picker("Rythme", selection: $draft.interval) {
                ForEach(HabitInterval.allCases) { Text($0.label).tag($0) }
            }
            switch draft.interval {
            case .weekly:
                Stepper("\(draft.targetFrequency) fois par semaine", value: $draft.targetFrequency, in: 1...7)
            case .monthly:
                Stepper("\(draft.targetFrequency) fois par mois", value: $draft.targetFrequency, in: 1...31)
            case .weekdays:
                WeekdayPicker(selection: $draft.scheduleWeekdays)
            case .everyXDays:
                Stepper("Tous les \(draft.scheduleEvery) jours", value: $draft.scheduleEvery, in: 2...60)
                DatePicker("À partir du", selection: Binding(
                    get: { draft.scheduleStart ?? draft.createdAt },
                    set: { draft.scheduleStart = DayMath.midnight($0) }), displayedComponents: .date)
            case .daily:
                EmptyView()
            }
        }
    }

    private var remindersSection: some View {
        Section("Rappels") {
            ForEach(draft.reminders) { reminder in
                Label(reminder.label, systemImage: "bell.fill")
            }
            .onDelete { draft.reminders.remove(atOffsets: $0) }
            HStack {
                DatePicker("Nouveau rappel", selection: $newReminder, displayedComponents: .hourAndMinute)
                Button {
                    let c = DayMath.calendar.dateComponents([.hour, .minute], from: newReminder)
                    draft.reminders.append(Reminder(hour: c.hour ?? 9, minute: c.minute ?? 0))
                    draft.reminders.sort { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
                } label: {
                    Image(systemName: "plus.circle.fill").font(.title3)
                }
                .buttonStyle(.borderless)
            }
        }
    }
}

struct WeekdayPicker: View {
    @Binding var selection: [Weekday]
    private let labels = ["L", "M", "M", "J", "V", "S", "D"]

    var body: some View {
        HStack {
            ForEach(1...7, id: \.self) { day in
                let on = selection.contains(day)
                Text(labels[day - 1])
                    .font(.subheadline.bold())
                    .frame(width: 36, height: 36)
                    .background(on ? Brand.primary : Color.secondary.opacity(0.15), in: Circle())
                    .foregroundStyle(on ? .white : .primary)
                    .onTapGesture {
                        if on { selection.removeAll { $0 == day } } else { selection.append(day); selection.sort() }
                    }
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

struct IconPicker: View {
    @Binding var selection: String
    let color: Color
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(HabitIcons.groups, id: \.0) { group in
                        Text(group.0).font(.headline)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                            ForEach(group.1, id: \.self) { name in
                                Image(systemName: name)
                                    .font(.title2)
                                    .frame(width: 46, height: 46)
                                    .foregroundStyle(selection == name ? .white : color)
                                    .background(selection == name ? color : color.opacity(0.12),
                                                in: RoundedRectangle(cornerRadius: 12))
                                    .onTapGesture {
                                        selection = name
                                        dismiss()
                                    }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Icône")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("OK") { dismiss() } }
        }
    }
}
