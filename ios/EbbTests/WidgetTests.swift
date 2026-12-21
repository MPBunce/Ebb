//
//  WidgetTests.swift
//  Ebb
//

import CoreGraphics
import Foundation
import Testing
@testable import Ebb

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
