//
//  MainTabView.swift
//  Ebb
//
//  The bottom tab bar: Today, Habits, Focus, Home Screen, and Settings. Things that can
//  appear over any tab (a mindful pause, the breather, an imported setup) live here.
//

import SwiftUI

struct MainTabView: View {
    @Environment(LauncherStore.self) private var store
    @Environment(Router.self) private var router
    @SceneStorage("selectedTab") private var savedTab = AppTab.today.rawValue

    var body: some View {
        @Bindable var router = router
        @Bindable var store = store

        TabView(selection: $router.tab) {
            Tab("Today", systemImage: "sun.max", value: AppTab.today) {
                DashboardView()
            }
            Tab("Habits", systemImage: "checklist", value: AppTab.habits) {
                NavigationStack { HabitsView() }
            }
            Tab("Focus", systemImage: "moon", value: AppTab.focus) {
                FocusView(isTab: true)
            }
            Tab("Home Screen", systemImage: "square.grid.2x2", value: AppTab.home) {
                HomeScreenTab()
            }
            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
                SettingsTab()
            }
        }
        .onAppear {
            if let tab = AppTab(rawValue: savedTab), router.pendingRoute == nil { router.tab = tab }
        }
        .onChange(of: router.tab) { _, tab in savedTab = tab.rawValue }
        // Older links and buttons ask for Focus or Settings as a sheet; they're tabs now.
        .onChange(of: router.sheet) { _, sheet in
            switch sheet {
            case .focus: router.sheet = nil; router.tab = .focus
            case .settings: router.sheet = nil; router.tab = .settings
            default: break
            }
        }
        .sheet(item: $router.importedSetup) { setup in
            SetupImportView(setup: setup)
                .ebbColorScheme()
        }
        .sheet(item: $router.sheet) { sheet in
            Group {
                switch sheet {
                case .insights: InsightsView()
                case .focus, .settings: EmptyView()
                }
            }
            .ebbColorScheme()
        }
        .fullScreenCover(item: $router.breather) { request in
            UnlockBreatherView(token: request.token)
                .ebbColorScheme()
        }
        .fullScreenCover(item: $store.pendingPause) { target in
            MindfulPauseView(target: target)
                .ebbColorScheme()
        }
        .alert(
            "Couldn't open \(store.failedLaunch?.name ?? "app")",
            isPresented: Binding(
                get: { store.failedLaunch != nil },
                set: { if !$0 { store.failedLaunch = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("It may not be installed, or its link may have changed. Edit it in Apps and try a Shortcut instead. Shortcuts can open any app.")
        }
    }
}

/// Any screen a route names.
struct RouteDestination: View {
    let route: DashboardRoute

    var body: some View {
        switch route {
        case .widgets: WidgetsView()
        case .apps: ManageAppsView()
        case .colors: AppearanceView()
        case .wallpaper: WallpaperStepView()
        case .help: HelpView()
        case .habits: HabitsView()
        case .todos: TodoListView()
        case .settings: SettingsView()
        }
    }
}

/// Everything for the Home Screen in one place: setup, widgets, apps, and colors.
struct HomeScreenTab: View {
    @Environment(LauncherStore.self) private var store
    @Environment(FocusManager.self) private var focus
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults) private var backgroundHex: String?
    @AppStorage(AppGroup.Key.wallpaperSet, store: AppGroup.defaults) private var wallpaperSet = false
    @State private var widgetsAdded = false
    @State private var path: [DashboardRoute] = []

    private var checklist: SetupChecklist {
        SetupChecklist(store: store, focus: focus, backgroundHex: backgroundHex,
                       wallpaperSet: wallpaperSet, widgetsAdded: widgetsAdded)
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    NavigationLink(value: DashboardRoute.help) {
                        SettingsRow(icon: "checklist", tint: .green,
                                    title: checklist.isSetUp ? "Help & guides" : "Set up your Home Screen",
                                    subtitle: checklist.isSetUp
                                        ? "Setup checklist, guides, and common questions"
                                        : "\(checklist.requiredDone) of \(checklist.requiredTotal) done")
                    }
                }
                Section {
                    NavigationLink(value: DashboardRoute.widgets) {
                        SettingsRow(icon: "square.grid.2x2.fill", tint: .indigo, title: "Widgets",
                                    subtitle: "Apps, Habits, To-Do, Life, Time Saved, and style")
                    }
                    NavigationLink(value: DashboardRoute.apps) {
                        SettingsRow(icon: "square.stack", tint: .blue, title: "Apps",
                                    subtitle: "\(store.targets.count) added · links, Shortcuts, mindful pauses")
                    }
                    NavigationLink(value: DashboardRoute.colors) {
                        SettingsRow(icon: "paintpalette", tint: .orange, title: "Colors & wallpaper",
                                    subtitle: "One color for Ebb, widgets, and wallpaper")
                    }
                }
                Section {
                    SetupShareRows()
                }
            }
            .navigationTitle("Home Screen")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: DashboardRoute.self) { RouteDestination(route: $0) }
        }
        .task { widgetsAdded = await SetupChecklist.isAppsWidgetAdded() }
        .onAppear(perform: openPending)
        .onChange(of: router.pendingRoute) { openPending() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { widgetsAdded = await SetupChecklist.isAppsWidgetAdded() } }
        }
    }

    private func openPending() {
        if let route = router.takePendingRoute(for: .home) { path = [route] }
    }
}

/// Settings as a tab, with its own navigation.
struct SettingsTab: View {
    var body: some View {
        NavigationStack { SettingsView() }
    }
}
