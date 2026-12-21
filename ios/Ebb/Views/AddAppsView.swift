//
//  AddAppsView.swift
//  Ebb
//
//  The one place apps are added: search, pick, and they go straight onto a widget.
//  Also the manual link/Shortcut editor and the "Open App" Shortcut walkthrough.
//

import PhotosUI
import SwiftUI

/// Settings › Apps › Add apps, and a widget's Add apps: one sheet for adding apps everywhere.
struct AddAppsView: View {
    /// The app widget picked apps go on. Nil puts them on the first widgets with room.
    var widgetID: UUID?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AppPicker(widgetID: widgetID) { dismiss() }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
        }
    }
}
