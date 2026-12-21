//
//  ShortcutSetupView.swift
//  Ebb
//

import PhotosUI
import SwiftUI

/// App Store lookups used by the app search.
enum AppStoreSearchView {
    struct StoreApp: Decodable, Identifiable, Hashable {
        let trackId: Int
        let trackName: String
        let bundleId: String
        let sellerName: String?
        let artworkUrl100: String?
        var id: Int { trackId }

        /// "Spotify: Music and Podcasts" reads as "Spotify" on a widget.
        var shortName: String { shortName(matching: "") }

        /// The app's name without its App Store tagline. Usually that's the part before
        /// the colon or dash, unless only the part after it matches the search
        /// ("LINE: Disney Tsum Tsum" for "Disney").
        func shortName(matching query: String) -> String {
            var parts = [trackName]
            for separator in [": ", " - ", " – ", " — ", " | "] {
                parts = parts.flatMap { $0.components(separatedBy: separator) }
            }
            parts = parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            guard let first = parts.first else { return trackName }
            let term = query.trimmingCharacters(in: .whitespaces)
            if !term.isEmpty, !first.localizedStandardContains(term),
               let match = parts.dropFirst().first(where: { $0.localizedStandardContains(term) }) {
                return match
            }
            return first
        }
    }

    private struct Response: Decodable { let results: [StoreApp] }

    static func search(_ term: String) async -> [StoreApp] {
        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: "software"),
            URLQueryItem(name: "country", value: Locale.current.region?.identifier ?? "us"),
            URLQueryItem(name: "limit", value: "15"),
        ]
        guard let url = components?.url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let decoded = try? JSONDecoder().decode(Response.self, from: data)
        else { return [] }
        return decoded.results
    }
}

/// Walks through making an "Open App" Shortcut, for apps iOS gives no launch link
/// (Camera, Clock, and some App Store apps). Done once per app.
struct ShortcutSetupView: View {
    @Environment(\.openURL) private var openURL
    @Environment(Router.self) private var router
    let name: String
    let bundleID: String?
    /// "2 of 3" when several apps are being set up in a row.
    var position: String?
    /// Called with the shortcut's name when added, or nil when skipped.
    let onFinish: (String?) -> Void

    @State private var shortcutName: String
    @State private var openedShortcuts = false
    @State private var showName = false

    init(name: String, bundleID: String?, shortcutName: String, position: String? = nil, onFinish: @escaping (String?) -> Void) {
        self.name = name
        self.bundleID = bundleID
        self.position = position
        self.onFinish = onFinish
        _shortcutName = State(initialValue: shortcutName)
    }

    /// Runs the shortcut, then Shortcuts reports back to Ebb whether it worked.
    static func testURL(for shortcutName: String) -> URL? {
        var components = URLComponents(string: "shortcuts://x-callback-url/run-shortcut")
        components?.queryItems = [
            URLQueryItem(name: "name", value: shortcutName),
            URLQueryItem(name: "x-success", value: DeepLink.shortcutTested(true).url.absoluteString),
            URLQueryItem(name: "x-error", value: DeepLink.shortcutTested(false).url.absoluteString),
            URLQueryItem(name: "x-cancel", value: DeepLink.shortcutTested(false).url.absoluteString),
        ]
        return components?.url
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 12) {
                    AppIconView(name: name, bundleID: bundleID, size: 64)
                    if let position {
                        Text("App \(position)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Text("Set up \(name)")
                        .font(.title2.weight(.semibold))
                    Text("iPhone doesn't let other apps open \(name) directly, so Ebb uses a Shortcut. It takes about 20 seconds, and you only do it once.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.clear)

            Section {
                StepRow(number: 1, title: "Tap Create Shortcut below",
                        detail: "Shortcuts opens a new, empty shortcut. Ebb copies its name for you.")
                StepRow(number: 2, title: "Add Open App",
                        detail: "Search the actions for “Open App”, tap it, then tap App and choose \(name).")
                StepRow(number: 3, title: "Name it and come back",
                        detail: "Tap the name at the top, choose Rename, paste “\(shortcutName)”, then tap Done and return to Ebb.")
            }

            Section {
                Button {
                    UIPasteboard.general.string = shortcutName
                    openedShortcuts = true
                    if let url = URL(string: "shortcuts://create-shortcut") { openURL(url) }
                } label: {
                    Label(openedShortcuts ? "Open Shortcuts again" : "Create Shortcut", systemImage: "square.on.square")
                        .font(.headline)
                }
                .buttonStyle(CapsuleButtonStyle())
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                if openedShortcuts {
                    Button {
                        router.shortcutTest = nil
                        if let url = Self.testURL(for: shortcutName) { openURL(url) }
                    } label: {
                        Label("Test it", systemImage: "play")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 0, trailing: 0))
                }
            } footer: {
                if openedShortcuts, router.shortcutTest == nil {
                    Text("Test it opens \(name), then comes back here to confirm it worked.")
                }
            }

            if let worked = router.shortcutTest {
                Section {
                    if worked {
                        Label("It works. Tap Done to add \(name).", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Label("Shortcuts couldn't run “\(shortcutName)”. Check the shortcut's name matches exactly, or change the name below.",
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                .sensoryFeedback(worked ? .success : .warning, trigger: worked)
            }

            Section {
                DisclosureGroup("Use a different shortcut name", isExpanded: $showName) {
                    TextField("Shortcut name", text: $shortcutName)
                        .autocorrectionDisabled()
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { router.shortcutTest = nil }
        .onChange(of: shortcutName) { router.shortcutTest = nil }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Skip") { onFinish(nil) }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { onFinish(shortcutName.trimmingCharacters(in: .whitespaces)) }
                    .fontWeight(.semibold)
                    .disabled(shortcutName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}
