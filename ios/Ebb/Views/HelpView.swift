//
//  HelpView.swift
//  Ebb
//
//  Help & Setup: the setup checklist, guides, and answers to common questions, in one place.
//

import SwiftUI
import WidgetKit

struct HelpView: View {
    @Environment(LauncherStore.self) private var store
    @Environment(FocusManager.self) private var focus
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults) private var backgroundHex: String?
    @AppStorage(AppGroup.Key.wallpaperSet, store: AppGroup.defaults) private var wallpaperSet = false

    @State private var widgetsAdded = false
    @State private var showWalkthrough = false
    @State private var query = ""

    private var checklist: SetupChecklist {
        SetupChecklist(store: store, focus: focus, backgroundHex: backgroundHex,
                       wallpaperSet: wallpaperSet, widgetsAdded: widgetsAdded)
    }

    private var questions: [CommonQuestion] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return CommonQuestion.all }
        return CommonQuestion.all.filter {
            $0.question.localizedCaseInsensitiveContains(trimmed) || $0.answer.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        List {
            if query.isEmpty {
                checklistSection
                guidesSection
            }

            Section {
                ForEach(questions) { item in
                    DisclosureGroup {
                        Text(.init(item.answer))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 4)
                    } label: {
                        Label(item.question, systemImage: item.icon)
                    }
                }
                if questions.isEmpty {
                    Text("No questions match \u{201C}\(query)\u{201D}.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Common questions")
            }
        }
        .navigationTitle("Help & Setup")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Search questions")
        .task { widgetsAdded = await SetupChecklist.isAppsWidgetAdded() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { widgetsAdded = await SetupChecklist.isAppsWidgetAdded() } }
        }
        .fullScreenCover(isPresented: $showWalkthrough) {
            OnboardingView(isReplay: true)
                .ebbColorScheme()
        }
    }

    private var checklistSection: some View {
        let checklist = checklist
        return Section {
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: Double(checklist.requiredDone), total: Double(checklist.requiredTotal))
                    .tint(.green)
                Text(checklist.isSetUp ? "All set" : "\(checklist.requiredDone) of \(checklist.requiredTotal) done")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)

            ForEach(Array(checklist.steps.enumerated()), id: \.element.id) { index, step in
                switch step.id {
                case .screenTime:
                    Button { router.sheet = .focus } label: {
                        SetupStepRow(number: index + 1, step: step, showsChevron: true)
                    }
                default:
                    NavigationLink {
                        destination(for: step.id)
                    } label: {
                        SetupStepRow(number: index + 1, step: step)
                    }
                }
            }
        } header: {
            Text("Setup checklist")
        } footer: {
            Text("iPhone doesn't let apps replace the Home Screen, so Ebb builds yours from widgets on a matching wallpaper.")
        }
    }

    private var guidesSection: some View {
        Section {
            Button { showWalkthrough = true } label: {
                SettingsRow(icon: "sparkles", tint: .indigo, title: "Walkthrough",
                            subtitle: "Step-by-step setup with explanations", showsChevron: true)
            }
            NavigationLink { SetupGuideView() } label: {
                SettingsRow(icon: "iphone", tint: .gray, title: "Home Screen setup",
                            subtitle: "Wallpaper and widget steps for reference")
            }
            NavigationLink { WidgetsGuideView() } label: {
                SettingsRow(icon: "square.grid.2x2.fill", tint: .blue, title: "Adding widgets",
                            subtitle: "Put Ebb's widgets on your Home Screen and Lock Screen")
            }
        } header: {
            Text("Guides")
        }
    }

    @ViewBuilder
    private func destination(for step: SetupStep.ID) -> some View {
        switch step {
        case .apps, .widgets, .screenTime: WidgetsView()
        case .colors: AppearanceView()
        case .wallpaper: WallpaperStepView()
        }
    }
}

// MARK: - Setup checklist

// MARK: - Common questions
