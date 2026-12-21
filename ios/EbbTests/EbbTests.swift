//
//  EbbTests.swift
//  EbbTests
//
//  Created by Matthew Bunce on 2026-10-01.
//

import CoreGraphics
import Foundation
import Testing
@testable import Ebb

@MainActor
struct DeepLinkTests {
    @Test func roundTripsLaunchLinks() {
        let id = UUID()
        #expect(DeepLink(url: DeepLink.launch(id).url) == .launch(id))
        #expect(DeepLink(url: DeepLink.home.url) == .home)
        #expect(DeepLink(url: DeepLink.focus.url) == .focus)
    }

    @Test func rejectsForeignOrMalformedLinks() {
        #expect(DeepLink(url: URL(string: "https://home")!) == nil)
        #expect(DeepLink(url: URL(string: "ebb://launch/not-a-uuid")!) == nil)
        #expect(DeepLink(url: URL(string: "ebb://elsewhere")!) == nil)
    }
}

@MainActor
struct LaunchTargetTests {
    @Test func normalizesSchemes() {
        #expect(LaunchTarget(name: "Spotify", method: .urlScheme("spotify")).url?.absoluteString == "spotify://")
        #expect(LaunchTarget(name: "Spotify", method: .urlScheme("spotify://")).url?.absoluteString == "spotify://")
        #expect(LaunchTarget(name: "HN", method: .website("news.ycombinator.com")).url?.absoluteString == "https://news.ycombinator.com")
    }

    @Test func encodesShortcutNames() {
        let url = LaunchTarget(name: "Camera", method: .shortcut("Open Camera")).url
        #expect(url?.absoluteString == "shortcuts://run-shortcut?name=Open%20Camera")
    }
}

@MainActor
struct InsightsTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func event(_ name: String, daysAgo: Int, _ outcome: LaunchEvent.Outcome) -> LaunchEvent {
        LaunchEvent(targetID: UUID(), name: name,
                    date: calendar.date(byAdding: .day, value: -daysAgo, to: now)!,
                    outcome: outcome)
    }

    @Test func countsTodayAndTopApps() {
        let insights = Insights(events: [
            event("Instagram", daysAgo: 0, .opened),
            event("Instagram", daysAgo: 0, .resisted),
            event("Instagram", daysAgo: 1, .opened),
            event("Maps", daysAgo: 2, .opened),
            event("Old", daysAgo: 20, .opened),
        ], now: now, calendar: calendar)

        #expect(insights.today.opened == 1)
        #expect(insights.today.resisted == 1)
        #expect(insights.week.count == 7)
        #expect(insights.topApps.map(\.name) == ["Instagram", "Maps"])
    }

    @Test func streakCountsConsecutiveResistDays() {
        let insights = Insights(events: [
            event("X", daysAgo: 0, .resisted),
            event("X", daysAgo: 1, .resisted),
            event("X", daysAgo: 3, .resisted),
        ], now: now, calendar: calendar)
        #expect(insights.resistStreak == 2)
    }
}

@MainActor
struct NightlyWindowTests {
    private func date(hour: Int, minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now)!
    }

    @Test func handlesWindowsThatWrapMidnight() {
        let start = 22 * 60, end = 7 * 60
        #expect(FocusManager.isWithinNightly(start: start, end: end, now: date(hour: 23, minute: 0)))
        #expect(FocusManager.isWithinNightly(start: start, end: end, now: date(hour: 3, minute: 0)))
        #expect(!FocusManager.isWithinNightly(start: start, end: end, now: date(hour: 12, minute: 0)))
    }

    @Test func handlesSameDayWindows() {
        #expect(FocusManager.isWithinNightly(start: 9 * 60, end: 17 * 60, now: date(hour: 10, minute: 0)))
        #expect(!FocusManager.isWithinNightly(start: 9 * 60, end: 17 * 60, now: date(hour: 18, minute: 0)))
    }
}

@MainActor
struct WorkPeriodTests {
    private let calendar = Calendar(identifier: .gregorian)

    private func date(weekday: Int, hour: Int, minute: Int = 0) -> Date {
        // 2026-09-27 is a Sunday (weekday 1).
        let sunday = calendar.date(from: DateComponents(year: 2026, month: 9, day: 27))!
        let day = calendar.date(byAdding: .day, value: weekday - 1, to: sunday)!
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
    }

    @Test func weekdayHoursOnly() {
        let period = WorkPeriod(start: 9 * 60, end: 17 * 60, weekdays: [2, 3, 4, 5, 6])
        #expect(period.contains(date(weekday: 2, hour: 10), calendar: calendar))
        #expect(!period.contains(date(weekday: 2, hour: 18), calendar: calendar))
        #expect(!period.contains(date(weekday: 1, hour: 10), calendar: calendar))
    }

    @Test func overnightBelongsToStartDay() {
        // Friday 22:00 – 02:00.
        let period = WorkPeriod(start: 22 * 60, end: 2 * 60, weekdays: [6])
        #expect(period.contains(date(weekday: 6, hour: 23), calendar: calendar))
        #expect(period.contains(date(weekday: 7, hour: 1), calendar: calendar))
        #expect(!period.contains(date(weekday: 6, hour: 1), calendar: calendar))
    }

    @Test func disabledNeverApplies() {
        let period = WorkPeriod(start: 0, end: 23 * 60, weekdays: Set(1...7), isEnabled: false)
        #expect(!period.contains(date(weekday: 3, hour: 12), calendar: calendar))
    }

    @Test func oldSavedPeriodsBlockOnlyTheirApps() throws {
        // Saved before focuses had their own apps and mode.
        let json = #"{"id":"6B1C1F7E-2D5B-4E0A-9A57-5E3C7B7A1D11","name":"Work","start":540,"end":1020,"weekdays":[2,3,4,5,6],"isEnabled":true}"#
        let period = try JSONDecoder().decode(WorkPeriod.self, from: Data(json.utf8))
        #expect(period.name == "Work")
        #expect(period.mode == .blockSelected)
        #expect(!period.hasApps)
    }

    @Test func roundTripsModeAndApps() throws {
        var period = WorkPeriod(name: "Study", start: 600, end: 720)
        period.mode = .allowOnly
        let decoded = try JSONDecoder().decode(WorkPeriod.self, from: JSONEncoder().encode(period))
        #expect(decoded == period)
        #expect(decoded.appsSummary == "Blocks everything")
    }
}

@MainActor
struct TimeInWordsTests {
    private func time(_ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now)!
    }

    @Test func readsLikeSpeech() {
        #expect(TimeInWords.phrase(for: time(9, 0)) == "nine o’clock")
        #expect(TimeInWords.phrase(for: time(9, 15)) == "quarter past nine")
        #expect(TimeInWords.phrase(for: time(9, 30)) == "half past nine")
        #expect(TimeInWords.phrase(for: time(10, 40)) == "twenty to eleven")
        #expect(TimeInWords.phrase(for: time(10, 58)) == "eleven o’clock")
        #expect(TimeInWords.phrase(for: time(12, 0)) == "noon")
        #expect(TimeInWords.phrase(for: time(23, 59)) == "midnight")
        #expect(TimeInWords.phrase(for: time(14, 25)) == "twenty-five past two")
    }
}

@MainActor
struct CatalogTests {
    /// iOS only answers "is this app installed?" for up to 50 declared schemes.
    @Test func detectableAppsFitApplesLimit() throws {
        let declared = (Bundle.main.object(forInfoDictionaryKey: "LSApplicationQueriesSchemes") as? [String]) ?? []
        let thirdParty = AppCatalog.apps.filter { $0.category != .essentials }
        #expect(thirdParty.count <= 50)
        #expect(declared.count == thirdParty.count)
    }
}

@MainActor
struct StoreNameTests {
    private func app(_ name: String) -> AppStoreSearchView.StoreApp {
        AppStoreSearchView.StoreApp(trackId: 1, trackName: name, bundleId: "x", sellerName: nil, artworkUrl100: nil)
    }

    @Test func dropsTaglines() {
        #expect(app("Spotify: Music and Podcasts").shortName == "Spotify")
        #expect(app("Uber - Rides, Eats, Hotels").shortName == "Uber")
        #expect(app("Wi-Fi Finder").shortName == "Wi-Fi Finder")
    }

    @Test func keepsThePartThatMatchesTheSearch() {
        #expect(app("LINE: Disney Tsum Tsum").shortName(matching: "Disney") == "Disney Tsum Tsum")
        #expect(app("Spotify: Music and Podcasts").shortName(matching: "spot") == "Spotify")
    }
}
