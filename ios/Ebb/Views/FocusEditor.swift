//
//  FocusEditor.swift
//  Ebb
//

import FamilyControls
import SwiftUI

/// Create or edit a focus: name, hours, days, and its apps.
struct FocusEditor: View {
    @Environment(FocusManager.self) private var focus
    @Environment(\.dismiss) private var dismiss
    @State var period: WorkPeriod
    let isNew: Bool
    @State private var isPicking = false

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $period.name)
                Toggle("On", isOn: $period.isEnabled)
            }
            Section {
                Picker("Mode", selection: $period.mode) {
                    ForEach(FocusBlockMode.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                Button {
                    isPicking = true
                } label: {
                    LabeledContent(period.mode == .allowOnly ? "Apps to allow" : "Apps to block") {
                        Text(period.hasApps ? period.appsSummary : "Choose")
                    }
                }
            } header: {
                Text("Apps")
            } footer: {
                Text(period.mode == .allowOnly
                     ? "Everything is blocked except the apps you choose. Phone and other essentials stay available. Allow Ebb too, so your launcher widgets keep working."
                     : "Only the apps you choose are blocked. Everything else stays open.")
            }
            Section("Hours") {
                DatePicker("Starts", selection: minutes($period.start), displayedComponents: .hourAndMinute)
                DatePicker("Ends", selection: minutes($period.end), displayedComponents: .hourAndMinute)
            }
            Section {
                WeekdayPicker(selection: $period.weekdays)
                    .padding(.vertical, 4)
            } header: {
                Text("Which days")
            } footer: {
                Text("Blocks only on the days you pick. If it ends after midnight, it counts for the day it starts.")
            }
            if !isNew {
                Section {
                    Button("Delete focus", role: .destructive) {
                        focus.workPeriods.removeAll { $0.id == period.id }
                        dismiss()
                    }
                }
            }
        }
        .navigationTitle(isNew ? "New focus" : period.name)
        .navigationBarTitleDisplayMode(.inline)
        .familyActivityPicker(
            headerText: period.mode == .allowOnly
                ? "Choose what stays open. Everything else is blocked."
                : "Choose what to block during this focus.",
            isPresented: $isPicking,
            selection: $period.selection
        )
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    if let index = focus.workPeriods.firstIndex(where: { $0.id == period.id }) {
                        focus.workPeriods[index] = period
                    } else {
                        focus.workPeriods.append(period)
                    }
                    dismiss()
                }
                .disabled(!canSave)
            }
        }
    }

    private var canSave: Bool {
        !period.weekdays.isEmpty && period.start != period.end
            && !period.name.trimmingCharacters(in: .whitespaces).isEmpty
            && (period.hasApps || period.mode == .allowOnly)
    }

    private func minutes(_ value: Binding<Int>) -> Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: value.wrappedValue / 60, minute: value.wrappedValue % 60,
                                  second: 0, of: .now) ?? .now
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            value.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }
}

/// Seven tappable day circles, starting on the locale's first weekday.
private struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    private var days: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    private static let presets: [(String, Set<Int>)] = [
        ("Weekdays", [2, 3, 4, 5, 6]), ("Weekends", [1, 7]), ("Every day", Set(1...7)),
    ]

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach(Self.presets, id: \.0) { name, days in
                    let isOn = selection == days
                    Button { selection = days } label: {
                        Text(name)
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity)
                            .background(Capsule().fill(isOn ? Color.primary : Color.secondary.opacity(0.15)))
                            .foregroundStyle(isOn ? Color(.systemBackground) : .primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            dayCircles
        }
    }

    private var dayCircles: some View {
        HStack(spacing: 6) {
            ForEach(days, id: \.self) { day in
                let isOn = selection.contains(day)
                Button {
                    if isOn { selection.remove(day) } else { selection.insert(day) }
                } label: {
                    Text(Calendar.current.veryShortWeekdaySymbols[day - 1])
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(Circle().fill(isOn ? Color.primary : Color.secondary.opacity(0.15)))
                        .foregroundStyle(isOn ? Color(.systemBackground) : .primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}
