//
//  Habit.swift
//  Shared between Ebb and its widgets.
//
//  Ebb Plus habits and to-dos. Both live in the App Group so the widgets can check things
//  off and Ebb can edit them. Checked-off to-dos disappear once the day they were checked
//  is over, so each morning starts with only what's left.
//

import Foundation

// MARK: - Habits

nonisolated struct Habit: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    /// Days it was done, as `DayKey`s.
    var completions: Set<String> = []
    /// Nil for habits made before Ebb kept it; their first completion stands in.
    var createdAt: Date? = nil
    var schedule: HabitSchedule = .daily
    /// How many a day counts as done: 1 is a plain tick, more counts up (8 glasses).
    var target = 1
    /// Counts so far on days that haven't reached the target, by `DayKey`.
    var progress: [String: Int] = [:]
    /// One missed day a week doesn't break the streak.
    var allowsSkip = false
    /// Minutes after midnight for a reminder on days it isn't done yet.
    var reminderMinutes: Int? = nil
    var auto: HabitAuto? = nil
    var isArchived = false
    /// Habit stacking: the thing it follows, like "I pour my morning coffee".
    var cue: String? = nil
    /// The two-minute version for hard days, like "put on my running shoes".
    var tinyVersion: String? = nil
    /// Days set aside in advance (sick, travelling), as `DayKey`s. They count as days off,
    /// not misses, so they don't break a streak. Limited to `skipsPerMonth`.
    var skips: Set<String> = []
    /// No "make it smaller / bigger" suggestion before this, after one was used or dismissed.
    var tuneQuietUntil: Date? = nil

    static let skipsPerMonth = 2

    var isCounted: Bool { target > 1 }

    /// "After I pour my morning coffee", ready to show under the name.
    var cueText: String? {
        guard let cue = cue?.trimmingCharacters(in: .whitespaces), !cue.isEmpty else { return nil }
        let lower = cue.lowercased()
        if lower.hasPrefix("after") || lower.hasPrefix("when") || lower.hasPrefix("before") || lower.hasPrefix("at ") { return cue }
        return "After " + cue
    }

    func isDone(on date: Date, calendar: Calendar = .current) -> Bool {
        completions.contains(DayKey.key(for: date, calendar: calendar))
    }

    func isSkipped(on date: Date, calendar: Calendar = .current) -> Bool {
        skips.contains(DayKey.key(for: date, calendar: calendar))
    }

    /// Scheduled and not set aside: a day it's meant to be done.
    func isExpected(on date: Date, calendar: Calendar = .current) -> Bool {
        schedule.isScheduled(date, calendar: calendar) && !isSkipped(on: date, calendar: calendar)
    }

    /// Skips still free in the month containing `date`.
    func skipsLeft(in date: Date, calendar: Calendar = .current) -> Int {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return 0 }
        let used = skips.compactMap { DayKey.date(from: $0, calendar: calendar) }.filter { month.contains($0) }.count
        return max(Self.skipsPerMonth - used, 0)
    }

    /// Whether a day can be set aside: a day it's due, not done, with a skip left. Weekly
    /// habits already let you pick your days, so they don't skip.
    func canSkip(on date: Date, calendar: Calendar = .current) -> Bool {
        !schedule.isWeekly && auto == nil && schedule.isScheduled(date, calendar: calendar)
            && !isDone(on: date, calendar: calendar) && !isSkipped(on: date, calendar: calendar)
            && skipsLeft(in: date, calendar: calendar) > 0
    }

    /// Sets a day aside, or takes the skip back.
    mutating func toggleSkip(on date: Date, calendar: Calendar = .current) {
        let key = DayKey.key(for: date, calendar: calendar)
        if skips.contains(key) {
            skips.remove(key)
        } else if canSkip(on: date, calendar: calendar) {
            skips.insert(key)
        }
    }

    /// The most recent day before `date` it was meant to be done, within two weeks.
    func lastExpectedDay(before date: Date, calendar: Calendar = .current) -> Date? {
        let start = startDay(calendar: calendar) ?? calendar.startOfDay(for: date)
        var day = calendar.startOfDay(for: date)
        for _ in 0..<14 {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { return nil }
            day = previous
            if day < start { return nil }
            if isExpected(on: day, calendar: calendar) { return day }
        }
        return nil
    }

    /// Never miss twice: due today, not done yet, and the last time it was due slipped.
    func needsComeback(asOf date: Date, calendar: Calendar = .current) -> Bool {
        guard !schedule.isWeekly, isExpected(on: date, calendar: calendar), !isDone(on: date, calendar: calendar),
              let previous = lastExpectedDay(before: date, calendar: calendar) else { return false }
        return !isDone(on: previous, calendar: calendar)
    }

    /// Days it's been due in a row without two misses back to back: the forgiving streak.
    /// One slip doesn't reset it; only missing twice in a row does.
    func neverMissedTwice(asOf date: Date, calendar: Calendar = .current) -> Int {
        guard !schedule.isWeekly, let start = startDay(calendar: calendar) else { return 0 }
        let today = calendar.startOfDay(for: date)
        var day = today
        var run = 0
        var missedLast = false
        var steps = 0
        while day >= start, steps < 1500 {
            steps += 1
            defer { day = calendar.date(byAdding: .day, value: -1, to: day) ?? start.addingTimeInterval(-1) }
            guard isExpected(on: day, calendar: calendar) else { continue }
            if isDone(on: day, calendar: calendar) {
                run += 1
                missedLast = false
            } else if day == today {
                continue
            } else if missedLast {
                // Two in a row: the slip before this one ends the run.
                return max(run - 1, 0)
            } else {
                run += 1
                missedLast = true
            }
        }
        return run
    }

    /// How many it's at on a day: the target once done.
    func count(on date: Date, calendar: Calendar = .current) -> Int {
        isDone(on: date, calendar: calendar) ? target : progress[DayKey.key(for: date, calendar: calendar)] ?? 0
    }

    /// A tap: ticks a plain habit on or off, or counts one more (back to zero once done).
    mutating func toggle(on date: Date, calendar: Calendar = .current) {
        let key = DayKey.key(for: date, calendar: calendar)
        if completions.contains(key) {
            completions.remove(key)
            progress[key] = nil
            return
        }
        let next = (progress[key] ?? 0) + 1
        skips.remove(key)
        if next >= target {
            completions.insert(key)
            progress[key] = nil
        } else {
            progress[key] = next
        }
    }

    /// One fewer, for counted habits.
    mutating func decrement(on date: Date, calendar: Calendar = .current) {
        let key = DayKey.key(for: date, calendar: calendar)
        let current = count(on: date, calendar: calendar)
        guard current > 0 else { return }
        completions.remove(key)
        progress[key] = current - 1 == 0 ? nil : current - 1
    }

    /// The first day it could have been done.
    func startDay(calendar: Calendar = .current) -> Date? {
        let first = completions.compactMap { DayKey.date(from: $0, calendar: calendar) }.min()
        let created = createdAt.map { calendar.startOfDay(for: $0) }
        switch (first, created) {
        case let (f?, c?): return min(f, c)
        case let (f?, nil): return f
        case let (nil, c?): return c
        default: return nil
        }
    }

    func weekID(_ date: Date, calendar: Calendar) -> Int {
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return (parts.yearForWeekOfYear ?? 0) * 100 + (parts.weekOfYear ?? 0)
    }

    /// Scheduled days in a row it's been done, ending today, or yesterday if today isn't
    /// done yet (so a streak doesn't look broken first thing in the morning). Days off don't
    /// count against it, and with skips allowed, one miss a week is forgiven. Weekly habits
    /// count weeks in a row that reached their target.
    func streak(asOf date: Date, calendar: Calendar = .current) -> Int {
        if case .weekly(let times) = schedule { return weekStreak(times: times, asOf: date, calendar: calendar) }
        let today = calendar.startOfDay(for: date)
        guard let start = startDay(calendar: calendar) else { return 0 }
        var day = today
        var count = 0
        var skipped: Set<Int> = []
        var steps = 0
        while day >= start, steps < 1500 {
            steps += 1
            defer { day = calendar.date(byAdding: .day, value: -1, to: day) ?? start.addingTimeInterval(-1) }
            guard isExpected(on: day, calendar: calendar) else { continue }
            if isDone(on: day, calendar: calendar) {
                count += 1
            } else if day == today {
                continue
            } else if allowsSkip, !skipped.contains(weekID(day, calendar: calendar)) {
                skipped.insert(weekID(day, calendar: calendar))
            } else {
                break
            }
        }
        return count
    }

    /// Times done in the week containing `date`.
    func doneThisWeek(_ date: Date, calendar: Calendar = .current) -> Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return 0 }
        return completions.compactMap { DayKey.date(from: $0, calendar: calendar) }
            .filter { week.contains($0) }.count
    }

    private func weekStreak(times: Int, asOf date: Date, calendar: Calendar) -> Int {
        guard let start = startDay(calendar: calendar) else { return 0 }
        var week = date
        var count = 0
        var isCurrent = true
        while week >= (calendar.dateInterval(of: .weekOfYear, for: start)?.start ?? start) {
            if doneThisWeek(week, calendar: calendar) >= times {
                count += 1
            } else if !isCurrent {
                break
            }
            isCurrent = false
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: week) else { break }
            week = previous
        }
        return count
    }

    /// "5 days" or, for weekly habits, "3 weeks".
    func streakText(asOf date: Date = .now, short: Bool = false, calendar: Calendar = .current) -> String {
        let n = streak(asOf: date, calendar: calendar)
        if schedule.isWeekly { return short ? "\(n)w" : "\(n) week\(n == 1 ? "" : "s")" }
        return short ? "\(n)d" : "\(n) day\(n == 1 ? "" : "s")"
    }
}

// MARK: - Tune-ups

// MARK: - To-dos
