//
//  LauncherStore+Lookup.swift
//  Ebb
//

import Foundation
import Observation
import SwiftUI
import UIKit
import WidgetKit

extension LauncherStore {
    /// Apps on the first app widget, used for previews.
    var primaryApps: [LaunchTarget] { lists.first.map(apps(in:)) ?? [] }
    /// Every app that's on at least one app widget.
    var widgetAppIDs: Set<UUID> { Set(lists.flatMap(\.appIDs)) }
    func apps(in list: AppWidgetList) -> [LaunchTarget] {
        list.appIDs.compactMap(target(id:))
    }
    /// Lists past the plan's limit stay saved but are locked.
    func isLocked(_ list: AppWidgetList) -> Bool {
        guard let index = lists.firstIndex(where: { $0.id == list.id }) else { return false }
        return index >= maxLists
    }
    /// Everything for the app library, alphabetical, hidden apps excluded unless searched for.
    func library(matching query: String) -> [LaunchTarget] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let matches = trimmed.isEmpty
            ? targets.filter { !$0.isHidden }
            : targets.filter { $0.name.localizedStandardContains(trimmed) }
        return matches.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    func target(id: UUID) -> LaunchTarget? {
        targets.first { $0.id == id }
    }
    func contains(catalogApp app: CatalogApp) -> Bool {
        existing(name: app.name, bundleID: app.bundleID) != nil
    }
    /// The app already in Ebb that matches this name or App Store bundle ID, if any.
    /// Used everywhere apps are added, so the same app never ends up in Ebb twice.
    func existing(name: String, bundleID: String?) -> LaunchTarget? {
        targets.first { Self.isSameApp($0, name: name, bundleID: bundleID) }
    }
    /// The app widgets an app is on, by name.
    func widgetNames(for appID: UUID) -> [String] {
        lists.filter { $0.appIDs.contains(appID) }.map(\.name)
    }
    /// Free spots across the unlocked app widgets.
    var freeWidgetSlots: Int {
        lists.prefix(maxLists).reduce(0) { $0 + AppWidgetList.capacity - min($1.appIDs.count, AppWidgetList.capacity) }
    }
    static func isSameApp(_ target: LaunchTarget, name: String, bundleID: String?) -> Bool {
        if let bundleID, let other = target.iconBundleID, other.caseInsensitiveCompare(bundleID) == .orderedSame {
            return true
        }
        return normalized(target.name) == normalized(name)
    }
    private static func normalized(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespaces)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }
    func saveTargets() {
        Self.write(targets, to: targetsURL)
        syncWidgets()
    }
    func saveLists() {
        Self.write(lists, to: listsURL)
        syncWidgets()
    }
    func syncWidgets() {
        WidgetApp.save(targets.map {
            WidgetApp(id: $0.id, name: $0.name, url: $0.url, isMindful: $0.isMindful)
        })
        AppWidgetList.saveAll(lists)
        WidgetCenter.shared.reloadAllTimelines()
    }
    func saveEvents() {
        Self.write(events, to: eventsURL)
    }
    static func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    static func write<T: Encodable>(_ value: T, to url: URL) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
