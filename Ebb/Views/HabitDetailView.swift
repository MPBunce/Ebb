//
//  HabitDetailView.swift
//  Ebb
//

import SwiftUI
import WidgetKit

/// One habit's history: streaks, this month, the day you miss most, and a heat map of the
/// last six months. Tap any day on the map to fill in a day you missed logging.
struct HabitDetailView: View {
    let habitID: UUID
    @Environment(\.dismiss) private var dismiss

    @State private var habit: Habit?
    @State private var isEditing = false
    @State private var confirmDelete = false

    var body: some View {
        Group {
            if let habit {
                content(habit)
            } else {
                ContentUnavailableView("Habit not found", systemImage: "checklist")
            }
        }
        .navigationTitle(habit?.name ?? "Habit")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if habit != nil { Button("Edit") { isEditing = true } }
        }
        .onAppear { habit = HabitStore.loadAll().first { $0.id == habitID } }
        .sheet(isPresented: $isEditing) {
            if let habit {
                HabitEditor(habit: habit) { saved in update { $0 = saved } }
            }
        }
    }

    private func content(_ habit: Habit) -> some View {
        let done = habit.isDone(on: .now)
        return List {
            Section {
                if habit.auto != nil {
                    Label(done ? "Done today" : "Ebb ticks this off for you",
                          systemImage: done ? "checkmark.circle.fill" : "sparkles")
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(done ? .green : .secondary)
                } else if habit.isCounted {
                    HStack {
                        Button { update { $0.decrement(on: .now) } } label: {
                            Image(systemName: "minus").frame(width: 44, height: 44)
                        }
                        .buttonStyle(.bordered).buttonBorderShape(.circle)
                        .disabled(habit.count(on: .now) == 0)
                        Spacer()
                        VStack(spacing: 0) {
                            Text("\(habit.count(on: .now)) of \(habit.target)")
                                .font(.title.weight(.light)).monospacedDigit()
                            Text(done ? "Done today" : "today").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { update { $0.toggle(on: .now) } } label: {
                            Image(systemName: done ? "arrow.counterclockwise" : "plus").frame(width: 44, height: 44)
                        }
                        .buttonStyle(.borderedProminent).buttonBorderShape(.circle).tint(.indigo)
                    }
                } else {
                    Button {
                        toggle(.now)
                    } label: {
                        Label(done ? "Done today" : "Mark done today",
                              systemImage: done ? "checkmark.circle.fill" : "circle")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(done ? .green : .indigo)
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            if habit.needsComeback(asOf: .now) {
                Section {
                    Label {
                        Text(habit.tinyVersion.map { "Last time slipped. Don't miss twice: even \($0.lowercased()) counts today." }
                             ?? "Last time slipped. Don't miss twice: even a small version counts today.")
                    } icon: {
                        Image(systemName: "arrow.uturn.forward.circle").foregroundStyle(.orange)
                    }
                    .font(.subheadline)
                }
            }

            if habit.isSkipped(on: .now) || habit.canSkip(on: .now) || (habit.isExpected(on: .now) && !done && habit.auto == nil && !habit.schedule.isWeekly) {
                Section {
                    if habit.isSkipped(on: .now) {
                        Button("Undo today's skip") { update { $0.toggleSkip(on: .now) } }
                    } else {
                        Button("Skip today") { update { $0.toggleSkip(on: .now) } }
                            .disabled(!habit.canSkip(on: .now))
                    }
                } footer: {
                    let left = habit.skipsLeft(in: .now)
                    Text(habit.isSkipped(on: .now)
                         ? "Today's set aside, so your streak is safe."
                         : left > 0 ? "For sick days or travel. Doesn't break your streak. \(left) of \(Habit.skipsPerMonth) left this month."
                                    : "You've used this month's \(Habit.skipsPerMonth) skips.")
                }
            }

            if let tune = habit.tune() {
                Section {
                    ForEach(tune.options) { option in
                        Button(option.title) { update { $0.applyTune(option) } }
                    }
                    Button("Keep it as is") { update { $0.quietTune() } }
                        .foregroundStyle(.secondary)
                } header: {
                    Text(tune.title)
                } footer: {
                    Text(tune.detail(for: habit))
                }
            }

            Section {
                HStack(spacing: 0) {
                    stat(habit.streakText(), "current streak")
                    stat(habit.schedule.isWeekly ? "\(habit.longestStreak())w" : "\(habit.longestStreak())d", "best streak")
                    stat(habit.monthRate().map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "–", "this month")
                }
                .padding(.vertical, 6)
                let forgiving = habit.neverMissedTwice(asOf: .now)
                if forgiving > habit.streak(asOf: .now) {
                    LabeledContent("Never missed twice", value: "\(forgiving) days")
                }
                if habit.cueText != nil || habit.tinyVersion != nil {
                    VStack(alignment: .leading, spacing: 4) {
                        Text([habit.cueText.map { "\($0), I will \(habit.name.lowercased())." }, habit.tinyVersion.map { "At least: \($0)." }]
                            .compactMap { $0 }.joined(separator: "\n"))
                    }
                    .font(.subheadline)
                }
                LabeledContent("Schedule", value: habit.schedule.label)
                if let weekday = habit.mostMissedWeekday() {
                    LabeledContent("Missed most", value: Calendar.current.weekdaySymbols[weekday - 1] + "s")
                }
                if let minutes = habit.reminderMinutes,
                   let time = Calendar.current.date(from: DateComponents(hour: minutes / 60, minute: minutes % 60)) {
                    LabeledContent("Reminder", value: time.formatted(date: .omitted, time: .shortened))
                }
            }

            Section {
                HabitHeatMap(habit: habit) { day in if habit.auto == nil { toggle(day) } }
                    .padding(.vertical, 8)
            } header: {
                Text("Last 6 months")
            } footer: {
                Text(habit.auto == nil ? "Tap a day to fix it. \(habit.completions.count) days done in total."
                                       : "\(habit.completions.count) days done in total.")
            }

            Section {
                Button(habit.isArchived ? "Restore" : "Archive") {
                    update { $0.isArchived.toggle() }
                    if !(self.habit?.isArchived ?? true) { return }
                    dismiss()
                }
                Button("Delete habit", role: .destructive) { confirmDelete = true }
            } footer: {
                Text("Archiving hides it and keeps its history.")
            }
        }
        .confirmationDialog("Delete \(habit.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete habit and its history", role: .destructive) { delete() }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title2.weight(.light))
                .monospacedDigit()
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func update(_ change: (inout Habit) -> Void) {
        var habits = HabitStore.loadAll()
        guard let index = habits.firstIndex(where: { $0.id == habitID }) else { return }
        change(&habits[index])
        HabitStore.save(habits)
        habit = habits[index]
        reloadRoutineWidgets()
    }

    private func toggle(_ day: Date) {
        update { $0.toggle(on: day) }
    }

    private func delete() {
        HabitStore.save(HabitStore.loadAll().filter { $0.id != habitID })
        reloadRoutineWidgets()
        dismiss()
    }
}
