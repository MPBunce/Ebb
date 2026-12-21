//
//  SettingsPages.swift
//  Ebb
//

import SwiftUI
import WidgetKit

struct PauseSettingsView: View {
    @Environment(LauncherStore.self) private var store
    @AppStorage(PrefKey.pauseSeconds) private var pauseSeconds = 5
    @AppStorage(PrefKey.askWhy) private var askWhy = true

    var body: some View {
        Form {
            ExplainerHeader(icon: "hourglass", text: "Before a mindful app opens, Ebb shows a short breathing countdown. Most urges pass in a few seconds. Backing out is counted as time saved.")
            Section {
                Stepper("Pause for \(pauseSeconds) seconds", value: $pauseSeconds, in: 3...30)
                Toggle("Ask what it's for", isOn: $askWhy)
            } footer: {
                Text("Your answers show up in Insights, so you can see what you actually reach for your phone to do.")
            }
            Section {
                ForEach(store.targets.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) { target in
                    Toggle(target.name, isOn: Binding(
                        get: { target.isMindful },
                        set: { newValue in
                            var updated = target
                            updated.isMindful = newValue
                            store.update(updated)
                        }
                    ))
                }
            } header: {
                Text("Apps with a pause")
            } footer: {
                Text("Widget taps on these apps go through Ebb for the pause. All other apps open directly.")
            }
        }
        .navigationTitle("Mindful pause")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PrivacySettingsView: View {
    @Environment(LauncherStore.self) private var store
    @State private var confirmClear = false

    var body: some View {
        Form {
            ExplainerHeader(icon: "hand.raised", text: "Ebb has no accounts, no ads, no analytics, and no servers. Your apps, history, and settings are stored only on this iPhone.")
            Section {
                LabeledContent("Launch history", value: "\(store.events.count) entries")
                LabeledContent("Kept for", value: "\(LauncherStore.historyDays) days")
                Button("Clear launch history", role: .destructive) { confirmClear = true }
            } footer: {
                Text("History powers Insights. It only includes apps opened through Ebb itself, including mindful-pause apps opened from widgets.")
            }
            Section {
                Text("Screen Time blocking uses Apple's private tokens. Ebb can block the apps you pick, but it never learns which apps they are.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Screen Time")
            }
        }
        .navigationTitle("Privacy & data")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Clear all launch history?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear history", role: .destructive) { store.clearHistory() }
        }
    }
}
