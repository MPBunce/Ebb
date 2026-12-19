//
//  CatalogApp.swift
//  Ebb
//

import Foundation

struct CatalogApp: Hashable, Identifiable {
    enum Category: String, CaseIterable {
        case essentials = "Essentials"
        case communication = "Communication"
        case productivity = "Productivity"
        case media = "Media"
        case travel = "Travel"
        case social = "Social"
    }

    var name: String
    /// The app's launch link, or nil for apps iOS gives no link (Camera, Clock…), which
    /// open through an "Open App" Shortcut instead.
    var scheme: String?
    var category: Category

    var id: String { name }

    var bundleID: String? { AppCatalog.bundleID(forName: name) }

    /// Opens through a Shortcut the user makes once, because the app has no launch link.
    var needsShortcut: Bool { scheme == nil }

    /// Social and endless-feed apps get a mindful pause by default.
    var suggestsPause: Bool { category == .social }

    /// The name Ebb suggests for this app's "Open App" shortcut.
    var shortcutName: String { "Open \(name)" }

    func makeTarget() -> LaunchTarget {
        let method: LaunchTarget.Method = scheme.map { .urlScheme($0) } ?? .shortcut(shortcutName)
        return LaunchTarget(name: name, method: method, isMindful: suggestsPause, bundleID: bundleID)
    }
}
