//
//  OnboardingView.swift
//  Ebb
//
//  A guided walkthrough that explains how Ebb works on iPhone and sets it up step by
//  step: apps, colors, wallpaper, widgets, mindful pause, and focus. Replayable from Settings.
//

import SwiftUI

struct OnboardingView: View {
    @Environment(LauncherStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PrefKey.hasOnboarded) private var hasOnboarded = false

    /// True when replayed from Settings, which shows a close button and skips seeding apps.
    var isReplay = false

    @State private var step = Step.welcome

    enum Step: Int, CaseIterable {
        case welcome, howItWorks, apps, look, wallpaper, widgets, pause, focus, done
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            TabView(selection: $step) {
                ForEach(Step.allCases, id: \.self) { step in
                    page(for: step)
                        .tag(step)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: step)

            footer
        }
        .background(Color(.systemBackground))
        .onAppear {
            if !isReplay { seedStarterApps() }
        }
    }

    // MARK: Chrome

    private var header: some View {
        HStack {
            ProgressView(value: Double(step.rawValue), total: Double(Step.allCases.count - 1))
                .tint(.primary)
                .frame(maxWidth: 160)
            Spacer()
            if step != .done {
                Button(isReplay ? "Close" : "Skip") { finish() }
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if step != .welcome {
                Button {
                    move(-1)
                } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 22, height: 22)
                        .padding(14)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Back")
            }
            Button {
                step == .done ? finish() : move(1)
            } label: {
                Text(primaryTitle)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.primary)
            .foregroundStyle(Color(.systemBackground))
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }

    private var primaryTitle: String {
        switch step {
        case .welcome: "Get started"
        case .apps: "Continue with \(store.targets.count) apps"
        case .done: "Go to Ebb"
        default: "Next"
        }
    }

    private func move(_ delta: Int) {
        if let next = Step(rawValue: step.rawValue + delta) { step = next }
    }

    private func finish() {
        hasOnboarded = true
        // New installs don't need to hear what changed.
        UserDefaults.standard.set(WhatsNew.version, forKey: PrefKey.whatsNewSeen)
        if isReplay { dismiss() }
    }

    private func seedStarterApps() {
        guard store.targets.isEmpty else { return }
        for app in AppCatalog.apps where AppCatalog.starterNames.contains(app.name) {
            let target = store.add(app.makeTarget())
            store.addToFirstOpenList(target.id)
        }
    }

    // MARK: Pages

    @ViewBuilder
    private func page(for step: Step) -> some View {
        switch step {
        case .welcome: WelcomePage()
        case .howItWorks: HowItWorksPage()
        case .apps: AppsPage()
        case .look: LookPage()
        case .wallpaper: WallpaperPage()
        case .widgets: WidgetsPage()
        case .pause: PausePage()
        case .focus: FocusPage()
        case .done: DonePage()
        }
    }
}

// MARK: - Page building blocks

/// Title, explanation, and optional content for one walkthrough page.
struct WalkthroughPage<Content: View>: View {
    let symbol: String
    let title: String
    let message: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: symbol)
                    .font(.system(size: 34, weight: .thin))
                    .padding(.top, 28)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.largeTitle.weight(.light))
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                content
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

extension WalkthroughPage where Content == EmptyView {
    init(symbol: String, title: String, message: String) {
        self.init(symbol: symbol, title: title, message: message) { EmptyView() }
    }
}

/// A numbered instruction.
struct StepRow: View {
    let number: Int
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text("\(number)")
                .font(.callout.weight(.medium))
                .monospacedDigit()
                .frame(width: 26, height: 26)
                .background(Circle().fill(.quaternary))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A short "why" callout.
struct Note: View {
    let text: String
    var body: some View {
        Label {
            Text(text).font(.footnote).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "info.circle")
        }
        .foregroundStyle(.secondary)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(.quaternary.opacity(0.5)))
    }
}

// MARK: - Pages

/// The widget setup steps on their own, for Settings.
struct SetupGuideView: View {
    var body: some View {
        List {
            Section {
                Text("Apple doesn't let apps replace the Home Screen, so Ebb uses widgets in the same color as your wallpaper. Here's the full setup.")
                    .foregroundStyle(.secondary)
            }
            Section("Wallpaper") {
                StepRow(number: 1, title: "Save a wallpaper", detail: "Settings › Colors & wallpaper › Save wallpaper to Photos.")
                StepRow(number: 2, title: "Set it", detail: "In Photos, open the wallpaper and tap Share › Use as Wallpaper › Add › Set as Wallpaper Pair.")
                SeamlessTips()
                    .padding(.vertical, 4)
            }
            Section("Widgets") {
                StepRow(number: 3, title: "Clear a page", detail: "Long-press the Home Screen, tap the page dots, and keep one page checked.")
                StepRow(number: 4, title: "Add the Apps widget", detail: "Edit › Add Widget › Ebb › Apps (large).")
                StepRow(number: 5, title: "Configure it", detail: "Long-press › Edit Widget to choose apps, alignment, text size, and clock.")
                StepRow(number: 6, title: "Add extras", detail: "Clock, Year, Life, and Time Saved widgets, plus Open Ebb on the Lock Screen.")
            }
            Section("Optional") {
                StepRow(number: 7, title: "Grayscale", detail: "Settings › Accessibility › Display & Text Size › Color Filters › Grayscale.")
                StepRow(number: 8, title: "Empty the Dock", detail: "Drag apps out, or keep only Ebb.")
            }
        }
        .navigationTitle("Home Screen setup")
        .navigationBarTitleDisplayMode(.inline)
    }
}
