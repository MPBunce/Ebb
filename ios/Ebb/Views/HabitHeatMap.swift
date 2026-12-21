//
//  HabitHeatMap.swift
//  Ebb
//

import SwiftUI
import WidgetKit

/// A GitHub-style grid: one column per week, one row per weekday, filled on days it was done.
struct HabitHeatMap: View {
    let habit: Habit
    let onTap: (Date) -> Void

    private let weeks = 26
    private let gap: CGFloat = 3
    @State private var width: CGFloat = 320

    private var cell: CGFloat { max((width - 24 - gap * CGFloat(weeks - 1)) / CGFloat(weeks), 4) }
    private var calendar: Calendar { .current }

    /// The first day of the week, `weeks - 1` weeks before this one.
    private var start: Date {
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? calendar.startOfDay(for: .now)
        return calendar.date(byAdding: .weekOfYear, value: -(weeks - 1), to: thisWeek) ?? thisWeek
    }

    private func day(week: Int, weekday: Int) -> Date {
        calendar.date(byAdding: .day, value: week * 7 + weekday, to: start) ?? start
    }

    var body: some View {
        let today = calendar.startOfDay(for: .now)
        VStack(alignment: .leading, spacing: 4) {
            monthLabels(cell: cell)
            HStack(alignment: .top, spacing: gap) {
                weekdayLabels(cell: cell)
                ForEach(0..<weeks, id: \.self) { week in
                    VStack(spacing: gap) {
                        ForEach(0..<7, id: \.self) { weekday in
                            let date = day(week: week, weekday: weekday)
                            if date > today {
                                Color.clear.frame(width: cell, height: cell)
                            } else {
                                let done = habit.isDone(on: date)
                                RoundedRectangle(cornerRadius: cell * 0.25)
                                    .fill(done ? Color.indigo
                                          : habit.isSkipped(on: date) ? Color.indigo.opacity(0.18)
                                          : Color.secondary.opacity(habit.schedule.isScheduled(date) ? 0.15 : 0.05))
                                    .overlay {
                                        if calendar.isDate(date, inSameDayAs: today) {
                                            RoundedRectangle(cornerRadius: cell * 0.25)
                                                .strokeBorder(Color.primary.opacity(0.6), lineWidth: 1)
                                        }
                                    }
                                    .frame(width: cell, height: cell)
                                    .contentShape(Rectangle())
                                    .onTapGesture { onTap(date) }
                                    .accessibilityElement()
                                    .accessibilityLabel(date.formatted(date: .abbreviated, time: .omitted))
                                    .accessibilityValue(done ? "Done" : habit.isSkipped(on: date) ? "Skipped" : "Not done")
                                    .accessibilityAddTraits(.isButton)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func monthLabels(cell: CGFloat) -> some View {
        HStack(spacing: gap) {
            Color.clear.frame(width: 24 - gap, height: 12)
            ForEach(0..<weeks, id: \.self) { week in
                let first = day(week: week, weekday: 0)
                let previous = day(week: max(week - 1, 0), weekday: 0)
                let isNewMonth = week == 0 || calendar.component(.month, from: first) != calendar.component(.month, from: previous)
                Text(isNewMonth ? first.formatted(.dateTime.month(.abbreviated)) : "")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .frame(width: cell, height: 12, alignment: .leading)
            }
        }
    }

    private func weekdayLabels(cell: CGFloat) -> some View {
        let symbols = calendar.veryShortWeekdaySymbols
        return VStack(spacing: gap) {
            ForEach(0..<7, id: \.self) { row in
                let weekday = (calendar.firstWeekday - 1 + row) % 7
                Text(row % 2 == 1 ? symbols[weekday] : "")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .frame(width: 24 - gap, height: cell, alignment: .leading)
            }
        }
    }
}
