//
//  ClockProvider.swift
//  Ebb
//

import AppIntents
import SwiftUI
import WidgetKit

extension ClockStyle: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Clock Style"
    static let caseDisplayRepresentations: [ClockStyle: DisplayRepresentation] = [
        .digital: "Digital",
        .analog: "Analog",
        .stacked: "Stacked (Plus)",
        .words: "Words (Plus)",
        .dayRing: "Day ring (Plus)",
    ]
}

struct ClockConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Clock"
    static let description = IntentDescription("Choose a clock style.")

    @Parameter(title: "Style", default: .digital)
    var style: ClockStyle

    @Parameter(title: "Show Date", default: true)
    var showDate: Bool

    @Parameter(title: "Show Progress Bar", default: true)
    var showProgress: Bool
    @Parameter(title: "Alignment", default: .automatic)
    var alignment: LauncherAlignment

    @Parameter(title: "Row", default: .row1)
    var row: WidgetRowOption

    @Parameter(title: "Side", default: .left)
    var side: WidgetSideOption
}

struct ClockEntry: TimelineEntry {
    let date: Date
    let style: ClockStyle
    var showDate = true
    var showProgress = true
    var alignment: ListAlignment = .leading
    var spot: WidgetSpot? = nil
}

struct ClockProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ClockEntry {
        ClockEntry(date: .now, style: .digital)
    }

    func snapshot(for configuration: ClockConfigurationIntent, in context: Context) async -> ClockEntry {
        ClockEntry(date: .now, style: configuration.style, showDate: configuration.showDate, showProgress: configuration.showProgress, alignment: configuration.alignment.resolved, spot: WidgetSpot(row: configuration.row, side: configuration.side))
    }

    func timeline(for configuration: ClockConfigurationIntent, in context: Context) async -> Timeline<ClockEntry> {
        let style = configuration.style
        // `Text(date, style: .time)` shows the entry's time and doesn't tick by itself, so
        // every style needs an entry on each minute boundary to stay in step with the status bar.
        let entries = MinuteTimeline.dates().map { ClockEntry(date: $0, style: style, showDate: configuration.showDate, showProgress: configuration.showProgress, alignment: configuration.alignment.resolved, spot: WidgetSpot(row: configuration.row, side: configuration.side)) }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

/// Entry dates on each minute boundary, starting with the current minute.
enum MinuteTimeline {
    static func dates(from now: Date = .now, count: Int = 180) -> [Date] {
        let start = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        return (0..<count).map { start.addingTimeInterval(Double($0) * 60) }
    }
}
