//
//  YearWidget.swift
//  Ebb
//

import AppIntents
import SwiftUI
import WidgetKit

struct YearConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Year"
    static let description = IntentDescription("How much of the year, month, week, or day has passed.")

    @Parameter(title: "Period", default: .year)
    var period: ProgressPeriod

    @Parameter(title: "Style", default: .percent)
    var style: ProgressStyle

    @Parameter(title: "Show Details", default: true)
    var showDetails: Bool

    @Parameter(title: "Show Progress Bar", default: true)
    var showBar: Bool
    @Parameter(title: "Alignment", default: .automatic)
    var alignment: LauncherAlignment

    @Parameter(title: "Row", default: .row1)
    var row: WidgetRowOption

    @Parameter(title: "Side", default: .left)
    var side: WidgetSideOption
}

struct YearEntry: TimelineEntry {
    let date: Date
    let configuration: YearConfigurationIntent
}

struct YearProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> YearEntry {
        YearEntry(date: .now, configuration: YearConfigurationIntent())
    }

    func snapshot(for configuration: YearConfigurationIntent, in context: Context) async -> YearEntry {
        YearEntry(date: .now, configuration: configuration)
    }

    func timeline(for configuration: YearConfigurationIntent, in context: Context) async -> Timeline<YearEntry> {
        // A day moves fast enough to need frequent updates; longer periods don't.
        let step: TimeInterval = configuration.period == .day ? 15 * 60 : 60 * 60
        return steppedEntries(step: step) { YearEntry(date: $0, configuration: configuration) }
    }
}

struct YearWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: YearEntry

    private var align: ListAlignment { entry.configuration.alignment.resolved }

    private var period: ProgressPeriod { entry.configuration.period }
    private var style: ProgressStyle { entry.configuration.style }
    private var details: Bool { entry.configuration.showDetails }
    private var value: Double { TimeProgress.fraction(of: period.component, at: entry.date) }
    private var title: String { period.title(at: entry.date) }

    var body: some View {
        Group {
            if family.isAccessory {
                accessory
            } else if style.isPlus && !EbbPlus.isActive {
                PlusLocked(name: style.name)
            } else {
                switch style {
                case .percent: percentView
                case .bar: barView
                case .dots: dotsView
                case .ring: ringView
                case .countdown: countdownView
                }
            }
        }
        .padding(family.isAccessory ? 0 : 16)
        .ebbWidgetStyle(spot: WidgetSpot(row: entry.configuration.row, side: entry.configuration.side), identity: "year:" + entry.configuration.period.rawValue)
        .widgetURL(DeepLink.home.url)
    }

    @ViewBuilder
    private var accessory: some View {
        if family == .accessoryCircular {
            Gauge(value: value) { Text(title) } currentValueLabel: { Text("\(Int(value * 100))") }
                .gaugeStyle(.accessoryCircularCapacity)
        } else {
            VStack(alignment: align.horizontal, spacing: 4) {
                Text("\(title) · \(percent(value))").font(.headline)
                Gauge(value: value) { EmptyView() }.gaugeStyle(.accessoryLinearCapacity)
                Text(period.remainingText(at: entry.date)).font(.caption)
            }
        }
    }

    private var percentView: some View {
        VStack(alignment: align.horizontal, spacing: 6) {
            Caption(text: title)
            Spacer(minLength: 0)
            Text(percent(value, digits: family == .systemLarge ? 1 : 0))
                .font(.system(size: family.heroSize, weight: .thin))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            if entry.configuration.showBar {
                ThinBar(value: value, height: family == .systemLarge ? 8 : 5).padding(.vertical, 6)
            }
            if details {
                Caption(text: period.remainingText(at: entry.date))
            }
        }
        .frame(maxWidth: .infinity, alignment: align.frame)
    }

    private var barView: some View {
        VStack(alignment: align.horizontal, spacing: family == .systemSmall ? 8 : 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline.weight(.regular))
                Spacer()
                Text(percent(value)).font(.headline.weight(.light)).monospacedDigit()
            }
            Spacer(minLength: 0)
            ThinBar(value: value, height: family == .systemLarge ? 14 : 8)
            if details {
                Caption(text: period.remainingText(at: entry.date))
            }
        }
    }

    private var dotsView: some View {
        let units = period.units(at: entry.date)
        let columns: Int = switch (period, family) {
        case (.year, .systemSmall): 19
        case (.year, .systemMedium): 37
        case (.year, _): 21
        case (.month, _), (.week, _): 7
        case (.day, .systemMedium): 12
        case (.day, _): 6
        }
        return VStack(alignment: align.horizontal, spacing: 8) {
            if details {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.caption.weight(.medium))
                    Spacer()
                    Text(percent(value)).font(.caption).monospacedDigit().opacity(0.7)
                }
            }
            DotGrid(total: units.total, filled: units.current, columns: columns)
            if entry.configuration.showBar && family != .systemSmall {
                ThinBar(value: value, height: family == .systemLarge ? 8 : 5)
            }
        }
    }

    private var ringView: some View {
        HStack(spacing: 16) {
            Ring(value: value, lineWidth: family == .systemLarge ? 10 : 6) {
                Text(percent(value))
                    .font(.system(size: family == .systemLarge ? 34 : 20, weight: .light))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
            }
            if family == .systemMedium && details {
                VStack(alignment: align.horizontal, spacing: 4) {
                    Text(title).font(.headline.weight(.regular))
                    Caption(text: period.remainingText(at: entry.date))
                }
                .frame(maxWidth: .infinity, alignment: align.frame)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var countdownView: some View {
        let left = period.remaining(at: entry.date)
        return VStack(alignment: align.horizontal, spacing: 2) {
            Caption(text: title)
            Spacer(minLength: 0)
            Text(left.number)
                .font(.system(size: family.heroSize * 1.1, weight: .thin))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
            Text(left.unit).font(.subheadline.weight(.light))
            if entry.configuration.showBar {
                ThinBar(value: value, height: family == .systemLarge ? 8 : 5).padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: align.frame)
    }
}

struct YearWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "EbbYear", intent: YearConfigurationIntent.self, provider: YearProvider()) { entry in
            YearWidgetView(entry: entry)
        }
        .configurationDisplayName("Year")
        .description("How much of the year has passed. Edit to show the month, week, or day, and pick a style.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

#Preview("Year", as: .systemMedium) {
    YearWidget()
} timeline: {
    YearEntry(date: .now, configuration: YearConfigurationIntent())
}
