//
//  LifeWidgetView.swift
//  Ebb
//

import AppIntents
import SwiftUI
import WidgetKit

struct LifeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: LifeEntry

    var align: ListAlignment { entry.configuration.alignment.resolved }

    var body: some View {
        Group {
            if let life = LifeProgress.load() {
                if family == .systemLarge || family == .systemMedium {
                    VStack(spacing: family == .systemLarge ? 14 : 6) {
                        content(life)
                        // "Remember that you will die": the Stoic reminder behind this widget.
                        Text("memento mori")
                            .font(.system(.footnote, design: .serif).italic())
                            .opacity(0.5)
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel("Memento mori: remember that you will die")
                    }
                } else {
                    content(life)
                }
            } else {
                VStack(alignment: align.horizontal, spacing: 4) {
                    Text("Life").font(.headline)
                    Text("Add your birthday in Ebb › Widgets.").font(.caption).opacity(0.7)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: align.frame)
            }
        }
        .padding(family.isAccessory ? 0 : 16)
        .ebbWidgetStyle(spot: WidgetSpot(row: entry.configuration.row, side: entry.configuration.side), identity: "life")
        .widgetURL(DeepLink.home.url)
    }

    @ViewBuilder
    private func content(_ life: LifeProgress) -> some View {
        let lived = life.fraction(at: entry.date)
        let showsRemaining = entry.configuration.framing == .remaining
        let value = showsRemaining ? 1 - lived : lived
        let label = showsRemaining ? "life remaining" : "life lived"
        let weeks = life.weeksRemaining(at: entry.date).formatted()
        let style = entry.configuration.style

        if family == .accessoryCircular {
            Gauge(value: lived) { Text("life") } currentValueLabel: { Text("\(Int(value * 100))") }
                .gaugeStyle(.accessoryCircularCapacity)
        } else if family == .accessoryRectangular {
            VStack(alignment: align.horizontal, spacing: 4) {
                Text("Life · \(percent(value, digits: 1))").font(.headline)
                Gauge(value: lived) { EmptyView() }.gaugeStyle(.accessoryLinearCapacity)
                Text(life.isInExtraTime(at: entry.date)
                     ? "Extra time: +\(life.breakdown(remaining: true, at: entry.date).weeks.formatted()) weeks"
                     : "\(weeks) weeks left").font(.caption)
            }
        } else if style.isPlus && !EbbPlus.isActive {
            PlusLocked(name: style.name)
        } else {
            switch style {
            case .breakdown:
                let span = life.breakdown(remaining: showsRemaining, at: entry.date)
                breakdownView(span,
                              title: span.isExtraTime ? "extra time" : (showsRemaining ? "life remaining" : "life lived"),
                              value: span.isExtraTime ? 1 : lived)
            case .percent:
                VStack(alignment: align.horizontal, spacing: 6) {
                    Caption(text: label)
                    Spacer(minLength: 0)
                    Text(percent(value, digits: 1))
                        .font(.system(size: family.heroSize, weight: .thin))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    if entry.configuration.showBar {
                        ThinBar(value: lived, height: family == .systemLarge ? 8 : 5).padding(.vertical, 6)
                    }
                    Caption(text: life.isInExtraTime(at: entry.date) ? "in extra time" : "\(weeks) weeks to go")
                }
                .frame(maxWidth: .infinity, alignment: align.frame)
            case .bar:
                VStack(alignment: align.horizontal, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(label.capitalized).font(.headline.weight(.regular))
                        Spacer()
                        Text(percent(value, digits: 1)).font(.headline.weight(.light)).monospacedDigit()
                    }
                    Spacer(minLength: 0)
                    ThinBar(value: lived, height: family == .systemLarge ? 14 : 8)
                    Caption(text: "\(LifeProgress.age(birthDate: life.birthDate, now: entry.date)) of about \(Int(life.expectancyYears.rounded())) years")
                }
            case .years:
                let total = Int(life.expectancyYears.rounded())
                let current = min(LifeProgress.age(birthDate: life.birthDate, now: entry.date) + 1, total)
                VStack(alignment: align.horizontal, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("one dot per year").font(.caption.weight(.medium))
                        Spacer()
                        Text(percent(lived)).font(.caption).monospacedDigit().opacity(0.7)
                    }
                    DotGrid(total: total, filled: current, columns: family == .systemMedium ? 20 : 10)
                    if entry.configuration.showBar && family != .systemSmall {
                        ThinBar(value: lived, height: family == .systemLarge ? 8 : 5)
                    }
                }
            case .ring:
                HStack(spacing: 16) {
                    Ring(value: lived, lineWidth: family == .systemLarge ? 10 : 6) {
                        Text(percent(value))
                            .font(.system(size: family == .systemLarge ? 34 : 20, weight: .light))
                            .monospacedDigit()
                            .minimumScaleFactor(0.5)
                    }
                    if family == .systemMedium {
                        VStack(alignment: align.horizontal, spacing: 4) {
                            Text(label.capitalized).font(.headline.weight(.regular))
                            Caption(text: "\(weeks) weeks to go")
                        }
                        .frame(maxWidth: .infinity, alignment: align.frame)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .countdown:
                let span = life.breakdown(remaining: true, at: entry.date)
                VStack(alignment: align.horizontal, spacing: 2) {
                    Caption(text: span.isExtraTime ? "extra time" : "make them count")
                    Spacer(minLength: 0)
                    Text(span.isExtraTime ? "+\(span.weeks.formatted())" : weeks)
                        .font(.system(size: family.heroSize, weight: .thin))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text(span.isExtraTime ? "weeks of extra time" : "weeks left").font(.subheadline.weight(.light))
                    if entry.configuration.showBar {
                        ThinBar(value: lived, height: family == .systemLarge ? 8 : 5).padding(.top, 8)
                    }
                }
                .frame(maxWidth: .infinity, alignment: align.frame)
            }
        }
    }
}

private extension LifeWidgetView {
    /// The same span in years, weeks, and days, each rounded.
    @ViewBuilder
    func breakdownView(_ span: LifeProgress.Breakdown, title: String, value: Double) -> some View {
        let sign = span.isExtraTime ? "+" : ""
        let rows = [
            (sign + span.years.formatted(), span.years == 1 ? "year" : "years"),
            (sign + span.weeks.formatted(), span.weeks == 1 ? "week" : "weeks"),
            (sign + span.days.formatted(), span.days == 1 ? "day" : "days"),
        ]
        if family == .systemMedium {
            VStack(alignment: align.horizontal, spacing: 10) {
                Caption(text: title)
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline) {
                    ForEach(rows, id: \.1) { number, unit in
                        VStack(alignment: align.horizontal, spacing: 0) {
                            Text(number)
                                .font(.system(size: 30, weight: .thin))
                                .monospacedDigit()
                                .minimumScaleFactor(0.5)
                                .lineLimit(1)
                            Text(unit).font(.caption).opacity(0.7)
                        }
                        .frame(maxWidth: .infinity, alignment: align.frame)
                    }
                }
                if entry.configuration.showBar {
                    ThinBar(value: value, height: 5)
                }
            }
        } else {
            let size: CGFloat = family == .systemLarge ? 44 : 22
            VStack(alignment: align.horizontal, spacing: family == .systemLarge ? 10 : 2) {
                Caption(text: title)
                Spacer(minLength: 0)
                ForEach(rows, id: \.1) { number, unit in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(number)
                            .font(.system(size: size, weight: .thin))
                            .monospacedDigit()
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                        Text(unit)
                            .font(family == .systemLarge ? .title3.weight(.light) : .caption)
                            .opacity(0.7)
                    }
                }
                if entry.configuration.showBar {
                    ThinBar(value: value, height: family == .systemLarge ? 8 : 4)
                        .padding(.top, family == .systemLarge ? 8 : 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: align.frame)
        }
    }
}
