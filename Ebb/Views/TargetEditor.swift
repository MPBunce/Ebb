//
//  TargetEditor.swift
//  Ebb
//

import PhotosUI
import SwiftUI

/// Create or edit a launch target.
struct TargetEditor: View {
    enum Kind: String, CaseIterable, Identifiable {
        case urlScheme = "URL scheme"
        case shortcut = "Shortcut"
        case website = "Website"
        var id: Self { self }
    }

    @Environment(LauncherStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let original: LaunchTarget?
    /// A new app goes straight onto this app widget, when set.
    var widgetID: UUID?
    @State private var name: String
    @State private var kind: Kind
    @State private var value: String
    @State private var isMindful: Bool
    @State private var isHidden: Bool

    init(target: LaunchTarget?, widgetID: UUID? = nil) {
        original = target
        self.widgetID = widgetID
        _name = State(initialValue: target?.name ?? "")
        _isMindful = State(initialValue: target?.isMindful ?? false)
        _isHidden = State(initialValue: target?.isHidden ?? false)
        switch target?.method {
        case .urlScheme(let scheme)?:
            _kind = State(initialValue: .urlScheme); _value = State(initialValue: scheme)
        case .shortcut(let shortcut)?:
            _kind = State(initialValue: .shortcut); _value = State(initialValue: shortcut)
        case .website(let address)?:
            _kind = State(initialValue: .website); _value = State(initialValue: address)
        case nil:
            _kind = State(initialValue: .shortcut); _value = State(initialValue: "")
        }
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }
    private var trimmedValue: String { value.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name)
            }
            Section {
                Picker("Open with", selection: $kind) {
                    ForEach(Kind.allCases) { Text($0.rawValue).tag($0) }
                }
                TextField(placeholder, text: $value)
                    .textInputAutocapitalization(kind == .shortcut ? .sentences : .never)
                    .autocorrectionDisabled()
                    .keyboardType(kind == .shortcut ? .default : .URL)
            } footer: {
                Text(help)
            }
            Section {
                Toggle("Mindful pause", isOn: $isMindful)
                Toggle("Hide from list", isOn: $isHidden)
            } footer: {
                Text("Hidden apps only show up when you search for them.")
            }
            if let original {
                Section {
                    Button("Test link") { store.open(makeTarget(id: original.id), intention: nil) }
                    Button("Delete", role: .destructive) {
                        store.remove(original)
                        dismiss()
                    }
                }
            }
        }
        .navigationTitle(original == nil ? "New app" : "Edit app")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save") {
                    var target = makeTarget(id: original?.id ?? UUID())
                    if original == nil {
                        // Adding an app Ebb already has updates how it opens instead of adding it twice.
                        if let match = store.existing(name: target.name, bundleID: nil) {
                            target.id = match.id
                            target.bundleID = match.bundleID
                            store.update(target)
                        } else {
                            store.add(target)
                        }
                        if let widgetID {
                            if store.lists.first(where: { $0.id == widgetID })?.appIDs.contains(target.id) == false {
                                store.toggle(target.id, in: widgetID)
                            }
                        } else {
                            store.addToFirstOpenList(target.id)
                        }
                    } else {
                        store.update(target)
                    }
                    dismiss()
                }
                .disabled(trimmedName.isEmpty || trimmedValue.isEmpty)
            }
        }
    }

    private func makeTarget(id: UUID) -> LaunchTarget {
        let method: LaunchTarget.Method = switch kind {
        case .urlScheme: .urlScheme(trimmedValue)
        case .shortcut: .shortcut(trimmedValue)
        case .website: .website(trimmedValue)
        }
        return LaunchTarget(id: id, name: trimmedName, method: method,
                            isMindful: isMindful, isHidden: isHidden, bundleID: original?.bundleID)
    }

    private var placeholder: String {
        switch kind {
        case .urlScheme: "e.g. spotify://"
        case .shortcut: "Shortcut name, e.g. Open Camera"
        case .website: "e.g. news.ycombinator.com"
        }
    }

    private var help: String {
        switch kind {
        case .urlScheme:
            "Opens the app directly. Many apps publish a scheme, but some don't."
        case .shortcut:
            "Works for any app. In Shortcuts, create a shortcut with the “Open App” action and enter its exact name here. Shortcuts may briefly flash on screen."
        case .website:
            "Opens in your default browser. Handy for using a site instead of its app."
        }
    }
}
