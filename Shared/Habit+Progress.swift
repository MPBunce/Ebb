//
//  Habit+Progress.swift
//  Ebb
//

import Foundation

nonisolated extension Habit {
    enum CodingKeys: String, CodingKey {
        case id, name, completions, createdAt, schedule, target, progress, allowsSkip, reminderMinutes, auto, isArchived
        case cue, tinyVersion, skips, tuneQuietUntil
    }

    /// Habits saved by earlier versions only had a name and completions.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        completions = try c.decodeIfPresent(Set<String>.self, forKey: .completions) ?? []
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt)
        schedule = try c.decodeIfPresent(HabitSchedule.self, forKey: .schedule) ?? .daily
        target = max(try c.decodeIfPresent(Int.self, forKey: .target) ?? 1, 1)
        progress = try c.decodeIfPresent([String: Int].self, forKey: .progress) ?? [:]
        allowsSkip = try c.decodeIfPresent(Bool.self, forKey: .allowsSkip) ?? false
        reminderMinutes = try c.decodeIfPresent(Int.self, forKey: .reminderMinutes)
        auto = try c.decodeIfPresent(HabitAuto.self, forKey: .auto)
        isArchived = try c.decodeIfPresent(Bool.self, forKey: .isArchived) ?? false
        cue = try c.decodeIfPresent(String.self, forKey: .cue)
        tinyVersion = try c.decodeIfPresent(String.self, forKey: .tinyVersion)
        skips = try c.decodeIfPresent(Set<String>.self, forKey: .skips) ?? []
        tuneQuietUntil = try c.decodeIfPresent(Date.self, forKey: .tuneQuietUntil)
    }

    /// The longest run it's ever had, by the same rules as `streak`.
    func longestStreak(asOf date: Date = .now, calendar: Calendar = .current) -> Int {
        guard let start = startDay(calendar: calendar) else { return 0 }
        let today = calendar.startOfDay(for: date)
        var best = 0
        var run = 0
        if case .weekly(let times) = schedule {
            var week = calendar.dateInterval(of: .weekOfYear, for: start)?.start ?? start
            while week <= today {
                let isCurrent = calendar.isDate(week, equalTo: today, toGranularity: .weekOfYear)
                if doneThisWeek(week, calendar: calendar) >= times { run += 1 } else if !isCurrent { run = 0 }
                best = max(best, run)
                guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: week) else { break }
                week = next
            }
            return best
        }
        var day = start
        var skipped: Set<Int> = []
        while day <= today {
            if isExpected(on: day, calendar: calendar) {
                if isDone(on: day, calendar: calendar) {
                    run += 1
                    best = max(best, run)
                } else if day != today {
                    let week = weekID(day, calendar: calendar)
                    if allowsSkip, !skipped.contains(week) { skipped.insert(week) } else { run = 0 }
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return best
    }

    /// How many of the `days` days ending with `date` it was done.
    func doneCount(lastDays days: Int, endingOn date: Date, calendar: Calendar = .current) -> Int {
        DayKey.days(endingOn: date, count: days, calendar: calendar).filter { isDone(on: $0, calendar: calendar) }.count
    }

    /// Share of scheduled days done this month, so far (today counts once it's done).
    /// Weekly habits: share of the month's elapsed weeks that reached the target.
    func monthRate(asOf date: Date = .now, calendar: Calendar = .current) -> Double? {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return nil }
        let today = calendar.startOfDay(for: date)
        let from = max(month.start, startDay(calendar: calendar) ?? today)
        var scheduled = 0
        var done = 0
        var day = from
        while day <= today {
            if isExpected(on: day, calendar: calendar) {
                let isDoneDay = isDone(on: day, calendar: calendar)
                if day != today || isDoneDay {
                    scheduled += 1
                    if isDoneDay { done += 1 }
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        if case .weekly(let times) = schedule {
            // Expected so far: the target for each elapsed week, prorated.
            let expected = Double(times) * Double(max(scheduled, 1)) / 7
            return expected > 0 ? min(Double(done) / expected, 1) : nil
        }
        return scheduled > 0 ? Double(done) / Double(scheduled) : nil
    }

    /// The weekday missed most over the last 12 weeks, if any stands out.
    func mostMissedWeekday(asOf date: Date = .now, calendar: Calendar = .current) -> Int? {
        guard !schedule.isWeekly else { return nil }
        let start = startDay(calendar: calendar) ?? date
        var misses: [Int: Int] = [:]
        for day in DayKey.days(endingOn: date, count: 84, calendar: calendar).dropLast() where day >= start {
            if isExpected(on: day, calendar: calendar), !isDone(on: day, calendar: calendar) {
                misses[calendar.component(.weekday, from: day), default: 0] += 1
            }
        }
        guard let worst = misses.max(by: { $0.value < $1.value }), worst.value >= 2 else { return nil }
        return worst.key
    }

    /// Fills in the days an automatic habit happened, from what Ebb logged.
    mutating func syncAuto(now: Date = .now, calendar: Calendar = .current) {
        guard let auto else { return }
        let logged = DayLog.days(auto.logKey)
        let start = calendar.startOfDay(for: createdAt ?? now)
        switch auto {
        case .focusSession, .letGo:
            completions = logged.filter { (DayKey.date(from: $0, calendar: calendar) ?? .distantPast) >= start }
        case .underLimit:
            // Each finished day since it was added that didn't reach the limit.
            var days: Set<String> = []
            var day = start
            let today = calendar.startOfDay(for: now)
            while day < today {
                let key = DayKey.key(for: day, calendar: calendar)
                if !logged.contains(key) { days.insert(key) }
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
            completions = days
        }
    }
}

/// Atomic Habits' Goldilocks rule: a habit sticks when it's just hard enough. When one has
/// been slipping for two weeks Ebb suggests a smaller version; when it's been easy for a
/// month, a small step up. Nothing changes until the user picks an option.
nonisolated struct HabitTune {
    enum Kind { case smaller, bigger }

    struct Option: Identifiable {
        let title: String
        let apply: (inout Habit) -> Void
        var id: String { title }
    }

    let kind: Kind
    let options: [Option]

    var title: String { kind == .smaller ? "Make it smaller?" : "Ready for a bit more?" }

    func detail(for habit: Habit) -> String {
        kind == .smaller
            ? "It's slipped more often than not lately. A smaller version you'll actually do beats a big one you skip."
            : "You've hardly missed a day in a month. A small step up keeps it from getting stale."
    }

    /// Quiet for three weeks after a tune-up or "Keep as is", so the change has time to show.
    static let quietDays = 21
}

nonisolated extension Habit {
    /// Share of the days it was due in the `days` before today that it got done, and how
    /// many days that was. Weekly habits compare to their target.
    func recentRate(days: Int, asOf date: Date, calendar: Calendar = .current) -> (rate: Double, due: Int)? {
        let today = calendar.startOfDay(for: date)
        guard let start = startDay(calendar: calendar),
              let from = calendar.date(byAdding: .day, value: -days, to: today), start <= from else { return nil }
        let window = (1...days).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let done = window.filter { isDone(on: $0, calendar: calendar) }.count
        if case .weekly(let times) = schedule {
            let due = times * days / 7
            return due > 0 ? (min(Double(done) / Double(due), 1), due) : nil
        }
        let due = window.filter { isExpected(on: $0, calendar: calendar) }.count
        return due > 0 ? (Double(done) / Double(due), due) : nil
    }

    /// A suggested tune-up, if the last few weeks call for one.
    func tune(asOf date: Date = .now, calendar: Calendar = .current) -> HabitTune? {
        guard auto == nil, !isArchived else { return nil }
        if let quiet = tuneQuietUntil, quiet > date { return nil }
        if let recent = recentRate(days: 14, asOf: date, calendar: calendar), recent.due >= 5, recent.rate < 0.5 {
            let options = smallerOptions()
            return options.isEmpty ? nil : HabitTune(kind: .smaller, options: options)
        }
        if let recent = recentRate(days: 28, asOf: date, calendar: calendar), recent.due >= 12, recent.rate >= 0.9 {
            let options = biggerOptions()
            return options.isEmpty ? nil : HabitTune(kind: .bigger, options: options)
        }
        return nil
    }

    private func smallerOptions() -> [HabitTune.Option] {
        var options: [HabitTune.Option] = []
        if let tiny = tinyVersion?.trimmingCharacters(in: .whitespaces), !tiny.isEmpty, !isCounted {
            options.append(.init(title: "Make “\(tiny)” the habit for now") { habit in
                habit.tinyVersion = nil
                habit.name = tiny
            })
        }
        if isCounted, target > 1 {
            let half = max(target / 2, 1)
            options.append(.init(title: "Aim for \(half) a day instead of \(target)") { $0.target = half })
        }
        switch schedule {
        case .daily:
            options.append(.init(title: "4 days a week instead of every day") { $0.schedule = .weekly(4) })
        case .days(let days) where days.count > 2:
            options.append(.init(title: "\(days.count - 1) days a week instead of \(days.count)") { $0.schedule = .weekly(days.count - 1) })
        case .weekly(let times) where times > 1:
            options.append(.init(title: "\(times - 1)× a week instead of \(times)×") { $0.schedule = .weekly(times - 1) })
        default:
            break
        }
        return options
    }

    private func biggerOptions() -> [HabitTune.Option] {
        var options: [HabitTune.Option] = []
        if let (number, range) = firstNumber(in: name) {
            let next = Self.stepUp(number)
            let renamed = name.replacingCharacters(in: range, with: String(next))
            options.append(.init(title: "Try “\(renamed)”") { $0.name = renamed })
        }
        if isCounted {
            let next = target + max(target / 4, 1)
            options.append(.init(title: "Aim for \(next) a day instead of \(target)") { $0.target = next })
        }
        if case .weekly(let times) = schedule, times < 7 {
            options.append(.init(title: "\(times + 1)× a week instead of \(times)×") { $0.schedule = .weekly(times + 1) })
        }
        return options
    }

    /// A gentle step: 2 → 3, 5 → 7, 10 → 15, 20 → 30.
    static func stepUp(_ n: Int) -> Int {
        if n < 4 { return n + 1 }
        if n < 10 { return n + 2 }
        let raised = Double(n) * 1.5
        return Int((raised / 5).rounded()) * 5
    }

    private func firstNumber(in text: String) -> (Int, Range<String.Index>)? {
        guard let range = text.range(of: "[0-9]+", options: .regularExpression), let n = Int(text[range]) else { return nil }
        return (n, range)
    }

    /// Applies an option and gives the change three weeks before suggesting again.
    mutating func applyTune(_ option: HabitTune.Option, now: Date = .now, calendar: Calendar = .current) {
        option.apply(&self)
        quietTune(now: now, calendar: calendar)
    }

    mutating func quietTune(now: Date = .now, calendar: Calendar = .current) {
        tuneQuietUntil = calendar.date(byAdding: .day, value: HabitTune.quietDays, to: now)
    }
}
