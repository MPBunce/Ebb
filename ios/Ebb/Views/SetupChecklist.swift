//
//  SetupChecklist.swift
//  Ebb
//

import SwiftUI
import WidgetKit

struct SetupStep: Identifiable {
    enum ID { case apps, colors, wallpaper, widgets, screenTime }

    let id: ID
    let title: String
    let detail: String
    let isDone: Bool
    var isOptional = false
}

/// What's left to set up, shared by Help & Setup and the main screen's progress row.
struct SetupChecklist {
    let steps: [SetupStep]

    init(store: LauncherStore, focus: FocusManager, backgroundHex: String?, wallpaperSet: Bool, widgetsAdded: Bool) {
        steps = [
            SetupStep(
                id: .apps, title: "Choose your apps",
                detail: store.widgetAppIDs.isEmpty
                    ? "Pick the few apps you want on your Home Screen."
                    : "\(store.widgetAppIDs.count) on your app widgets, \(store.targets.count) in total.",
                isDone: !store.widgetAppIDs.isEmpty
            ),
            SetupStep(
                id: .colors, title: "Pick your colors",
                detail: "One color for Ebb, your widgets, and your wallpaper.",
                isDone: backgroundHex != nil
            ),
            SetupStep(
                id: .wallpaper, title: "Set a matching wallpaper",
                detail: "So your widgets blend in and only app names show.",
                isDone: wallpaperSet
            ),
            SetupStep(
                id: .widgets, title: "Add the Apps widget",
                detail: widgetsAdded ? "Ebb's widget is on your Home Screen." : "Put your apps on your Home Screen as plain text.",
                isDone: widgetsAdded
            ),
            SetupStep(
                id: .screenTime, title: "Turn on blocking",
                detail: "Lets Ebb block apps during work time and focus.",
                isDone: focus.isAuthorized, isOptional: true
            ),
        ]
    }

    var requiredDone: Int { steps.filter { !$0.isOptional && $0.isDone }.count }
    var requiredTotal: Int { steps.filter { !$0.isOptional }.count }
    var isSetUp: Bool { requiredDone == requiredTotal }

    static func isAppsWidgetAdded() async -> Bool {
        let configurations = (try? await WidgetCenter.shared.currentConfigurations()) ?? []
        return configurations.contains { $0.kind == "EbbLauncher.apps" }
    }
}

struct SetupStepRow: View {
    let number: Int
    let step: SetupStep
    var showsChevron = false

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                if step.isDone {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                } else {
                    Text("\(number)")
                        .font(.callout.weight(.medium))
                        .frame(width: 26, height: 26)
                        .background(Circle().strokeBorder(.secondary.opacity(0.5)))
                }
            }
            .frame(width: 30)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(step.title)
                        .foregroundStyle(step.isDone ? .secondary : .primary)
                    if step.isOptional {
                        Text("Optional")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(.quaternary))
                    }
                }
                Text(step.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityValue(step.isDone ? "Done" : "Not done")
    }
}

struct WallpaperStepView: View {
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults) private var backgroundHex = Appearance.defaultBackground
    @AppStorage(AppGroup.Key.wallpaperSet, store: AppGroup.defaults) private var wallpaperSet = false

    var body: some View {
        Form {
            ExplainerHeader(icon: "photo.on.rectangle", text: "iPhone doesn't let apps change your wallpaper, so Ebb saves one in your color to Photos and you set it from there. With matching colors, your widgets' edges disappear.")
            Section {
                WallpaperSaveFlow(background: HexColor(hex: backgroundHex) ?? HexColor(red: 0, green: 0, blue: 0))
            }
            Section {
                SeamlessTips()
                    .padding(.vertical, 4)
            }
            Section {
                Toggle("I've set it as my wallpaper", isOn: $wallpaperSet)
            } footer: {
                Text("Ebb can't see your wallpaper, so tick this once it's set.")
            }
        }
        .navigationTitle("Wallpaper")
        .navigationBarTitleDisplayMode(.inline)
    }
}
