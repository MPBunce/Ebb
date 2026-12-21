//
//  AppCatalog.swift
//  Ebb
//
//  Well-known URL schemes for common apps. Schemes are maintained by each app's developer
//  and occasionally change; anything missing or broken can be added with a Shortcut instead.
//

import Foundation

enum AppCatalog {
    static let apps: [CatalogApp] = [
        // Essentials (built-in)
        .init(name: "Phone", scheme: "mobilephone://", category: .essentials),
        .init(name: "Messages", scheme: "sms://", category: .essentials),
        .init(name: "Safari", scheme: "x-web-search://", category: .essentials),
        .init(name: "Mail", scheme: "message://", category: .essentials),
        .init(name: "Calendar", scheme: "calshow://", category: .essentials),
        .init(name: "Photos", scheme: "photos-redirect://", category: .essentials),
        .init(name: "Maps", scheme: "maps://", category: .essentials),
        .init(name: "Music", scheme: "music://", category: .essentials),
        .init(name: "Notes", scheme: "mobilenotes://", category: .essentials),
        .init(name: "Reminders", scheme: "x-apple-reminderkit://", category: .essentials),
        .init(name: "Weather", scheme: "weather://", category: .essentials),
        .init(name: "Wallet", scheme: "shoebox://", category: .essentials),
        .init(name: "Files", scheme: "shareddocuments://", category: .essentials),
        .init(name: "Health", scheme: "x-apple-health://", category: .essentials),
        .init(name: "Podcasts", scheme: "podcasts://", category: .essentials),
        .init(name: "Books", scheme: "ibooks://", category: .essentials),
        .init(name: "App Store", scheme: "itms-apps://", category: .essentials),
        .init(name: "Shortcuts", scheme: "shortcuts://", category: .essentials),
        .init(name: "Find My", scheme: "findmy://", category: .essentials),
        .init(name: "News", scheme: "applenews://", category: .essentials),
        .init(name: "Stocks", scheme: "stocks://", category: .essentials),
        .init(name: "Voice Memos", scheme: "voicememos://", category: .essentials),
        .init(name: "Home", scheme: "com.apple.home://", category: .essentials),
        .init(name: "TestFlight", scheme: "itms-beta://", category: .essentials),
        .init(name: "Fitness", scheme: "fitnessapp://", category: .essentials),
        // Built-in apps iOS gives no launch link; these open with an "Open App" Shortcut.
        .init(name: "Camera", scheme: nil, category: .essentials),
        .init(name: "Clock", scheme: nil, category: .essentials),
        .init(name: "Calculator", scheme: nil, category: .essentials),
        .init(name: "Settings", scheme: nil, category: .essentials),
        .init(name: "FaceTime", scheme: nil, category: .essentials),
        .init(name: "Contacts", scheme: nil, category: .essentials),
        .init(name: "Translate", scheme: nil, category: .essentials),

        // Communication
        .init(name: "WhatsApp", scheme: "whatsapp://", category: .communication),
        .init(name: "Signal", scheme: "sgnl://", category: .communication),
        .init(name: "Telegram", scheme: "tg://", category: .communication),
        .init(name: "Messenger", scheme: "fb-messenger://", category: .communication),
        .init(name: "Discord", scheme: "discord://", category: .communication),
        .init(name: "Slack", scheme: "slack://", category: .communication),
        .init(name: "Microsoft Teams", scheme: "msteams://", category: .communication),
        .init(name: "Zoom", scheme: "zoomus://", category: .communication),
        .init(name: "Gmail", scheme: "googlegmail://", category: .communication),
        .init(name: "Outlook", scheme: "ms-outlook://", category: .communication),

        // Productivity
        .init(name: "Google Calendar", scheme: "googlecalendar://", category: .productivity),
        .init(name: "Google Drive", scheme: "googledrive://", category: .productivity),
        .init(name: "Notion", scheme: "notion://", category: .productivity),
        .init(name: "Chrome", scheme: "googlechrome://", category: .productivity),
        .init(name: "Google", scheme: "google://", category: .productivity),
        .init(name: "Google Docs", scheme: "googledocs://", category: .productivity),
        .init(name: "Google Sheets", scheme: "googlesheets://", category: .productivity),
        .init(name: "Brave", scheme: "brave://", category: .productivity),
        .init(name: "Microsoft Word", scheme: "ms-word://", category: .productivity),
        .init(name: "Microsoft Excel", scheme: "ms-excel://", category: .productivity),
        .init(name: "PayPal", scheme: "paypal://", category: .productivity),
        .init(name: "Cash App", scheme: "squarecash://", category: .productivity),
        .init(name: "Firefox", scheme: "firefox://", category: .productivity),
        .init(name: "Duolingo", scheme: "duolingo://", category: .productivity),
        .init(name: "Strava", scheme: "strava://", category: .productivity),
        .init(name: "Venmo", scheme: "venmo://", category: .productivity),

        // Media
        .init(name: "Spotify", scheme: "spotify://", category: .media),
        .init(name: "YouTube Music", scheme: "youtubemusic://", category: .media),
        .init(name: "Shazam", scheme: "shazam://", category: .media),
        .init(name: "Twitch", scheme: "twitch://", category: .media),
        .init(name: "YouTube", scheme: "youtube://", category: .media),
        .init(name: "Netflix", scheme: "nflx://", category: .media),
        .init(name: "Audible", scheme: "audible://", category: .media),
        .init(name: "Kindle", scheme: "kindle://", category: .media),
        .init(name: "Google Photos", scheme: "googlephotos://", category: .media),

        // Travel
        .init(name: "Google Maps", scheme: "comgooglemaps://", category: .travel),
        .init(name: "Waze", scheme: "waze://", category: .travel),
        .init(name: "Uber", scheme: "uber://", category: .travel),
        .init(name: "Lyft", scheme: "lyft://", category: .travel),
        .init(name: "Uber Eats", scheme: "ubereats://", category: .travel),
        .init(name: "Airbnb", scheme: "airbnb://", category: .travel),

        // Social
        .init(name: "Instagram", scheme: "instagram://", category: .social),
        .init(name: "TikTok", scheme: "snssdk1233://", category: .social),
        .init(name: "X", scheme: "twitter://", category: .social),
        .init(name: "Threads", scheme: "barcelona://", category: .social),
        .init(name: "Facebook", scheme: "fb://", category: .social),
        .init(name: "Reddit", scheme: "reddit://", category: .social),
        .init(name: "Snapchat", scheme: "snapchat://", category: .social),
        .init(name: "LinkedIn", scheme: "linkedin://", category: .social),
        .init(name: "Pinterest", scheme: "pinterest://", category: .social),
    ]

    /// Ready-made groups of apps, for filling widgets in one tap. Third-party apps only
    /// join a set when they're on this iPhone (or iPhone won't say, in which case they're left out).
    struct StarterSet: Identifiable {
        let name: String
        let icon: String
        let apps: [String]
        var id: String { name }
    }

    static let starterSets: [StarterSet] = [
        StarterSet(name: "Essentials", icon: "star", apps: ["Phone", "Messages", "Camera", "Maps", "Music", "Calendar"]),
        StarterSet(name: "Minimal", icon: "minus.circle", apps: ["Phone", "Messages", "Maps", "Notes"]),
        StarterSet(name: "Work", icon: "briefcase", apps: ["Mail", "Calendar", "Notes", "Slack", "Microsoft Teams", "Zoom", "Outlook", "Gmail", "Google Calendar", "Notion"]),
        StarterSet(name: "Listen & read", icon: "headphones", apps: ["Music", "Podcasts", "Books", "Spotify", "Audible", "Kindle", "Overcast"]),
        StarterSet(name: "Get around", icon: "map", apps: ["Maps", "Wallet", "Weather", "Google Maps", "Uber", "Lyft", "Waze"]),
    ]

    /// The apps in a set that can be added here: Apple apps, plus third-party ones found
    /// on this iPhone. At most one widget's worth.
    static func apps(in set: StarterSet, installed: [CatalogApp]) -> [CatalogApp] {
        let installedNames = Set(installed.map(\.name))
        return set.apps.compactMap { name in apps.first { $0.name == name } }
            .filter { $0.category == .essentials || installedNames.contains($0.name) }
            .prefix(AppWidgetList.capacity)
            .map { $0 }
    }

    /// The catalog app a name refers to, allowing for Home Screen labels cut short with "…".
    static func app(named label: String) -> CatalogApp? {
        let cleaned = label.replacingOccurrences(of: "…", with: "").replacingOccurrences(of: "...", with: "")
            .trimmingCharacters(in: .whitespaces)
        guard cleaned.count >= 2 else { return nil }
        if let exact = apps.first(where: { $0.name.caseInsensitiveCompare(cleaned) == .orderedSame }) { return exact }
        if cleaned.count < label.count, cleaned.count >= 4 {
            return apps.first { $0.name.lowercased().hasPrefix(cleaned.lowercased()) }
        }
        return nil
    }

    /// A sensible first-run home screen.
    static let starterNames: Set<String> = ["Phone", "Messages", "Calendar", "Maps", "Music", "Notes"]
}
