//
//  TimeSavedProvider.swift
//  Ebb
//

import AppIntents
import SwiftUI
import WidgetKit

enum SavedStyle: String, AppEnum {
    case number, big, breakdown, equivalents

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Style"
    static let caseDisplayRepresentations: [SavedStyle: DisplayRepresentation] = [
        .number: "Number",
        .big: "Big",
        .breakdown: "Breakdown",
        .equivalents: "What It Adds Up To (Plus)",
    ]

    var isPlus: Bool { self == .equivalents }
}

enum SavedUnit: String, AppEnum {
    case hours, minutes, days

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Unit"
    static let caseDisplayRepresentations: [SavedUnit: DisplayRepresentation] = [
        .hours: "Hours", .minutes: "Minutes", .days: "Days",
    ]
}

struct SavedConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Time Saved"
    static let description = IntentDescription("Time Ebb has saved you.")

    @Parameter(title: "Style", default: .number)
    var style: SavedStyle

    @Parameter(title: "Unit", default: .hours)
    var unit: SavedUnit
    @Parameter(title: "Alignment", default: .automatic)
    var alignment: LauncherAlignment

    @Parameter(title: "Row", default: .row1)
    var row: WidgetRowOption

    @Parameter(title: "Side", default: .left)
    var side: WidgetSideOption
}

struct SavedEntry: TimelineEntry {
    let date: Date
    let configuration: SavedConfigurationIntent
}

struct SavedProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> SavedEntry {
        SavedEntry(date: .now, configuration: SavedConfigurationIntent())
    }

    func snapshot(for configuration: SavedConfigurationIntent, in context: Context) async -> SavedEntry {
        SavedEntry(date: .now, configuration: configuration)
    }

    func timeline(for configuration: SavedConfigurationIntent, in context: Context) async -> Timeline<SavedEntry> {
        // Ebb also reloads this whenever an app is let go or the block screen is closed.
        steppedEntries(step: 6 * 60 * 60) { SavedEntry(date: $0, configuration: configuration) }
    }
}
