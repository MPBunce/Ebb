//
//  EbbApp.swift
//  Ebb
//
//  Created by Matthew Bunce on 2026-10-01.
//

import SwiftUI
import UIKit

@main
struct EbbApp: App {
    init() {
        #if DEBUG
        Self.seedDemoIfAsked()
        #endif
    }

    @State private var store = LauncherStore()
    @State private var focus = FocusManager()
    @State private var router = Router()
    @State private var icons = AppIcons()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(focus)
                .environment(router)
                .environment(icons)
                .task { PlusStore.shared.start(launcher: store) }
                // Keep the next week of habit reminders scheduled.
                .task { HabitReminders.schedule(HabitStore.loadAll()) }
                #if DEBUG
                .task { Self.applyDebugScene() }
                .task { Self.seedDemoApps(into: store) }
                #endif
                .onOpenURL { url in
                    if url.isFileURL {
                        // A shared .ebbsetup file, opened from Messages, AirDrop, or Files.
                        router.importedSetup = EbbSetup.read(from: url)
                    } else if let link = DeepLink(url: url) {
                        router.handle(link, store: store)
                    } else if url.scheme != DeepLink.scheme {
                        // A widget link to another app that iOS routed through Ebb: pass it on.
                        UIApplication.shared.open(url)
                    }
                }
        }
    }

    #if DEBUG
    /// Development builds: `-EbbDemo YES` fills in habits and to-dos for App Store screenshots.
    private static func seedDemoIfAsked() {
        guard UserDefaults.standard.bool(forKey: "EbbDemo") else { return }
        let calendar = Calendar.current
        let today = Date.now
        func days(_ offsets: [Int]) -> Set<String> {
            Set(offsets.compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map { DayKey.key(for: $0) })
        }
        let created = calendar.date(byAdding: .day, value: -60, to: today)
        HabitStore.save([
            Habit(name: "Walk 30 minutes", completions: days([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]), createdAt: created,
                  allowsSkip: true, cue: "I finish lunch", tinyVersion: "Step outside"),
            // Slipped yesterday, so it shows "Don't miss twice".
            Habit(name: "Read 10 pages", completions: days([2, 3, 4, 5, 6, 7, 8]), createdAt: created,
                  cue: "I get into bed", tinyVersion: "Read one page"),
            // Done about one day in three for weeks, so Ebb suggests making it smaller.
            Habit(name: "Write in a journal", completions: days(Array(stride(from: 3, through: 40, by: 3))), createdAt: created,
                  cue: "I sit down after dinner", tinyVersion: "Write one sentence"),
            Habit(name: "Drink water", completions: days([1, 2, 3]), createdAt: created, target: 8,
                  progress: [DayKey.key(for: today): 5]),
            Habit(name: "No phone after 10 PM", completions: days([0, 1, 2, 3, 5, 6, 7, 8, 9]), createdAt: created,
                  allowsSkip: true),
        ])
        TodoStore.save([
            TodoItem(title: "Call the dentist"),
            TodoItem(title: "Groceries", completedAt: today),
            TodoItem(title: "Book flights for December"),
        ])
    }

    /// Demo runs also get a few apps on the first app widget, so the Home Screen tab isn't empty.
    @MainActor
    private static func seedDemoApps(into store: LauncherStore) {
        guard UserDefaults.standard.bool(forKey: "EbbDemo"), store.targets.isEmpty else { return }
        for name in ["Messages", "Maps", "Calendar", "Notes", "Mail", "Instagram"] {
            guard let app = AppCatalog.apps.first(where: { $0.name == name }) else { continue }
            store.addToFirstOpenList(store.add(app.makeTarget()).id)
        }
    }

    /// Development builds: `EBB_SCENE=aurora EBB_ICONS=large` applies a scene at launch and
    /// saves its wallpaper to Photos, for testing scenes without tapping through Ebb.
    @MainActor
    private static func applyDebugScene() {
        let env = ProcessInfo.processInfo.environment
        // EBB_MEASURE=start, EBB_MEASURE_FILE / EBB_MATCH_FILE = screenshot paths.
        if env["EBB_MEASURE"] == "start" { SceneRenderer.startMeasuring() }
        if let path = env["EBB_MATCH_FILE"], let image = UIImage(contentsOfFile: path) {
            print("EBB match:", SceneRenderer.matchScreenshot(image, layout: IconLayout.current))
        }
        if let path = env["EBB_MEASURE_FILE"], let image = UIImage(contentsOfFile: path) {
            print("EBB measure:", SceneRenderer.measure(image), WidgetPlacement.frames)
        }
        guard let raw = env["EBB_SCENE"], let scene = SceneWallpaper(rawValue: raw) else { return }
        let layout = env["EBB_ICONS"].flatMap(IconLayout.init(rawValue:)) ?? IconLayout.current
        let image = SceneRenderer.apply(scene, layout: layout)
        Task { _ = await SceneRenderer.saveToPhotos(image, name: scene.name) }
    }
    #endif
}
