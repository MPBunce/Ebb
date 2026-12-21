//
//  HabitTypes.swift
//  Ebb
//

import Foundation

/// A calendar day as "yyyy-MM-dd", so completions don't shift with time zones or DST.
nonisolated enum DayKey {
    static func key(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The start of the day a key names.
    static func date(from key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// The `count` days ending with `date`, oldest first.
    static func days(endingOn date: Date, count: Int, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: date)
        return (0..<count).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }
}

/// Which days a habit is meant for.
nonisolated enum HabitSchedule: Codable, Equatable, Hashable {
    case daily
    /// Calendar weekday numbers (1 is Sunday).
    case days(Set<Int>)
    /// Any days, this many times a week.
    case weekly(Int)

    static let weekdays: HabitSchedule = .days([2, 3, 4, 5, 6])

    func isScheduled(_ date: Date, calendar: Calendar = .current) -> Bool {
        switch self {
        case .daily, .weekly: true
        case .days(let days): days.contains(calendar.component(.weekday, from: date))
        }
    }

    var isWeekly: Bool {
        if case .weekly = self { return true }
        return false
    }

    var label: String {
        switch self {
        case .daily: return "Every day"
        case .weekly(let n): return "\(n)× a week"
        case .days(let days):
            if days == [2, 3, 4, 5, 6] { return "Weekdays" }
            if days == [1, 7] { return "Weekends" }
            if days.count == 7 { return "Every day" }
            let symbols = Calendar.current.shortWeekdaySymbols
            // Monday first, the way most people read a week.
            return [2, 3, 4, 5, 6, 7, 1].filter(days.contains).map { symbols[$0 - 1] }.joined(separator: ", ")
        }
    }
}

/// Habits Ebb can tick off by itself, from what it already sees.
nonisolated enum HabitAuto: String, Codable, CaseIterable, Identifiable {
    /// A focus session ran to its end.
    case focusSession
    /// You backed out of an app at a mindful pause, a breather, or the block screen.
    case letGo
    /// Your daily limit wasn't reached. Only known once the day is over.
    case underLimit

    var id: Self { self }

    var defaultName: String {
        switch self {
        case .focusSession: "Finish a focus session"
        case .letGo: "Resist an app"
        case .underLimit: "Stay under my daily limit"
        }
    }

    var detail: String {
        switch self {
        case .focusSession: "Ticks itself when a focus session runs to the end."
        case .letGo: "Ticks itself when you back out of an app at a pause or the block screen."
        case .underLimit: "Ticks itself the day after, if you didn't hit your daily limit."
        }
    }

    /// Where the days it happened are kept, shared with the Screen Time extensions.
    var logKey: String {
        switch self {
        case .focusSession: DayLog.focusFinished
        case .letGo: DayLog.letGo
        case .underLimit: DayLog.limitReached
        }
    }
}

/// Days something happened, kept in the App Group by whichever part of Ebb saw it.
nonisolated enum DayLog {
    static let focusFinished = "dayLogFocusFinished"
    static let letGo = "dayLogLetGo"
    static let limitReached = "dayLogLimitReached"

    static func days(_ key: String) -> Set<String> {
        Set(AppGroup.defaults.stringArray(forKey: key) ?? [])
    }

    static func add(_ key: String, on date: Date = .now) {
        var days = days(key)
        days.insert(DayKey.key(for: date))
        // A year is plenty for streaks and the history map.
        let cutoff = DayKey.key(for: Calendar.current.date(byAdding: .day, value: -400, to: date) ?? date)
        AppGroup.defaults.set(days.filter { $0 >= cutoff }.sorted(), forKey: key)
    }
}
