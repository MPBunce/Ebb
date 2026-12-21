//
//  AppPicker+Actions.swift
//  Ebb
//

import PhotosUI
import SwiftUI

extension AppPicker {
    /// Selects several apps at once (or adds them, during onboarding), skipping ones already picked.
    func pick(_ apps: [PickerApp]) {
        for app in apps where !isSelected(app) {
            if !addsImmediately, case .added = status(of: app) { continue }
            tap(app)
            if fullMessage { break }
        }
    }
    func importScreenshots(_ items: [PhotosPickerItem]) async {
        importProgress = "Reading screenshots…"
        defer { importProgress = nil; screenshotItems = [] }
        var images: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                images.append(image)
            }
        }
        let names = await ScreenshotImport.names(in: images)
        let result = await ScreenshotImport.match(names) { done, total in
            importProgress = "Matching apps \(done) of \(total)…"
        }
        // Apps already shown elsewhere in the list don't need repeating.
        imported = result.apps.filter { app in
            if case .added = status(of: app) { return false }
            return true
        }
        unmatched = result.unmatched
        if !addsImmediately { pick(imported) }
    }
    func tap(_ app: PickerApp) {
        if addsImmediately {
            toggleNow(app)
            return
        }
        if let index = selection.firstIndex(where: { $0.id == app.id }) {
            selection.remove(at: index)
            fullMessage = false
            return
        }
        // Only a specific widget has a hard limit; apps past "your widgets" still join your apps.
        if widget != nil && selection.count >= freeSlots {
            fullMessage = true
            return
        }
        selection.append(app)
    }
    /// Onboarding: add (or take off) right away.
    private func toggleNow(_ app: PickerApp) {
        if let target = store.existing(name: app.name, bundleID: app.bundleID) {
            store.remove(target)
        } else if app.needsShortcut {
            shortcutQueue = [app]
            nextShortcut()
        } else {
            place(store.add(app.makeTarget()))
        }
    }
    func commit() {
        var needsShortcuts: [PickerApp] = []
        for app in selection {
            if let target = store.existing(name: app.name, bundleID: app.bundleID) {
                place(target)
            } else if app.needsShortcut {
                needsShortcuts.append(app)
            } else {
                place(store.add(app.makeTarget()))
            }
        }
        selection = []
        shortcutQueue = needsShortcuts
        shortcutTotal = needsShortcuts.count
        nextShortcut()
    }
    /// Shows the next app that needs a Shortcut, or finishes.
    func nextShortcut() {
        guard !shortcutQueue.isEmpty else {
            settingUpShortcut = nil
            if !addsImmediately { onDone() }
            return
        }
        let next = shortcutQueue.removeFirst()
        // Wait for the list (or the previous sheet) to settle, or the sheet may not show.
        let delay = settingUpShortcut == nil ? 150 : 450
        settingUpShortcut = nil
        Task {
            try? await Task.sleep(for: .milliseconds(delay))
            settingUpShortcut = next
        }
    }
    func place(_ target: LaunchTarget) {
        if let widgetID {
            if widget?.appIDs.contains(target.id) == false { store.toggle(target.id, in: widgetID) }
        } else {
            store.addToFirstOpenList(target.id)
        }
    }
    func searchStore() async {
        let term = query.trimmingCharacters(in: .whitespaces)
        guard term.count >= 2 else { storeResults = []; return }
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        isSearchingStore = true
        defer { isSearchingStore = false }
        let results = await AppStoreSearchView.search(term)
        guard !Task.isCancelled else { return }
        storeResults = results
    }
}
