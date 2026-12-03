//
//  AppGroup.swift
//  Shared between Ebb and its extensions.
//

import Foundation

/// Identifiers and storage shared by the app, the widget, and the Screen Time extensions.
nonisolated enum AppGroup {
    static let identifier = "group.mpbunce.Ebb"

    /// Shared defaults. Falls back to `.standard` when the app group is unavailable
    /// (e.g. unsigned simulator builds) so the app still works on its own.
    static var defaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }

    /// Directory for shared JSON files.
    static var containerURL: URL {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) {
            return url
        }
        return URL.applicationSupportDirectory
    }

    enum Key {
        static let widgetApps = "widgetApps"
        static let backgroundHex = "backgroundHex"
        static let textHex = "textHex"
        static let shieldTitle = "shieldTitle"
        static let shieldSubtitle = "shieldSubtitle"
        static let birthDate = "birthDate"
        static let sex = "sex"
        static let installDate = "installDate"
        static let lifetimeResisted = "lifetimeResisted"
        static let lifetimeFocusMinutes = "lifetimeFocusMinutes"
        static let minutesPerResist = "minutesPerResist"
        static let listAlignment = "listAlignment"
        static let listTextSize = "listTextSize"
        static let typeface = "typeface"
        static let wallpaperSaved = "wallpaperSaved"
        static let wallpaperSet = "wallpaperSet"
    }
}

/// A copy of each app the user added, written by Ebb and read by the widgets.
nonisolated struct WidgetApp: Codable, Hashable, Identifiable {
    var id: UUID
    var name: String
    /// Where the app opens: its URL scheme, Shortcut, or website.
    var url: URL?
    var isMindful: Bool

    /// The link a widget tap can open straight away, skipping Ebb. iOS only opens Apple's
    /// own apps and websites straight from a widget; links to other apps (googlechrome://)
    /// do nothing there, so those go through Ebb, as do mindful apps (for the pause) and
    /// Shortcuts.
    var directURL: URL? {
        guard !isMindful, let url, let scheme = url.scheme?.lowercased(),
              Self.directSchemes.contains(scheme) else { return nil }
        return url
    }

    /// Apple apps' links and web links, which a widget can open itself.
    static let directSchemes: Set<String> = [
        "http", "https",
        "mobilephone", "tel", "facetime", "facetime-audio", "sms", "message", "mailto",
        "calshow", "maps", "music", "mobilenotes", "photos-redirect", "x-web-search", "shoebox",
        "fitnessapp", "x-apple-reminderkit", "x-apple-health", "podcasts", "videos", "ibooks",
        "itms-apps", "applenews", "weather", "findmy", "freeform", "stocks", "voicememos",
        "clock-alarm", "clock-timer", "clock-stopwatch", "clock-worldclock", "app-settings", "prefs",
    ]

    static func loadAll() -> [WidgetApp] {
        guard let data = AppGroup.defaults.data(forKey: AppGroup.Key.widgetApps) else { return [] }
        return (try? JSONDecoder().decode([WidgetApp].self, from: data)) ?? []
    }

    static func save(_ apps: [WidgetApp]) {
        guard let data = try? JSONEncoder().encode(apps) else { return }
        AppGroup.defaults.set(data, forKey: AppGroup.Key.widgetApps)
    }
}

/// Deep links into Ebb (`ebb://home`, `ebb://launch/<id>`, `ebb://focus`).
nonisolated enum DeepLink: Equatable {
    case home
    case launch(UUID)
    case focus
    /// Opens Apple Weather from the Weather widget.
    case weather
    /// Opens the To-Do page ready to type a new item (the To-Do widget's +).
    case addTodo
    /// Shortcuts reporting back after "Test it": `ebb://shortcut-ok` or `ebb://shortcut-failed`.
    case shortcutTested(Bool)

    static let scheme = "ebb"

    var url: URL {
        switch self {
        case .home: URL(string: "ebb://home")!
        case .launch(let id): URL(string: "ebb://launch/\(id.uuidString)")!
        case .focus: URL(string: "ebb://focus")!
        case .weather: URL(string: "ebb://weather")!
        case .addTodo: URL(string: "ebb://todo/new")!
        case .shortcutTested(let worked): URL(string: worked ? "ebb://shortcut-ok" : "ebb://shortcut-failed")!
        }
    }

    init?(url: URL) {
        guard url.scheme == Self.scheme else { return nil }
        switch url.host() {
        case "home":
            self = .home
        case "focus":
            self = .focus
        case "weather":
            self = .weather
        case "todo":
            self = .addTodo
        case "shortcut-ok":
            self = .shortcutTested(true)
        case "shortcut-failed":
            self = .shortcutTested(false)
        case "launch":
            guard let raw = url.pathComponents.dropFirst().first, let id = UUID(uuidString: raw) else { return nil }
            self = .launch(id)
        default:
            return nil
        }
    }
}

/// The notification the block screen sends to start a breather in Ebb.
nonisolated enum BreatherNotification {
    static let kind = "ebb.breather"
    static let kindKey = "kind"
}
