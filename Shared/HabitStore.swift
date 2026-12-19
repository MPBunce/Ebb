//
//  HabitStore.swift
//  Ebb
//

import Foundation

/// Small, actionable starters in the spirit of Atomic Habits: tiny, tied to something
/// you already do, and easy enough to never skip.
nonisolated enum HabitStarters {
    struct Starter: Identifiable {
        let name: String
        let cue: String
        let tiny: String
        var id: String { name }
    }

    static let all: [Starter] = [
        Starter(name: "Read 10 pages", cue: "I get into bed", tiny: "Read one page"),
        Starter(name: "Walk 20 minutes", cue: "I finish lunch", tiny: "Put on my shoes and step outside"),
        Starter(name: "Stretch", cue: "I brush my teeth in the morning", tiny: "One forward fold"),
        Starter(name: "Drink a glass of water", cue: "I pour my morning coffee", tiny: "Fill the glass"),
        Starter(name: "Write in a journal", cue: "I sit down after dinner", tiny: "Write one sentence"),
        Starter(name: "Phone in another room", cue: "I start working", tiny: "Turn it face down"),
    ]
}

nonisolated enum HabitStore {
    private static let key = "habits"
    /// Completions older than this are dropped to keep the shared store small.
    private static let historyDays = 400

    /// Every habit, archived ones included, with automatic ones brought up to date.
    static func loadAll(now: Date = .now) -> [Habit] {
        guard let data = AppGroup.defaults.data(forKey: key),
              var habits = try? JSONDecoder().decode([Habit].self, from: data) else { return [] }
        for i in habits.indices { habits[i].syncAuto(now: now) }
        return habits
    }

    /// The habits in use (not archived).
    static func load(now: Date = .now) -> [Habit] {
        loadAll(now: now).filter { !$0.isArchived }
    }

    static func save(_ habits: [Habit], now: Date = .now) {
        let cutoff = DayKey.key(for: Calendar.current.date(byAdding: .day, value: -historyDays, to: now) ?? now)
        let trimmed = habits.map { habit in
            var habit = habit
            habit.completions = habit.completions.filter { $0 >= cutoff }
            habit.progress = habit.progress.filter { $0.key >= cutoff }
            return habit
        }
        if let data = try? JSONEncoder().encode(trimmed) {
            AppGroup.defaults.set(data, forKey: key)
        }
        HabitReminders.schedule(trimmed, now: now)
    }

    static func toggle(id: UUID, on date: Date = .now) {
        var habits = loadAll(now: date)
        guard let index = habits.firstIndex(where: { $0.id == id }), habits[index].auto == nil else { return }
        habits[index].toggle(on: date)
        save(habits, now: date)
    }
}

/// When the to-do list next clears and habit checkmarks reset.
nonisolated enum Midnight {
    static func next(after date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? date.addingTimeInterval(86_400)
    }
}
