//
//  WidgetParts.swift
//  Ebb
//

import AppIntents
import SwiftUI
import WidgetKit

func percent(_ value: Double, digits: Int = 0) -> String {
    (value * 100).formatted(.number.precision(.fractionLength(digits))) + "%"
}

/// Entries every `step` for the next day; views compute everything from the date.
func steppedEntries<Entry>(step: TimeInterval, make: (Date) -> Entry) -> Timeline<Entry> {
    let now = Date.now
    let count = max(Int((24 * 60 * 60) / step), 1)
    return Timeline(entries: (0...count).map { make(now.addingTimeInterval(Double($0) * step)) }, policy: .atEnd)
}

struct ThinBar: View {
    let value: Double
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.18))
                Capsule().fill(.primary).frame(width: max(proxy.size.width * value, height))
            }
        }
        .frame(height: height)
    }
}

struct Ring<Center: View>: View {
    let value: Double
    var lineWidth: CGFloat = 5
    @ViewBuilder var center: Center

    var body: some View {
        ZStack {
            Circle().stroke(.primary.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: value)
                .stroke(.primary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            center
        }
        .padding(lineWidth / 2)
    }
}

/// A grid of dots, filled up to `filled`, with the current one highlighted.
struct DotGrid: View {
    let total: Int
    let filled: Int
    let columns: Int

    var body: some View {
        Canvas { context, size in
            let rows = Int((Double(total) / Double(columns)).rounded(.up))
            let cell = min(size.width / CGFloat(columns), size.height / CGFloat(max(rows, 1)))
            let dot = cell * 0.66
            let xOffset = (size.width - cell * CGFloat(columns)) / 2
            for index in 0..<total {
                let rect = CGRect(
                    x: xOffset + CGFloat(index % columns) * cell + (cell - dot) / 2,
                    y: CGFloat(index / columns) * cell + (cell - dot) / 2,
                    width: dot, height: dot
                )
                let opacity: Double = index + 1 == filled ? 1 : (index < filled ? 0.7 : 0.16)
                context.fill(Path(ellipseIn: rect), with: .color(Appearance.text.color.opacity(opacity)))
            }
        }
    }
}

struct Caption: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption)
            .opacity(0.6)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// Shown in place of a Plus style for free users.
struct PlusLocked: View {
    let name: String
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock")
            Text(name).font(.headline)
            Text("Part of Ebb Plus").font(.caption).opacity(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension WidgetFamily {
    var isAccessory: Bool { [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains(self) }

    /// Big-number size for each family.
    var heroSize: CGFloat {
        switch self {
        case .systemSmall: 42
        case .systemMedium: 52
        case .systemLarge: 76
        default: 30
        }
    }
}

enum ProgressPeriod: String, AppEnum {
    case day, week, month, year

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Period"
    static let caseDisplayRepresentations: [ProgressPeriod: DisplayRepresentation] = [
        .day: "Today", .week: "This Week", .month: "This Month", .year: "This Year",
    ]

    var component: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }

    func title(at date: Date) -> String {
        switch self {
        case .day: date.formatted(.dateTime.weekday(.wide))
        case .week: "This week"
        case .month: date.formatted(.dateTime.month(.wide))
        case .year: date.formatted(.dateTime.year())
        }
    }

    /// What's left as a number and a unit, e.g. ("91", "days left").
    func remaining(at date: Date, calendar: Calendar = .current) -> (number: String, unit: String) {
        guard let interval = calendar.dateInterval(of: component, for: date) else { return ("", "") }
        let seconds = interval.end.timeIntervalSince(date)
        if self == .day {
            let hours = Int(seconds / 3600)
            if hours >= 1 { return ("\(hours)", hours == 1 ? "hour left" : "hours left") }
            return ("\(Int(seconds / 60))", "minutes left")
        }
        let days = Int((seconds / 86400).rounded(.up))
        return ("\(days)", days == 1 ? "day left" : "days left")
    }

    func remainingText(at date: Date) -> String {
        let left = remaining(at: date)
        return "\(left.number) \(left.unit)"
    }

    /// Units for the dots style: hours of the day, days of the week, month, or year.
    func units(at date: Date, calendar: Calendar = .current) -> (total: Int, current: Int) {
        switch self {
        case .day:
            return (24, calendar.component(.hour, from: date) + 1)
        case .week:
            return (calendar.range(of: .weekday, in: .weekOfYear, for: date)?.count ?? 7,
                    calendar.ordinality(of: .weekday, in: .weekOfYear, for: date) ?? 1)
        case .month:
            return (calendar.range(of: .day, in: .month, for: date)?.count ?? 30,
                    calendar.component(.day, from: date))
        case .year:
            return (calendar.range(of: .day, in: .year, for: date)?.count ?? 365,
                    calendar.ordinality(of: .day, in: .year, for: date) ?? 1)
        }
    }
}

enum ProgressStyle: String, AppEnum {
    case percent, bar, dots, ring, countdown

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Style"
    static let caseDisplayRepresentations: [ProgressStyle: DisplayRepresentation] = [
        .percent: "Percent",
        .bar: "Bar",
        .dots: "Dots",
        .ring: "Ring (Plus)",
        .countdown: "Countdown (Plus)",
    ]

    var isPlus: Bool { self == .ring || self == .countdown }

    var name: String {
        switch self {
        case .percent: "Percent"
        case .bar: "Bar"
        case .dots: "Dots"
        case .ring: "Ring"
        case .countdown: "Countdown"
        }
    }
}
