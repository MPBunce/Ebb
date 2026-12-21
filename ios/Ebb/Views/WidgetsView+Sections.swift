//
//  WidgetsView+Sections.swift
//  Ebb
//

import SwiftUI
import WidgetKit

extension WidgetsView {
    var clockSection: some View {
        Section {
            ForEach(ClockStyle.allCases) { style in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: icon(for: style))
                        .font(.title3)
                        .frame(width: 28)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(style.name)
                            if style.isPlus && !store.isPlus { PlusBadge() }
                        }
                        Text(style.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .opacity(style.isPlus && !store.isPlus ? 0.6 : 1)
                .accessibilityElement(children: .combine)
            }
            if !store.isPlus {
                NavigationLink("About Ebb Plus") { EbbPlusView() }
            }
        } header: {
            Text("Clock widget styles")
        } footer: {
            Text("Add the Clock widget, then long-press it › Edit Widget › Style.")
        }
    }
    func icon(for style: ClockStyle) -> String {
        switch style {
        case .digital: "textformat.123"
        case .analog: "clock"
        case .stacked: "square.stack"
        case .words: "text.quote"
        case .dayRing: "circle.dashed"
        }
    }
    var colorsSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Appearance.presets) { preset in
                        let isSelected = backgroundHex == preset.background
                        Button {
                            if SceneWallpaper.current != nil { SceneRenderer.clear() }
                            backgroundHex = preset.background
                            textHex = preset.text
                        } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(HexColor(hex: preset.background)!.color)
                                    .overlay {
                                        Text("Aa")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(HexColor(hex: preset.text)!.color)
                                    }
                                    .overlay {
                                        Circle().strokeBorder(isSelected ? Color.accentColor : Color.secondary.opacity(0.3),
                                                              lineWidth: isSelected ? 2 : 1)
                                    }
                                    .frame(width: 44, height: 44)
                                Text(preset.name)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(preset.name)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            }
            NavigationLink("Scenes, custom colors & wallpaper") { AppearanceView() }
        } header: {
            Text("Colors")
        } footer: {
            Text("Every widget uses this color. Set a wallpaper in the same color so the widgets' edges disappear.")
        }
    }
    var lifeSection: some View {
        Section {
            if let birthDate {
                DatePicker("Birthday",
                           selection: Binding(get: { birthDate }, set: { saveBirthDate($0) }),
                           in: Self.birthDateRange,
                           displayedComponents: .date)
                LabeledContent("Age", value: "\(LifeProgress.age(birthDate: birthDate))")
                Picker("Sex", selection: $sex) {
                    ForEach(Sex.allCases) { Text($0.label).tag($0) }
                }
                LabeledContent("Life expectancy", value: "\(sex.lifeExpectancy.formatted()) years")
                Button("Remove birthday", role: .destructive) { saveBirthDate(nil) }
            } else {
                Button("Add your birthday") {
                    saveBirthDate(Calendar.current.date(byAdding: .year, value: -30, to: .now))
                }
            }
        } header: {
            Text("Life widget")
        } footer: {
            Text("Shows how much of an average life you've lived, using US averages from the CDC (2023). Your birthday and sex never leave this iPhone.")
        }
    }
    var timeSavedSection: some View {
        Section {
            Stepper("Other apps: \(minutesPerResist) min a visit", value: $minutesPerResist, in: 1...30)
        } header: {
            Text("Time Saved widget")
        } footer: {
            Text("An estimate per app you resist. Help explains how it's counted.")
        }
    }
}
