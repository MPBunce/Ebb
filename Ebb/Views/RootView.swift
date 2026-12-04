//
//  RootView.swift
//  Ebb
//

import SwiftUI

struct RootView: View {
    @Environment(FocusManager.self) private var focus
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(PrefKey.hasOnboarded) private var hasOnboarded = false
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults)
    private var backgroundHex = Appearance.defaultBackground

    var body: some View {
        Group {
            if hasOnboarded {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        .ebbColorScheme()
        .tint(.primary)
        // Switches use their own color, so "on" is visible in every theme.
        .toggleStyle(SwitchToggleStyle(tint: .indigo))
        // Opened just to pass a widget tap on: a plain screen in your background color,
        // so there's nothing to see before the other app appears.
        .overlay {
            if router.handingOff {
                (HexColor(hex: backgroundHex)?.color ?? .black)
                    .ignoresSafeArea()
                    .transition(.identity)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                focus.refresh()
                router.checkForPendingBreather()
            } else if phase == .background {
                // Gone to the other app; Ebb is normal again next time it's opened.
                router.handingOff = false
            }
        }
    }
}

/// Light or dark system chrome to match the user's background color, so text stays readable.
/// Applied to presented sheets too, which don't pick up changes from the window while open.
private struct EbbColorScheme: ViewModifier {
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults)
    private var backgroundHex = Appearance.defaultBackground

    func body(content: Content) -> some View {
        content.preferredColorScheme((HexColor(hex: backgroundHex)?.isDark ?? true) ? .dark : .light)
    }
}

extension View {
    func ebbColorScheme() -> some View { modifier(EbbColorScheme()) }
}
