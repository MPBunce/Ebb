//
//  HabitRows.swift
//  Ebb
//

import SwiftUI
import WidgetKit

/// Shown instead of habits or to-dos for free users: a look at the real thing, then the lock.
struct RoutinesLocked<Preview: View>: View {
    let title: String
    let detail: String
    @ViewBuilder let preview: Preview

    var body: some View {
        VStack(spacing: 24) {
            preview
                .allowsHitTesting(false)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 22).fill(Color(.secondarySystemBackground)))
                // Sits on the card's top edge so it never covers a row.
                .overlay(alignment: .top) {
                    Text("Preview")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color(.tertiarySystemBackground)))
                        .offset(y: -10)
                }
                .padding(.horizontal, 24)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Label(title, systemImage: "lock")
                    .font(.title3.weight(.semibold))
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            NavigationLink("Unlock with Ebb Plus") { EbbPlusView() }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
            Spacer()
        }
        .padding(.top, 32)
    }
}

/// Sample rows for the locked preview.
struct SampleRow: View {
    let title: String
    let detail: String
    let done: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(done ? Color.indigo : Color.secondary)
            Text(title).strikethrough(done && detail.isEmpty)
            Spacer()
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct HabitRow: View {
    let habit: Habit
    let onToggle: () -> Void

    var body: some View {
        let done = habit.isDone(on: .now)
        let streak = habit.streak(asOf: .now)
        NavigationLink {
            HabitDetailView(habitID: habit.id)
        } label: {
            HStack(spacing: 12) {
                // Its own button, so tapping the circle checks it off instead of opening history.
                Button(action: onToggle) {
                    HabitCheck(habit: habit, day: .now)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(habit.auto != nil)
                .accessibilityLabel(habit.auto != nil ? "Automatic" : habit.isCounted ? "Add one" : done ? "Mark not done" : "Mark done today")
                VStack(alignment: .leading, spacing: 4) {
                    Text(habit.name)
                        .foregroundStyle(.primary)
                    if habit.needsComeback(asOf: .now) {
                        ComebackTag(habit: habit)
                    }
                    HStack(spacing: 6) {
                        WeekDots(habit: habit, size: 7, spacing: 4)
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if streak > 0 {
                    Label(habit.streakText(), systemImage: "flame")
                        .labelStyle(.titleAndIcon)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityValue(done ? "Done today" : "Not done today")
    }

    private var subtitle: String {
        var parts: [String] = []
        if habit.isSkipped(on: .now) { parts.append("Skipped today") }
        if let cue = habit.cueText { parts.append(cue) }
        if habit.auto != nil { parts.append("Automatic") }
        if habit.isCounted { parts.append("\(habit.count(on: .now)) of \(habit.target)") }
        if case .weekly(let times) = habit.schedule { parts.append("\(habit.doneThisWeek(.now)) of \(times) this week") }
        else if habit.schedule != .daily { parts.append(habit.schedule.label) }
        return parts.joined(separator: " · ")
    }
}

/// The last seven days, today last: filled when done, a ring for today until it is,
/// faint on days off and skipped days.
struct WeekDots: View {
    let habit: Habit
    var size: CGFloat = 7
    var spacing: CGFloat = 4

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(DayKey.days(endingOn: .now, count: 7), id: \.self) { day in
                let isToday = Calendar.current.isDateInToday(day)
                if habit.isDone(on: day) {
                    Circle().fill(Color.indigo).frame(width: size, height: size)
                } else if isToday && habit.isExpected(on: day) {
                    Circle().strokeBorder(Color.secondary.opacity(0.6), lineWidth: 1).frame(width: size, height: size)
                } else {
                    Circle().fill(Color.secondary.opacity(habit.isExpected(on: day) ? 0.25 : 0.08)).frame(width: size, height: size)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Never miss twice: shown on a habit that slipped last time and isn't done yet.
struct ComebackTag: View {
    let habit: Habit

    var body: some View {
        Text(habit.tinyVersion.map { "Don't miss twice · at least \($0.lowercased())" } ?? "Don't miss twice")
            .font(.caption)
            .foregroundStyle(.orange)
            .lineLimit(1)
    }
}

/// The tick for a habit: a circle, a filling ring for counted ones, a sparkle for automatic ones.
private struct HabitCheck: View {
    let habit: Habit
    let day: Date

    var body: some View {
        let done = habit.isDone(on: day)
        if habit.isCounted && !done {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.35), lineWidth: 2)
                Circle()
                    .trim(from: 0, to: CGFloat(habit.count(on: day)) / CGFloat(habit.target))
                    .stroke(Color.indigo, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "plus").font(.caption.weight(.bold)).foregroundStyle(.indigo)
            }
            .frame(width: 24, height: 24)
        } else {
            Image(systemName: done ? "checkmark.circle.fill" : habit.auto != nil ? "sparkles" : "circle")
                .font(.title2)
                .foregroundStyle(done ? Color.indigo : Color.secondary)
                .contentTransition(.symbolEffect(.replace))
        }
    }
}

/// A habit on the main screen: tick it (or count one more) without leaving.
struct DashboardHabitRow: View {
    let habit: Habit
    let onToggle: () -> Void

    var body: some View {
        let done = habit.isDone(on: .now)
        HStack(spacing: 12) {
            Button(action: onToggle) {
                HabitCheck(habit: habit, day: .now)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(habit.auto != nil)
            .accessibilityLabel(habit.auto != nil ? "Automatic" : habit.isCounted ? "Add one" : done ? "Mark not done" : "Mark done")
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .foregroundStyle(done ? .secondary : .primary)
                if habit.needsComeback(asOf: .now) {
                    ComebackTag(habit: habit)
                } else if let line = detail {
                    Text(line).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            WeekDots(habit: habit, size: 6, spacing: 3)
            let streak = habit.streak(asOf: .now)
            if streak > 0 {
                HStack(spacing: 2) {
                    Image(systemName: "flame.fill").font(.caption2)
                    Text(habit.streakText(short: true))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 36, alignment: .trailing)
                .accessibilityLabel("\(habit.streakText()) streak")
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// The count so far, or the tiny version as a nudge while it isn't done.
    private var detail: String? {
        if habit.isCounted && !habit.isDone(on: .now) { return "\(habit.count(on: .now)) of \(habit.target)" }
        if !habit.isDone(on: .now), let tiny = habit.tinyVersion, !tiny.isEmpty { return "At least: \(tiny.lowercased())" }
        return habit.cueText
    }
}
