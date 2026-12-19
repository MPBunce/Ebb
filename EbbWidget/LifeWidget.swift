//
//  LifeWidget.swift
//  Ebb
//

import AppIntents
import SwiftUI
import WidgetKit

enum LifeStyle: String, AppEnum {
    case breakdown, percent, bar, years, ring, countdown

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Style"
    static let caseDisplayRepresentations: [LifeStyle: DisplayRepresentation] = [
        .breakdown: "Years, Weeks & Days",
        .percent: "Percent",
        .bar: "Bar",
        .years: "Years as Dots",
        .ring: "Ring (Plus)",
        .countdown: "Weeks Left (Plus)",
    ]

    var isPlus: Bool { self == .ring || self == .countdown }

    var name: String {
        switch self {
        case .breakdown: "Years, weeks & days"
        case .percent: "Percent"
        case .bar: "Bar"
        case .years: "Years"
        case .ring: "Ring"
        case .countdown: "Weeks left"
        }
    }
}

enum LifeFraming: String, AppEnum {
    case lived, remaining

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Show"
    static let caseDisplayRepresentations: [LifeFraming: DisplayRepresentation] = [
        .lived: "Life Lived", .remaining: "Life Remaining",
    ]
}

struct LifeConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Life"
    static let description = IntentDescription("How much of an average life you've lived.")

    @Parameter(title: "Style", default: .breakdown)
    var style: LifeStyle

    @Parameter(title: "Show", default: .remaining)
    var framing: LifeFraming

    @Parameter(title: "Show Progress Bar", default: true)
    var showBar: Bool
    @Parameter(title: "Alignment", default: .automatic)
    var alignment: LauncherAlignment

    @Parameter(title: "Row", default: .row1)
    var row: WidgetRowOption

    @Parameter(title: "Side", default: .left)
    var side: WidgetSideOption
}

struct LifeEntry: TimelineEntry {
    let date: Date
    let configuration: LifeConfigurationIntent
}

struct LifeProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> LifeEntry {
        LifeEntry(date: .now, configuration: LifeConfigurationIntent())
    }

    func snapshot(for configuration: LifeConfigurationIntent, in context: Context) async -> LifeEntry {
        LifeEntry(date: .now, configuration: configuration)
    }

    func timeline(for configuration: LifeConfigurationIntent, in context: Context) async -> Timeline<LifeEntry> {
        steppedEntries(step: 6 * 60 * 60) { LifeEntry(date: $0, configuration: configuration) }
    }
}

struct LifeWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "EbbLife", intent: LifeConfigurationIntent.self, provider: LifeProvider()) { entry in
            LifeWidgetView(entry: entry)
        }
        .configurationDisplayName("Life")
        .description("A gentle memento mori: the time you have left, in years, weeks, and days. Edit to change style or show time lived.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}
