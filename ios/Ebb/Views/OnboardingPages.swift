//
//  OnboardingPages.swift
//  Ebb
//

import SwiftUI

struct WelcomePage: View {
    var body: some View {
        WalkthroughPage(
            symbol: "water.waves",
            title: "Welcome to Ebb",
            message: "A quieter iPhone. Just the apps you need as plain text, a breath before the ones that pull you in, and nothing else competing for your attention."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Label("Plain-text widgets that open your apps", systemImage: "textformat")
                Label("A wallpaper that makes widgets disappear", systemImage: "rectangle.on.rectangle")
                Label("A mindful pause before distracting apps", systemImage: "hourglass")
                Label("Focus schedules that block the apps you choose", systemImage: "moon")
                Label("Weather, plus habits and a to-do list with Ebb Plus", systemImage: "checklist")
            }
            .font(.callout)
            Text("Setup takes about two minutes.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
        }
    }
}

struct HowItWorksPage: View {
    var body: some View {
        WalkthroughPage(
            symbol: "iphone",
            title: "How Ebb works",
            message: "Apple doesn't let apps replace the iPhone Home Screen. Instead, Ebb gives you widgets that show your apps as text and open them with a tap, right from your real Home Screen."
        ) {
            HStack(alignment: .top, spacing: 16) {
                PhoneMock()
                VStack(alignment: .leading, spacing: 12) {
                    Text("Widgets can't be see-through, so Ebb colors them to match your wallpaper exactly. The edges vanish and only the app names show.")
                    Text("This app is where you set it all up: your apps, colors, widgets, and focus.")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
    }
}

/// A tiny illustration of an Ebb home screen in the current colors.
private struct PhoneMock: View {
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults)
    private var backgroundHex = Appearance.defaultBackground
    @AppStorage(AppGroup.Key.textHex, store: AppGroup.defaults)
    private var textHex = Appearance.defaultText

    var body: some View {
        WallpaperCard(
            title: "",
            background: HexColor(hex: backgroundHex) ?? HexColor(red: 0, green: 0, blue: 0),
            text: HexColor(hex: textHex) ?? HexColor(red: 1, green: 1, blue: 1),
            isSelected: false
        ) {}
        .frame(width: 110)
        .allowsHitTesting(false)
    }
}

struct AppsPage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Choose your apps")
                    .font(.largeTitle.weight(.light))
                Text("Tap to add or remove. We've started you with a few essentials, and you can search for any app.")
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            AppPicker(addsImmediately: true)
        }
    }
}

struct LookPage: View {
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults)
    private var backgroundHex = Appearance.defaultBackground
    @AppStorage(AppGroup.Key.textHex, store: AppGroup.defaults)
    private var textHex = Appearance.defaultText

    var body: some View {
        WalkthroughPage(
            symbol: "paintpalette",
            title: "Pick your colors",
            message: "This color is used by the Ebb app, every widget, and your wallpaper. Midnight and Paper are the two built-in wallpapers. You can choose any color later in Settings."
        ) {
            HStack(spacing: 16) {
                ForEach(Appearance.wallpaperPresets) { preset in
                    WallpaperCard(
                        title: preset.name,
                        background: HexColor(hex: preset.background)!,
                        text: HexColor(hex: preset.text)!,
                        isSelected: backgroundHex == preset.background
                    ) {
                        backgroundHex = preset.background
                        textHex = preset.text
                    }
                }
            }
            Note(text: "Dark wallpapers are easiest on the eyes and battery. Paper feels like a page of a book.")
        }
    }
}

struct WallpaperPage: View {
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults)
    private var backgroundHex = Appearance.defaultBackground

    var body: some View {
        WalkthroughPage(
            symbol: "photo.on.rectangle",
            title: "Set your wallpaper",
            message: "iPhone doesn't let apps change your wallpaper, so Ebb saves a matching one to Photos and shows you how to set it. It takes about 20 seconds."
        ) {
            WallpaperSaveFlow(background: HexColor(hex: backgroundHex) ?? HexColor(red: 0, green: 0, blue: 0))
            Note(text: "If the wallpaper editor offers Depth or a zoom, turn them off so the color matches the widgets exactly.")
        }
    }
}

struct WidgetsPage: View {
    var body: some View {
        WalkthroughPage(
            symbol: "square.grid.2x2",
            title: "Add Ebb widgets",
            message: "Widgets open your apps directly, with no stop in Ebb in between. Apps with a mindful pause are the exception: they go through Ebb so you get a moment to think."
        ) {
            VStack(alignment: .leading, spacing: 18) {
                StepRow(number: 1, title: "Clear a page",
                        detail: "Long-press the Home Screen, tap the page dots at the bottom, and keep only one page checked. Your apps stay safe in the App Library.")
                StepRow(number: 2, title: "Add the Apps widget",
                        detail: "Tap Edit › Add Widget, search for Ebb, and add the medium or large Apps widget. It shows your first app widget.")
                StepRow(number: 3, title: "Pick apps per widget",
                        detail: "Long-press a widget › Edit Widget to choose its apps, alignment, text size, and clock. Stack two medium widgets for more room.")
                StepRow(number: 4, title: "Add a few extras",
                        detail: "Clock, Year, Life, and Time Saved come in every size, and a Spacer leaves calm, empty room between them.")
                StepRow(number: 5, title: "Empty the Dock",
                        detail: "Drag apps out of the Dock, or keep only Ebb there.")
            }
            Note(text: "Tip: in Home Screen edit mode, tap Edit › Customize › Large to hide app labels, or choose Dark for darker icons.")
        }
    }
}

struct PausePage: View {
    @Environment(LauncherStore.self) private var store

    var body: some View {
        WalkthroughPage(
            symbol: "hourglass",
            title: "A breath before scrolling",
            message: "Apps with a mindful pause show a short breathing countdown and ask what you're opening them for. Backing out counts as time saved in Insights."
        ) {
            if store.targets.isEmpty {
                Text("Add apps first, then choose which ones get a pause.")
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(store.library(matching: "")) { target in
                        Toggle(target.name, isOn: Binding(
                            get: { target.isMindful },
                            set: { newValue in
                                var updated = target
                                updated.isMindful = newValue
                                store.update(updated)
                            }
                        ))
                        .padding(.vertical, 8)
                        Divider()
                    }
                }
            }
            Note(text: "Social apps are turned on for you. You can change this anytime in Apps.")
        }
    }
}

struct FocusPage: View {
    @Environment(FocusManager.self) private var focus

    var body: some View {
        WalkthroughPage(
            symbol: "moon",
            title: "Block when it matters",
            message: "Ebb can use Screen Time to block apps during focus sessions, overnight, or after a daily limit. Apple keeps your choices private: Ebb never sees which apps you pick."
        ) {
            if focus.isAuthorized {
                Label("Screen Time is on. Set up blocking in the Focus tab.", systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
            } else {
                Button {
                    Task { await focus.requestAuthorization() }
                } label: {
                    // App Review: the button before the system prompt must say Continue, not Allow.
                    Text("Continue")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                if let error = focus.errorMessage {
                    Text(error).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Note(text: "This step is optional. You can skip it and turn it on later in the Focus tab.")
        }
    }
}

struct DonePage: View {
    var body: some View {
        WalkthroughPage(
            symbol: "checkmark.circle",
            title: "You're set",
            message: "From here on, your Home Screen widgets are how you use Ebb. This app is where you set them up and check in."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Label("Help & Setup on Ebb's main screen tracks anything left to set up.", systemImage: "checklist")
                Label("Change apps, colors, and widget style anytime.", systemImage: "slider.horizontal.3")
                Label("Focus is where you schedule blocking.", systemImage: "moon")
                Label("Replay this walkthrough from Help & Setup.", systemImage: "arrow.counterclockwise")
            }
            .font(.callout)
        }
    }
}
