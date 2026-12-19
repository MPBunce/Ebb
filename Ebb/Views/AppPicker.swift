//
//  AppPicker.swift
//  Ebb
//

import PhotosUI
import SwiftUI

/// Search and pick apps. Apps on this iPhone come first, then App Store results.
/// In a sheet, picks wait for the Add button; during onboarding they apply straight away.
struct AppPicker: View {
    @Environment(LauncherStore.self) var store
    var widgetID: UUID?
    /// Onboarding: tapping adds or removes an app at once, with no Add button.
    var addsImmediately = false
    var onDone: () -> Void = {}

    @State var query = ""
    @State var selection: [PickerApp] = []
    @State var storeResults: [AppStoreSearchView.StoreApp] = []
    @State var isSearchingStore = false
    @State private var installed: [CatalogApp] = []
    @State var fullMessage = false
    @State var shortcutQueue: [PickerApp] = []
    @State var settingUpShortcut: PickerApp?
    @State private var isAddingManually = false
    /// Screenshots of the App Library or Home Screen to read app names from.
    @State var screenshotItems: [PhotosPickerItem] = []
    @State var imported: [PickerApp] = []
    @State var unmatched: [String] = []
    @State var importProgress: String?
    /// Apps that need a Shortcut, of the batch being set up, for "2 of 3".
    @State var shortcutTotal = 0

    var widget: AppWidgetList? { widgetID.flatMap { id in store.lists.first { $0.id == id } } }

    // MARK: What's shown

    func status(of app: PickerApp) -> AppPickerStatus {
        guard let target = store.existing(name: app.name, bundleID: app.bundleID) else { return .available }
        if let widget {
            return widget.appIDs.contains(target.id) ? .added("On this widget") : .unplaced
        }
        let names = store.widgetNames(for: target.id)
        return names.isEmpty ? .unplaced : .added("On \(names.joined(separator: ", "))")
    }

    func isSelected(_ app: PickerApp) -> Bool {
        // Onboarding applies taps at once, so "selected" means "added".
        if addsImmediately { return store.existing(name: app.name, bundleID: app.bundleID) != nil }
        return selection.contains { $0.id == app.id }
    }

    /// Apps already in Ebb that aren't on this widget (or on any widget).
    private var unplacedApps: [PickerApp] {
        store.targets
            .filter { target in widget.map { !$0.appIDs.contains(target.id) } ?? store.widgetNames(for: target.id).isEmpty }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            .map(PickerApp.init)
    }

    private var installedThirdParty: [PickerApp] {
        listedOnce(installed.filter { $0.category != .essentials })
    }

    private var appleApps: [PickerApp] {
        listedOnce(AppCatalog.apps.filter { $0.category == .essentials })
    }

    /// Catalog apps, alphabetical, minus any already shown in "Added, not on a widget".
    private func listedOnce(_ apps: [CatalogApp]) -> [PickerApp] {
        let shown = addsImmediately ? [] : Set(unplacedApps.map(\.name))
        return apps
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            .map(PickerApp.init)
            .filter { app in
                guard let target = store.existing(name: app.name, bundleID: app.bundleID) else { return true }
                return !shown.contains(target.name)
            }
    }

    /// Search: matching apps from Ebb's list (installed first), then the App Store, without repeats.
    private var searchResults: [PickerApp] {
        let catalog = AppCatalog.apps
            .filter { $0.name.localizedStandardContains(query) }
            .sorted { lhs, rhs in installed.contains(lhs) && !installed.contains(rhs) }
            .map(PickerApp.init)
        var seen = Set(catalog.map(\.id))
        let fromStore = storeResults.map { PickerApp($0, query: query) }.filter { seen.insert($0.id).inserted }
        return catalog + fromStore
    }

    /// Spots left where picked apps will go.
    var freeSlots: Int {
        if let widget { return AppWidgetList.capacity - widget.appIDs.count }
        return store.freeWidgetSlots
    }

    /// Where the picked apps will end up, under the Add button.
    private var destinationDetail: String {
        if freeSlots >= selection.count { return "to \(destinationName)" }
        if freeSlots == 0 { return selection.count == 1 ? "Your widgets are full, so it'll go in Apps" : "Your widgets are full, so they'll go in Apps" }
        return "\(freeSlots) fit on your widgets; the rest go in Apps"
    }

    private var destinationName: String {
        if let widget { return widget.name }
        return store.lists.prefix(store.maxLists).first { !$0.isFull }?.name ?? "your widgets"
    }

    var body: some View {
        List {
            if query.isEmpty {
                quickStartSection
                if !imported.isEmpty {
                    section("From your screenshots", imported)
                }
                if !addsImmediately && !unplacedApps.isEmpty {
                    section(widget == nil ? "Added, not on a widget" : "Already in Ebb", unplacedApps)
                }
                if !installedThirdParty.isEmpty {
                    section("On this iPhone", installedThirdParty)
                }
                section("Apple apps", appleApps)
            } else {
                if !searchResults.isEmpty {
                    section("Results", searchResults)
                }
                if isSearchingStore {
                    HStack { Spacer(); ProgressView(); Spacer() }
                        .listRowBackground(Color.clear)
                } else if searchResults.isEmpty {
                    ContentUnavailableView.search(text: query)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Button {
                    isAddingManually = true
                } label: {
                    Label("Add with a link or Shortcut", systemImage: "link")
                }
            } header: {
                Text("Can't find an app?")
            } footer: {
                Text(query.isEmpty
                     ? "Search for any app on the App Store. iPhone only lets Ebb check for some apps, so yours may not be listed until you search."
                     : "A Shortcut with the Open App action works for every app.")
            }
        }
        .navigationTitle(widget.map { "Add to \($0.name)" } ?? "Add apps")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search apps")
        .task(id: query) { await searchStore() }
        .onAppear { installed = InstalledApps.detect() }
        .safeAreaInset(edge: .bottom) {
            if !addsImmediately { addBar }
        }
        .onChange(of: screenshotItems) { _, items in
            guard !items.isEmpty else { return }
            Task { await importScreenshots(items) }
        }
        .sheet(item: $settingUpShortcut) { app in
            NavigationStack {
                ShortcutSetupView(name: app.name, bundleID: app.bundleID, shortcutName: app.shortcutName,
                                  position: shortcutTotal > 1 ? "\(shortcutTotal - shortcutQueue.count) of \(shortcutTotal)" : nil) { shortcut in
                    if let shortcut {
                        var target = app.makeTarget()
                        target.method = .shortcut(shortcut)
                        place(store.add(target))
                    }
                    nextShortcut()
                }
            }
            // A fresh screen per app, so the suggested name doesn't carry over.
            .id(app.id)
            .interactiveDismissDisabled()
        }
        .sheet(isPresented: $isAddingManually) {
            NavigationStack { TargetEditor(target: nil, widgetID: widgetID) }
        }
    }

    /// Import from screenshots, and ready-made sets, for filling widgets fast.
    private var quickStartSection: some View {
        Section {
            PhotosPicker(selection: $screenshotItems, maxSelectionCount: 8, matching: .images) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(importProgress ?? "Import from screenshots")
                        Text("Screenshot your App Library list or Home Screen")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    if importProgress != nil { ProgressView() } else { Image(systemName: "text.viewfinder") }
                }
            }
            .disabled(importProgress != nil)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(AppCatalog.starterSets) { set in
                        Button {
                            pick(AppCatalog.apps(in: set, installed: installed).map(PickerApp.init))
                        } label: {
                            Label(set.name, systemImage: set.icon)
                                .font(.subheadline)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(Color.secondary.opacity(0.15)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        } header: {
            Text("Quick start")
        } footer: {
            if !unmatched.isEmpty {
                Text("Couldn't match \(unmatched.prefix(8).joined(separator: ", "))\(unmatched.count > 8 ? " and \(unmatched.count - 8) more" : ""). Search for those.")
            } else {
                Text("For the App Library list: swipe left past your last Home Screen, then pull down.")
            }
        }
    }

    private func section(_ title: String, _ apps: [PickerApp]) -> some View {
        Section(title) {
            ForEach(apps) { app in
                PickerRow(app: app, status: addsImmediately ? .available : status(of: app),
                          isSelected: isSelected(app)) { tap(app) }
            }
        }
    }

    private var addBar: some View {
        VStack(spacing: 6) {
            if fullMessage {
                Text(widget == nil ? "Your app widgets are full" : "\(destinationName) is full: an app widget holds \(AppWidgetList.capacity) apps")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Button(action: commit) {
                VStack(spacing: 2) {
                    Text(selection.isEmpty ? "Pick apps to add" : selection.count == 1 ? "Add 1 app" : "Add \(selection.count) apps")
                        .font(.headline)
                    if !selection.isEmpty {
                        Text(destinationDetail)
                            .font(.caption)
                            .opacity(0.75)
                    }
                }
            }
            .buttonStyle(CapsuleButtonStyle())
            .disabled(selection.isEmpty)
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .animation(.default, value: fullMessage)
    }

    // MARK: Actions

}
