//
//  TimeSavedWidget.swift
//  EbbWidget
//
//  Time Saved progress widget, in small, medium, and large with styles to choose from.
//  Year and Life live in YearWidget.swift and LifeWidget.swift; shared parts in WidgetParts.swift.
//

import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Time saved

struct TimeSavedWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SavedEntry

    private var align: ListAlignment { entry.configuration.alignment.resolved }

    var body: some View {
        let saved = TimeSaved.load()
        let style = entry.configuration.style

        Group {
            if family.isAccessory {
                accessory(saved)
            } else if style.isPlus && !EbbPlus.isActive {
                PlusLocked(name: "What it adds up to")
            } else {
                switch style {
                case .number: number(saved)
                case .big: big(saved)
                case .breakdown: breakdown(saved)
                case .equivalents: equivalents(saved)
                }
            }
        }
        .padding(family.isAccessory ? 0 : 16)
        .ebbWidgetStyle(spot: WidgetSpot(row: entry.configuration.row, side: entry.configuration.side), identity: "saved")
        .widgetURL(DeepLink.home.url)
    }

    private func amount(_ minutes: Int) -> (value: String, unit: String) {
        switch entry.configuration.unit {
        case .minutes:
            return (minutes.formatted(), minutes == 1 ? "minute" : "minutes")
        case .hours:
            // "12 minutes" reads better than "0.2 hours" until there's an hour.
            if minutes < 60 { return (minutes.formatted(), minutes == 1 ? "minute" : "minutes") }
            let hours = Double(minutes) / 60
            let text = hours < 10 ? hours.formatted(.number.precision(.fractionLength(1))) : Int(hours).formatted()
            return (text, minutes == 60 ? "hour" : "hours")
        case .days:
            let days = Double(minutes) / (60 * 24)
            return (days.formatted(.number.precision(.fractionLength(days < 10 ? 2 : 1))), "days")
        }
    }

    private func since(_ saved: TimeSaved) -> String {
        // Include the year once the start date is in an earlier year.
        let sameYear = Calendar.current.isDate(saved.since, equalTo: .now, toGranularity: .year)
        let format: Date.FormatStyle = sameYear ? .dateTime.month(.abbreviated).day() : .dateTime.month(.abbreviated).year()
        return "since \(saved.since.formatted(format))"
    }

    @ViewBuilder
    private func accessory(_ saved: TimeSaved) -> some View {
        let total = amount(saved.totalMinutes)
        if family == .accessoryCircular {
            VStack(spacing: 0) {
                Text(total.value).font(.title3.weight(.semibold)).minimumScaleFactor(0.5)
                Text(shortUnit).font(.caption2)
            }
        } else {
            VStack(alignment: align.horizontal) {
                Text("\(total.value) \(total.unit) saved").font(.headline)
                Text("with Ebb \(since(saved))").font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: align.frame)
        }
    }

    private var shortUnit: String {
        switch entry.configuration.unit {
        case .minutes: "min"
        case .hours: "hrs"
        case .days: "days"
        }
    }

    private func number(_ saved: TimeSaved) -> some View {
        let total = amount(saved.totalMinutes)
        return VStack(alignment: align.horizontal, spacing: 4) {
            Caption(text: "time saved")
            Spacer(minLength: 0)
            Text(total.value)
                .font(.system(size: family.heroSize * 1.1, weight: .thin))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text("\(total.unit) saved").font(.subheadline.weight(.light))
            Caption(text: since(saved))
        }
        .frame(maxWidth: .infinity, alignment: align.frame)
    }

    /// The number as large as the widget allows.
    private func big(_ saved: TimeSaved) -> some View {
        let total = amount(saved.totalMinutes)
        return VStack(alignment: align.horizontal, spacing: 0) {
            Caption(text: "time saved")
            Spacer(minLength: 0)
            Text(total.value)
                .font(.system(size: 400, weight: .ultraLight))
                .monospacedDigit()
                .minimumScaleFactor(0.05)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: align.frame)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline) {
                Text("\(total.unit) saved").font(family == .systemLarge ? .title2.weight(.light) : .subheadline.weight(.light))
                Spacer()
                Caption(text: since(saved))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: align.frame)
    }

    private func breakdown(_ saved: TimeSaved) -> some View {
        let total = amount(saved.totalMinutes)
        let letGo = amount(saved.resistedMinutes)
        let blocked = amount(saved.blockedMinutes)
        let letGoShare = saved.totalMinutes == 0 ? 1 : Double(saved.resistedMinutes) / Double(saved.totalMinutes)

        return VStack(alignment: align.horizontal, spacing: family == .systemSmall ? 6 : 10) {
            // Small widgets put the unit under the number so big totals have room.
            let header = family == .systemSmall
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
            header {
                Text(total.value)
                    .font(.system(size: family == .systemSmall ? 34 : 44, weight: .thin))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                Text(total.unit).font(.subheadline.weight(.light))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            // A split bar: mindful pauses, then the block screen.
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    Capsule().fill(.primary).frame(width: proxy.size.width * letGoShare)
                    Capsule().fill(.primary.opacity(0.35))
                }
            }
            .frame(height: 8)
            let small = family == .systemSmall
            row(small ? "Paused" : "Mindful pauses", detail: small ? nil : "\(saved.resistedCount.formatted())×",
                value: "\(letGo.value) \(small ? shortUnit : letGo.unit)", strong: true)
            row(small ? "Blocked" : "Block screen", detail: small ? nil : "\(saved.blockedCount.formatted())×",
                value: "\(blocked.value) \(small ? shortUnit : blocked.unit)", strong: false)
            if family == .systemLarge {
                Spacer(minLength: 0)
                Caption(text: "A typical visit to each app you didn't open, \(since(saved)).")
            }
        }
    }

    private func row(_ title: String, detail: String?, value: String, strong: Bool) -> some View {
        HStack {
            Circle().fill(.primary.opacity(strong ? 1 : 0.35)).frame(width: 6, height: 6)
            Text(title).font(.caption)
            if let detail { Text(detail).font(.caption).opacity(0.6) }
            Spacer()
            Text(value).font(.caption).monospacedDigit()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func equivalents(_ saved: TimeSaved) -> some View {
        let minutes = Double(saved.totalMinutes)
        // (icon, minutes each, singular, plural). Anything that rounds down to zero is skipped.
        let ideas: [(String, Double, String, String)] = [
            ("music.note", 4, "song", "songs"),
            ("cup.and.saucer", 20, "coffee with a friend", "coffees with a friend"),
            ("figure.walk", 30, "half-hour walk", "half-hour walks"),
            ("film", 120, "film", "films"),
            ("book.closed", 360, "book read", "books read"),
            ("bed.double", 480, "night of sleep", "nights of sleep"),
        ]
        let items: [(icon: String, text: String)] = ideas.compactMap { icon, each, one, many in
            let count = Int(minutes / each)
            guard count >= 1 else { return nil }
            return (icon, "\(count.formatted()) \(count == 1 ? one : many)")
        }
        .reversed()
        let count = family == .systemSmall ? 2 : (family == .systemMedium ? 3 : 6)
        let total = amount(saved.totalMinutes)

        return VStack(alignment: align.horizontal, spacing: family == .systemLarge ? 12 : 6) {
            let header = family == .systemSmall
                ? AnyLayout(VStackLayout(alignment: align.horizontal, spacing: 0))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 4))
            header {
                Text(total.value)
                    .font(.system(size: family == .systemLarge ? 44 : 28, weight: .thin))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                Text("\(total.unit) is enough for").font(.caption).opacity(0.7)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if items.isEmpty {
                Caption(text: "Let a few apps go and this fills up.")
            }
            ForEach(items.prefix(count), id: \.text) { item in
                Label(item.text, systemImage: item.icon)
                    .font(family == .systemLarge ? .body : .caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: align.frame)
    }
}

struct TimeSavedWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "EbbTimeSaved", intent: SavedConfigurationIntent.self, provider: SavedProvider()) { entry in
            TimeSavedWidgetView(entry: entry)
        }
        .configurationDisplayName("Time Saved")
        .description("Time Ebb has saved you: a typical visit for each app you didn't open. Edit to change style and units.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}
