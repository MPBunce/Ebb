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
struct LauncherStoreTests {
    private func makeStore() -> LauncherStore {
        LauncherStore(directory: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
    }

    @Test func appWidgetsHoldSixAppsInOrder() {
        let store = makeStore()
        let list = store.lists[0]
        let ids = (1...7).map { number -> UUID in
            let target = LaunchTarget(name: "App \(number)", method: .urlScheme("app\(number)"))
            store.add(target)
            store.toggle(target.id, in: list.id)
            return target.id
        }
        #expect(store.lists[0].appIDs == Array(ids.prefix(6)))

        store.moveApps(in: list.id, from: [5], to: 0)
        #expect(store.lists[0].appIDs.first == ids[5])
    }

    @Test func newAppsFillTheNextWidgetWithRoom() {
        let store = makeStore()
        for number in 1...7 {
            let target = LaunchTarget(name: "App \(number)", method: .urlScheme("app\(number)"))
            store.add(target)
            store.addToFirstOpenList(target.id)
        }
        // The first widget fills up, but there's no second one yet.
        #expect(store.lists[0].appIDs.count == 6)
        #expect(store.widgetAppIDs.count == 6)

        store.addList()
        let last = store.targets.last!
        #expect(store.addToFirstOpenList(last.id))
        #expect(store.lists[1].appIDs == [last.id])
    }

    @Test func freePlanLimitsAppWidgets() {
        let store = makeStore()
        while store.canAddList { store.addList() }
        #expect(store.lists.count == store.maxLists)
        #expect(store.addList() == nil)
    }

    @Test func removingAnAppTakesItOffWidgets() {
        let store = makeStore()
        let target = LaunchTarget(name: "Maps", method: .urlScheme("maps://"))
        store.add(target)
        store.addToFirstOpenList(target.id)
        store.remove(target)
        #expect(store.widgetAppIDs.isEmpty)
    }

    @Test func mindfulAppsWaitForPause() {
        let store = makeStore()
        let target = LaunchTarget(name: "Instagram", method: .urlScheme("instagram://"), isMindful: true)
        store.add(target)

        store.requestLaunch(target)
        #expect(store.pendingPause == target)

        store.resist(target, intention: "  just bored ")
        #expect(store.pendingPause == nil)
        #expect(store.events.last?.outcome == .resisted)
        #expect(store.events.last?.intention == "just bored")
    }

    @Test func persistsAcrossInstances() {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let first = LauncherStore(directory: directory)
        let maps = LaunchTarget(name: "Maps", method: .urlScheme("maps://"))
        first.add(maps)
        first.addToFirstOpenList(maps.id)

        let second = LauncherStore(directory: directory)
        #expect(second.primaryApps.map(\.name) == ["Maps"])
    }

    @Test func addingTheSameAppTwiceKeepsOne() {
        let store = makeStore()
        let spotify = store.add(LaunchTarget(name: "Spotify", method: .urlScheme("spotify://"), bundleID: "com.spotify.client"))
        // Same bundle ID under the App Store's longer name.
        let again = store.add(LaunchTarget(name: "Spotify: Music and Podcasts", method: .urlScheme("spotify://"), bundleID: "com.spotify.client"))
        // Same name, different case, no bundle ID.
        let manual = store.add(LaunchTarget(name: "spotify ", method: .shortcut("Open Spotify")))
        #expect(again.id == spotify.id)
        #expect(manual.id == spotify.id)
        #expect(store.targets.count == 1)
    }

    @Test func mergesDuplicatesSavedByOlderVersions() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let first = LaunchTarget(name: "Camera", method: .shortcut("Open Camera"))
        let copy = LaunchTarget(name: "camera", method: .shortcut("Open Camera"), isMindful: true)
        let notes = LaunchTarget(name: "Notes", method: .urlScheme("mobilenotes://"))
        var list = AppWidgetList(name: "Widget 1")
        list.appIDs = [first.id, copy.id, notes.id]
        try JSONEncoder().encode([first, copy, notes]).write(to: directory.appending(path: "targets.json"))
        try JSONEncoder().encode([list]).write(to: directory.appending(path: "lists.json"))

        let store = LauncherStore(directory: directory)
        #expect(store.targets.map(\.name) == ["Camera", "Notes"])
        #expect(store.targets[0].isMindful)
        #expect(store.lists[0].appIDs == [first.id, notes.id])
    }

    @Test func cameraOpensWithAShortcut() throws {
        let camera = try #require(AppCatalog.apps.first { $0.name == "Camera" })
        #expect(camera.needsShortcut)
        #expect(camera.makeTarget().method == .shortcut("Open Camera"))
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
struct WidgetMathTests {
    @Test func lifeProgressUsesAgeAndSexAverage() {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let birth = LifeProgress.estimatedBirthDate(age: 40, now: now)
        #expect(LifeProgress.age(birthDate: birth, now: now) == 40)

        let male = LifeProgress(birthDate: birth, expectancyYears: Sex.male.lifeExpectancy)
        let female = LifeProgress(birthDate: birth, expectancyYears: Sex.female.lifeExpectancy)
        #expect(abs(male.fraction(at: now) - 40.5 / 75.8) < 0.0001)
        #expect(female.fraction(at: now) < male.fraction(at: now))
        #expect(male.fraction(at: birth.addingTimeInterval(-1)) == 0)
    }
    @Test func ageGoesUpOnTheBirthday() {
        let calendar = Calendar(identifier: .gregorian)
        let birthday = calendar.date(from: DateComponents(year: 1994, month: 10, day: 3))!
        let dayBefore = calendar.date(from: DateComponents(year: 2026, month: 10, day: 2, hour: 23))!
        let onTheDay = calendar.date(from: DateComponents(year: 2026, month: 10, day: 3, hour: 0, minute: 1))!
        #expect(LifeProgress.age(birthDate: birthday, now: dayBefore, calendar: calendar) == 31)
        #expect(LifeProgress.age(birthDate: birthday, now: onTheDay, calendar: calendar) == 32)
    }


    @Test func lifeBreakdownRoundsEachUnit() {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let birth = now.addingTimeInterval(-10 * 365.2425 * 86400)
        let life = LifeProgress(birthDate: birth, expectancyYears: 80)
        let lived = life.breakdown(remaining: false, at: now)
        #expect(lived.years == 10)
        #expect(lived.weeks == 522)
        #expect(lived.days == 3652)
        let left = life.breakdown(remaining: true, at: now)
        #expect(left.years == 70)

        // Ebb stores age as halfway to the next birthday; lived years still read as the age.
        let fromAge = LifeProgress(birthDate: LifeProgress.estimatedBirthDate(age: 32, now: now), expectancyYears: 80)
        #expect(fromAge.breakdown(remaining: false, at: now).years == 32)
    }

    @Test func pastExpectancyCountsExtraTime() {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        // 90.5 years old against 75.8 expected: about 15 years of extra time.
        let life = LifeProgress(birthDate: LifeProgress.estimatedBirthDate(age: 90, now: now), expectancyYears: 75.8)
        let span = life.breakdown(remaining: true, at: now)
        #expect(span.isExtraTime)
        #expect(span.years == 15)
        #expect(!life.breakdown(remaining: false, at: now).isExtraTime)
    }

    @Test func timeSavedAddsPausesAndBlockScreen() {
        let saved = TimeSaved(since: .now, resistedCount: 6, resistedMinutes: 120, blockedCount: 10,
                              blockedMinutes: 30, minutesPerResist: 3)
        #expect(saved.totalMinutes == 150)
        #expect(saved.formattedHours == "2.5")
    }

    @Test func typicalVisitLengths() {
        #expect(TimeSaved.minutes(for: "YouTube") == 7)
        #expect(TimeSaved.minutes(for: "Instagram") == 3)
        // Unknown apps use the "other apps" setting.
        let stored = AppGroup.defaults.object(forKey: AppGroup.Key.minutesPerResist)
        defer { AppGroup.defaults.set(stored, forKey: AppGroup.Key.minutesPerResist) }
        AppGroup.defaults.set(5, forKey: AppGroup.Key.minutesPerResist)
        #expect(TimeSaved.minutes(for: "Duolingo") == 5)
    }

    @Test func yearProgressBounds() {
        let calendar = Calendar(identifier: .gregorian)
        let newYear = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        #expect(TimeProgress.fraction(of: .year, at: newYear, calendar: calendar) == 0)
        let midYear = calendar.date(from: DateComponents(year: 2026, month: 7, day: 2, hour: 12))!
        #expect(abs(TimeProgress.fraction(of: .year, at: midYear, calendar: calendar) - 0.5) < 0.01)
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
struct WallpaperMatcherTests {
    /// A fake screenshot: wallpaper everywhere, with a widget-colored block in the middle.
    private func screenshot(wallpaper: (UInt8, UInt8, UInt8), widget: (UInt8, UInt8, UInt8)) -> CGImage {
        let width = 300, height = 600
        var data = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let inWidget = (40..<260).contains(x) && (100..<300).contains(y)
                let color = inWidget ? widget : wallpaper
                let i = (y * width + x) * 4
                data[i] = color.0; data[i + 1] = color.1; data[i + 2] = color.2; data[i + 3] = 255
            }
        }
        let context = CGContext(data: &data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return context.makeImage()!
    }

    @Test func tunesWidgetsToADarkerWallpaper() throws {
        let paper = HexColor(hex: "#F3EFE6")!
        // iOS drew the wallpaper about 4% darker than the widget.
        let image = screenshot(wallpaper: (233, 229, 221), widget: (243, 239, 230))
        let measurement = try WallpaperMatcher.measure(image, base: paper, widgetColor: paper).get()
        #expect(measurement.difference > 5)

        let tuned = WallpaperMatcher.widgetColor(current: paper, measurement: measurement)
        // The widgets now draw the color the wallpaper actually shows.
        #expect(abs(tuned.red * 255 - 233) < 1.5)
        #expect(abs(tuned.blue * 255 - 221) < 1.5)
    }

    @Test func worksForWhite() throws {
        let white = HexColor(hex: "#FFFFFF")!
        let image = screenshot(wallpaper: (245, 245, 245), widget: (255, 255, 255))
        let measurement = try WallpaperMatcher.measure(image, base: white, widgetColor: white).get()
        let tuned = WallpaperMatcher.widgetColor(current: white, measurement: measurement)
        #expect(abs(tuned.red * 255 - 245) < 1.5)
    }

    @Test func reportsAPerfectMatch() throws {
        let paper = HexColor(hex: "#F3EFE6")!
        let image = screenshot(wallpaper: (243, 239, 230), widget: (243, 239, 230))
        let measurement = try WallpaperMatcher.measure(image, base: paper, widgetColor: paper).get()
        #expect(measurement.difference < 1)
    }

    @Test func failsWithoutTheWallpaper() {
        let paper = HexColor(hex: "#F3EFE6")!
        let image = screenshot(wallpaper: (20, 20, 20), widget: (40, 90, 200))
        #expect(throws: WallpaperMatcher.Failure.noWallpaper) {
            try WallpaperMatcher.measure(image, base: paper, widgetColor: paper).get()
        }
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

@MainActor
struct WidgetCalibrationTests {
    @Test func paperIsCalibratedFromTheMeasuredScreenshot() throws {
        let paper = HexColor(hex: "#F3EFE6")!
        // Measured on an iPhone: wallpaper (239, 238, 231), untuned widget (243, 242, 233).
        let measurement = WallpaperMatcher.Measurement(
            widget: HexColor(red: 243 / 255, green: 242 / 255, blue: 233 / 255),
            wallpaper: HexColor(red: 239 / 255, green: 238 / 255, blue: 231 / 255)
        )
        let computed = WallpaperMatcher.widgetColor(current: paper, measurement: measurement)
        let builtIn = try #require(WidgetTuning.builtIn[paper.hex].flatMap(HexColor.init(hex:)))
        #expect(abs(computed.red - builtIn.red) * 255 < 1.5)
        #expect(abs(computed.green - builtIn.green) * 255 < 1.5)
        #expect(abs(computed.blue - builtIn.blue) * 255 < 1.5)
    }
}

struct WidgetDirectOpenTests {
    @Test func onlyAppleAppsAndWebsitesOpenStraightFromTheWidget() {
        func app(_ url: String, mindful: Bool = false) -> WidgetApp {
            WidgetApp(id: UUID(), name: "X", url: URL(string: url), isMindful: mindful)
        }
        #expect(app("sms://").directURL != nil)
        #expect(app("https://example.com").directURL != nil)
        #expect(app("googlechrome://").directURL == nil)      // third-party: through Ebb
        #expect(app("google://").directURL == nil)
        #expect(app("shortcuts://run-shortcut?name=Camera").directURL == nil)
        #expect(app("maps://", mindful: true).directURL == nil)
    }
}
