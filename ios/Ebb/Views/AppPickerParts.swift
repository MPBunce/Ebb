//
//  AppPickerParts.swift
//  Ebb
//

import PhotosUI
import SwiftUI

/// One app the picker can offer: from Ebb's list of known apps, already added, or the App Store.
struct PickerApp: Identifiable, Hashable {
    var name: String
    var bundleID: String?
    /// The launch link. Nil means it opens through an "Open App" Shortcut.
    var scheme: String?
    var artworkURL: URL?
    var suggestsPause = false

    var id: String { bundleID?.lowercased() ?? "name:" + name.lowercased() }
    var needsShortcut: Bool { scheme == nil }
    var shortcutName: String { "Open \(name)" }

    init(_ app: CatalogApp) {
        name = app.name
        bundleID = app.bundleID
        scheme = app.scheme
        suggestsPause = app.suggestsPause
    }

    init(_ app: AppStoreSearchView.StoreApp, query: String) {
        name = app.shortName(matching: query)
        bundleID = app.bundleId
        scheme = AppCatalog.scheme(forBundleID: app.bundleId)
        artworkURL = app.artworkUrl100.flatMap(URL.init(string:))
    }

    init(_ target: LaunchTarget) {
        name = target.name
        bundleID = target.iconBundleID
        // Already set up, however it opens, so it never needs a new Shortcut.
        if case .urlScheme(let scheme) = target.method { self.scheme = scheme } else { scheme = "" }
    }

    func makeTarget() -> LaunchTarget {
        let method: LaunchTarget.Method = scheme.map { .urlScheme($0) } ?? .shortcut(shortcutName)
        return LaunchTarget(name: name, method: method, isMindful: suggestsPause, bundleID: bundleID)
    }
}

/// A full-width capsule in the text color, so it reads in every Ebb color theme
/// (the accent color is the text color, which makes the system prominent style unreadable).
struct CapsuleButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? Color(.systemBackground) : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Capsule().fill(isEnabled ? AnyShapeStyle(Color.primary) : AnyShapeStyle(.regularMaterial)))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

/// Whether an app in the picker can be added.
enum AppPickerStatus {
    case available
    /// Already where it would go; the text says where.
    case added(String)
    /// In Ebb, but not on this widget (or any widget).
    case unplaced

    var isAdded: Bool { if case .added = self { true } else { false } }
}

/// One app in the picker: icon, name, what happens if you add it, and a selection circle.
struct PickerRow: View {
    let app: PickerApp
    let status: AppPickerStatus
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                icon
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let detail {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                indicator
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(status.isAdded)
        .accessibilityAddTraits(isSelected || status.isAdded ? .isSelected : [])
    }

    @ViewBuilder
    private var icon: some View {
        if let artworkURL = app.artworkURL {
            AsyncImage(url: artworkURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.secondary.opacity(0.15)
            }
            .frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        } else {
            AppIconView(name: app.name, bundleID: app.bundleID, size: 40)
        }
    }

    private var detail: String? {
        switch status {
        case .added(let text): return text
        case .unplaced: return nil
        case .available: return app.needsShortcut ? "Opens with a quick Shortcut" : nil
        }
    }

    @ViewBuilder
    private var indicator: some View {
        if status.isAdded {
            Image(systemName: "checkmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
        } else {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isSelected ? Color.primary : Color.secondary.opacity(0.5))
                .contentTransition(.symbolEffect(.replace))
        }
    }
}
