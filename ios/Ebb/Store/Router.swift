//
//  Router.swift
//  Ebb
//

import Foundation
import ManagedSettings
import Observation
import UIKit

/// Sheets presented over the home screen.
enum HomeSheet: String, Identifiable, Codable {
    case settings, focus, insights
    var id: Self { self }
}

/// A blocked app the user wants to breathe through before using.
struct BreatherRequest: Identifiable {
    let id = UUID()
    let token: ApplicationToken
}

/// Screens pushed on the dashboard, restorable across launches.
enum DashboardRoute: String, Codable, Hashable {
    case widgets, apps, colors, wallpaper, help, habits, todos, settings

    /// The tab each screen lives in.
    var tab: AppTab {
        switch self {
        case .todos: .todos
        case .habits: .habits
        case .widgets, .apps, .colors, .wallpaper, .help: .home
        case .settings: .settings
        }
    }

    /// Screens that are a tab's first page, so opening them only switches tabs.
    var isTabRoot: Bool { self == .habits || self == .todos || self == .settings }
}

/// The bottom tab bar.
enum AppTab: String, Hashable {
    case habits, todos, focus, home, settings
}

@Observable
final class Router {
    var sheet: HomeSheet?
    var tab: AppTab = .habits
    /// Ebb was opened only to pass a widget tap on to another app: show a plain screen,
    /// not the tabs, so the stop in Ebb is as quiet as possible.
    var handingOff = false
    var breather: BreatherRequest?
    /// A dashboard page a deep link asked for; the dashboard opens it and clears this.
    var pendingRoute: DashboardRoute?
    /// Set by the To-Do widget's +, so the To-Do page starts with the keyboard up.
    var focusNewTodo = false
    /// A setup someone shared, waiting for the user to confirm importing it.
    var importedSetup: EbbSetup?
    /// The answer from Shortcuts after "Test it": true if the shortcut ran, false if not.
    var shortcutTest: Bool?

    /// Opens a screen: switches to its tab, and has that tab push it unless it's the tab itself.
    func open(_ route: DashboardRoute) {
        tab = route.tab
        pendingRoute = route.isTabRoot ? nil : route
    }

    /// Takes the pending screen if it belongs to `tab`, for that tab's navigation to push.
    func takePendingRoute(for tab: AppTab) -> DashboardRoute? {
        guard let route = pendingRoute, route.tab == tab, !route.isTabRoot else { return nil }
        pendingRoute = nil
        return route
    }

    /// Shows the breather if the block screen asked for one (via its notification).
    func checkForPendingBreather() {
        guard breather == nil, let token = ShieldController.pendingUnlock else { return }
        ShieldController.pendingUnlock = nil
        guard sheet != nil else {
            breather = BreatherRequest(token: token)
            return
        }
        sheet = nil
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            breather = BreatherRequest(token: token)
        }
    }

    func handle(_ link: DeepLink, store: LauncherStore) {
        switch link {
        case .home:
            // Opening Ebb from a widget picks up where you left off.
            break
        case .focus:
            sheet = nil
            tab = .focus
        case .launch(let id):
            // Widget taps come through Ebb so the app always opens (and mindful pauses
            // and Insights see every launch). Wait a moment for Ebb to finish
            // activating; iOS won't open another app before then.
            let isMindful = store.target(id: id)?.isMindful ?? false
            if isMindful { sheet = nil } else { handingOff = true }
            Task { @MainActor in
                if isMindful {
                    // Let any open sheet finish closing before the pause covers the screen.
                    try? await Task.sleep(for: .milliseconds(400))
                } else {
                    await Self.untilActive()
                }
                store.requestLaunch(id: id, retryIfRefused: true)
                // If the app didn't open (iOS refused, or it isn't installed), show Ebb again.
                try? await Task.sleep(for: .seconds(1.5))
                handingOff = false
            }
        case .addTodo:
            sheet = nil
            focusNewTodo = true
            open(.todos)
        case .weather:
            // The Weather widget opens Apple Weather, through Ebb like app launches.
            Task { @MainActor in
                await Self.untilActive()
                if let url = URL(string: "weather://") { await UIApplication.shared.open(url) }
            }
        case .shortcutTested(let worked):
            shortcutTest = worked
        }
    }

    /// Waits until Ebb is the active app, which iOS requires before it opens another app.
    /// Gives up after a second, so a launch never hangs.
    @MainActor
    static func untilActive() async {
        if UIApplication.shared.applicationState == .active { return }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { @MainActor in
                for await _ in NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification) {
                    return
                }
            }
            group.addTask { try? await Task.sleep(for: .seconds(1)) }
            await group.next()
            group.cancelAll()
        }
    }
}
