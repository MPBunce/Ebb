//
//  HabitEditor.swift
//  Ebb
//

import SwiftUI
import WidgetKit

/// Name, schedule, count, skips, and reminder for one habit.
struct HabitEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var habit: Habit
    let onSave: (Habit) -> Void

    private enum Kind: String, CaseIterable, Identifiable {
        case daily = "Every day", days = "Some days", weekly = "Times a week"
        var id: Self { self }
    }

    @State private var kind: Kind = .daily
    @State private var days: Set<Int> = [2, 3, 4, 5, 6]
    @State private var timesPerWeek = 3
    @State private var hasReminder = false
    @State private var reminder = Calendar.current.date(from: DateComponents(hour: 20)) ?? .now

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Habit", text: $habit.name)
                }

                if habit.auto == nil {
                    Section {
                        LabeledContent("After") {
                            TextField("I pour my morning coffee", text: Binding(
                                get: { habit.cue ?? "" }, set: { habit.cue = $0.isEmpty ? nil : $0 }))
                        }
                        LabeledContent("At least") {
                            TextField("read one page", text: Binding(
                                get: { habit.tinyVersion ?? "" }, set: { habit.tinyVersion = $0.isEmpty ? nil : $0 }))
                        }
                    } header: {
                        Text("Make it small")
                    } footer: {
                        Text("Tie it to something you already do, and pick a two-minute version for hard days. It still counts.")
                    }
                }

                Section {
                    Picker("Repeat", selection: $kind) {
                        ForEach(Kind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    switch kind {
                    case .daily:
                        EmptyView()
                    case .days:
                        WeekdayPicker(selection: $days)
                    case .weekly:
                        Stepper("\(timesPerWeek)× a week", value: $timesPerWeek, in: 1...6)
                    }
                    if kind != .weekly {
                        Toggle("Never miss twice", isOn: $habit.allowsSkip)
                    }
                } header: {
                    Text("Schedule")
                } footer: {
                    Text(kind == .weekly ? "Any days count. The streak is weeks in a row you hit it."
                                         : habit.allowsSkip ? "One miss a week won't break your streak. Two in a row will."
                                                            : "Days off never break a streak.")
                }

                if habit.auto == nil {
                    Section {
                        Stepper(habit.target == 1 ? "Just a tick" : "\(habit.target) times a day",
                                value: $habit.target, in: 1...50)
                    } header: {
                        Text("Count")
                    } footer: {
                        Text("More than one counts up, like 8 glasses of water.")
                    }
                } else if let auto = habit.auto {
                    Section("Automatic") {
                        Text(auto.detail).foregroundStyle(.secondary)
                    }
                }

                Section {
                    Toggle("Remind me", isOn: $hasReminder)
                    if hasReminder {
                        DatePicker("Time", selection: $reminder, displayedComponents: .hourAndMinute)
                    }
                } footer: {
                    Text("Only on days it isn't done yet.")
                }
            }
            .navigationTitle(habit.name.isEmpty ? "Habit" : habit.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(habit.name.trimmingCharacters(in: .whitespaces).isEmpty || (kind == .days && days.isEmpty))
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        switch habit.schedule {
        case .daily: kind = .daily
        case .days(let set): kind = .days; days = set
        case .weekly(let n): kind = .weekly; timesPerWeek = n
        }
        if let minutes = habit.reminderMinutes {
            hasReminder = true
            reminder = Calendar.current.date(from: DateComponents(hour: minutes / 60, minute: minutes % 60)) ?? reminder
        }
    }

    private func save() {
        habit.name = habit.name.trimmingCharacters(in: .whitespaces)
        switch kind {
        case .daily: habit.schedule = .daily
        case .days: habit.schedule = days.count == 7 ? .daily : .days(days)
        case .weekly: habit.schedule = .weekly(timesPerWeek)
        }
        if hasReminder {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: reminder)
            habit.reminderMinutes = (parts.hour ?? 20) * 60 + (parts.minute ?? 0)
            Task { _ = await HabitReminders.requestPermission() }
        } else {
            habit.reminderMinutes = nil
        }
        onSave(habit)
        dismiss()
    }
}

/// Seven round buttons, Monday first.
private struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    var body: some View {
        let symbols = Calendar.current.veryShortWeekdaySymbols
        HStack {
            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                let on = selection.contains(day)
                Button {
                    if on { selection.remove(day) } else { selection.insert(day) }
                } label: {
                    Text(symbols[day - 1])
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(on ? Color.indigo : Color.secondary.opacity(0.15)))
                        .foregroundStyle(on ? .white : .primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                .accessibilityAddTraits(on ? .isSelected : [])
                if day != 1 { Spacer(minLength: 0) }
            }
        }
        .padding(.vertical, 4)
    }
}
