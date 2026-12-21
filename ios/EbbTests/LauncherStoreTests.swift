//
//  LauncherStoreTests.swift
//  Ebb
//

import CoreGraphics
import Foundation
import Testing
@testable import Ebb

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
