//
//  WidgetsView.swift
//  Ebb
//
//  One page for everything on the Home Screen: whether the widgets are added, what the
//  Apps widget shows and how it looks, the shared colors, and the extra widgets' settings.
//

import SwiftUI
import WidgetKit

struct WidgetsView: View {
    @Environment(LauncherStore.self) var store
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(AppGroup.Key.listAlignment, store: AppGroup.defaults) var alignment = ListAlignment.leading
    @AppStorage(AppGroup.Key.listTextSize, store: AppGroup.defaults) private var textSize = ListTextSize.medium
    @AppStorage(AppGroup.Key.typeface, store: AppGroup.defaults) private var typeface = Typeface.system
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults) var backgroundHex = Appearance.defaultBackground
    @AppStorage(AppGroup.Key.textHex, store: AppGroup.defaults) var textHex = Appearance.defaultText
    @AppStorage(AppGroup.Key.sex, store: AppGroup.defaults) var sex = Sex.unspecified
    @AppStorage(AppGroup.Key.minutesPerResist, store: AppGroup.defaults)
    var minutesPerResist = TimeSaved.defaultMinutesPerResist

    @State var birthDate = AppGroup.defaults.object(forKey: AppGroup.Key.birthDate) as? Date
    @State private var addedKinds: Set<String> = []

    var body: some View {
        Form {
            Section {
                WidgetPreview(apps: store.primaryApps, label: store.lists.first?.name ?? "Apps widget")
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            appWidgetsSection
            styleSection
            clockSection
            colorsSection
            lifeSection
            timeSavedSection
            WeatherSection()
            statusSection

            Section {
                NavigationLink("What each widget can show") { HelpView() }
            } footer: {
                Text("Long-press a widget › Edit Widget for its options.")
            }
        }
        .navigationTitle("Widgets")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
        .onChange(of: alignment) { reload() }
        .onChange(of: textSize) { reload() }
        .onChange(of: typeface) { reload() }
        .onChange(of: backgroundHex) { reload() }
        .onChange(of: textHex) { reload() }
        .onChange(of: sex) { reload() }
        .onChange(of: minutesPerResist) { reload() }
    }

    // MARK: Sections

    private var statusSection: some View {
        Section {
            ForEach(Self.kinds, id: \.kind) { item in
                HStack {
                    Label(item.name, systemImage: item.icon)
                    Spacer()
                    if addedKinds.contains(item.kind) {
                        Text("On Home Screen")
                            .font(.caption)
                            .foregroundStyle(.green)
                    } else {
                        Text("Not added")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            NavigationLink("How to add widgets") { WidgetsGuideView() }
        } header: {
            Text("Your widgets")
        } footer: {
            Text("iPhone doesn't let apps add widgets for you. Long-press the Home Screen › Edit › Add Widget › Ebb.")
        }
    }

    private var appWidgetsSection: some View {
        Section {
            ForEach(Array(store.lists.enumerated()), id: \.element.id) { index, list in
                let locked = store.isLocked(list)
                NavigationLink {
                    AppWidgetEditor(listID: list.id)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(list.name)
                            Text(summary(for: list))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if locked {
                            PlusBadge()
                        } else {
                            Text("\(list.appIDs.count)/\(AppWidgetList.capacity)")
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .disabled(locked)
            }

            if store.canAddList {
                Button {
                    store.addList()
                } label: {
                    Label("Add app widget", systemImage: "plus")
                }
            } else {
                NavigationLink { EbbPlusView() } label: {
                    HStack {
                        Label(store.isPlus ? "All \(store.maxLists) app widgets in use" : "\(EbbPlus.plusAppWidgets - EbbPlus.freeAppWidgets) more app widgets",
                              systemImage: store.isPlus ? "checkmark" : "lock")
                        Spacer()
                        if !store.isPlus { PlusBadge() }
                    }
                    .foregroundStyle(.secondary)
                }
                .disabled(store.isPlus)
            }
        } header: {
            Text("App widgets")
        } footer: {
            Text("Up to \(AppWidgetList.capacity) apps each. Pick one in Edit Widget › App Widget.")
        }
    }

    func summary(for list: AppWidgetList) -> String {
        let names = store.apps(in: list).map(\.name)
        return names.isEmpty ? "No apps yet" : names.joined(separator: ", ")
    }

    private var styleSection: some View {
        Section {
            Picker("Alignment", selection: $alignment) {
                ForEach(ListAlignment.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            Picker("Text size", selection: $textSize) {
                ForEach(ListTextSize.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            Picker("Typeface", selection: $typeface) {
                ForEach(Typeface.allCases) { Text($0.label).tag($0) }
            }
        } header: {
            Text("Style")
        } footer: {
            Text("Every widget uses this, unless you change one in Edit Widget.")
        }
    }

    // MARK: Helpers

    private static let kinds: [(kind: String, name: String, icon: String)] = [
        ("EbbLauncher.apps", "Apps", "list.bullet"),
        ("EbbClock", "Clock", "clock"),
        ("EbbYear", "Year", "calendar"),
        ("EbbLife", "Life", "hourglass"),
        ("EbbTimeSaved", "Time Saved", "leaf"),
        ("EbbTimeAndLife", "Time & Life (Plus)", "hourglass.and.lock"),
        ("EbbWeather", "Weather", "cloud.sun"),
        ("EbbHabits", "Habits", "checklist"),
        ("EbbTodo", "To-Do", "checkmark.circle"),
        ("EbbSpacer", "Spacer", "rectangle.dashed"),
        ("EbbOpen", "Open Ebb", "water.waves"),
    ]

    /// Birthdays from 110 years ago up to today.
    static var birthDateRange: ClosedRange<Date> {
        (Calendar.current.date(byAdding: .year, value: -110, to: .now) ?? .distantPast)...Date.now
    }

    func saveBirthDate(_ date: Date?) {
        // Store the start of the day, so the widget counts from the birthday itself.
        let day = date.map { Calendar.current.startOfDay(for: $0) }
        birthDate = day
        AppGroup.defaults.set(day, forKey: AppGroup.Key.birthDate)
        reload()
    }

    private func reload() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func refresh() async {
        let configurations = (try? await WidgetCenter.shared.currentConfigurations()) ?? []
        addedKinds = Set(configurations.map(\.kind))
    }
}
