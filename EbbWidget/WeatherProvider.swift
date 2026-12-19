//
//  WeatherProvider.swift
//  Ebb
//

import AppIntents
import SwiftUI
import WidgetKit

enum WeatherUnitOption: String, AppEnum {
    case automatic, celsius, fahrenheit

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Units"
    static let caseDisplayRepresentations: [WeatherUnitOption: DisplayRepresentation] = [
        .automatic: "Match iPhone", .celsius: "Celsius", .fahrenheit: "Fahrenheit",
    ]

    var resolved: TemperatureUnit {
        switch self {
        case .automatic: .local
        case .celsius: .celsius
        case .fahrenheit: .fahrenheit
        }
    }
}

enum WeatherForecast: String, AppEnum {
    case automatic, hourly, daily, none

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Forecast"
    static let caseDisplayRepresentations: [WeatherForecast: DisplayRepresentation] = [
        .automatic: "By Size", .hourly: "Next Hours", .daily: "Next Days", .none: "Just Now",
    ]
}

struct WeatherConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Weather"
    static let description = IntentDescription("The weather where you are.")

    @Parameter(title: "Units", default: .automatic)
    var units: WeatherUnitOption

    @Parameter(title: "Forecast", default: .automatic)
    var forecast: WeatherForecast

    @Parameter(title: "Show Icons", default: true)
    var showIcons: Bool

    @Parameter(title: "Show Place", default: true)
    var showPlace: Bool

    @Parameter(title: "Alignment", default: .automatic)
    var alignment: LauncherAlignment

    @Parameter(title: "Row", default: .row1)
    var row: WidgetRowOption

    @Parameter(title: "Side", default: .left)
    var side: WidgetSideOption
}

struct WeatherEntry: TimelineEntry {
    enum Content {
        case weather(WeatherSnapshot)
        /// Ebb hasn't been given location yet and there's nothing cached.
        case needsLocation
        case unavailable
    }

    let date: Date
    let content: Content
    let configuration: WeatherConfigurationIntent
}

struct WeatherProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WeatherEntry {
        WeatherEntry(date: .now, content: .weather(.sample), configuration: WeatherConfigurationIntent())
    }

    func snapshot(for configuration: WeatherConfigurationIntent, in context: Context) async -> WeatherEntry {
        let content: WeatherEntry.Content = context.isPreview
            ? .weather(WeatherStore.cached ?? .sample)
            : await load()
        return WeatherEntry(date: .now, content: content, configuration: configuration)
    }

    func timeline(for configuration: WeatherConfigurationIntent, in context: Context) async -> Timeline<WeatherEntry> {
        let content = await load()
        // Entries move the hourly list along; a fresh forecast comes every half hour or so.
        let entries = (0...2).map {
            WeatherEntry(date: .now.addingTimeInterval(Double($0) * 15 * 60), content: content, configuration: configuration)
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func load() async -> WeatherEntry.Content {
        let cached = WeatherStore.cached
        if let cached, !cached.isStale { return .weather(cached) }
        guard let target = await WeatherStore.location(using: OneShotLocation()) else {
            return cached.map { .weather($0) } ?? .needsLocation
        }
        if let fresh = try? await WeatherStore.fetch(for: target.location, placeName: target.name) { return .weather(fresh) }
        return cached.map { .weather($0) } ?? .unavailable
    }
}
