//
//  WidgetPreview.swift
//  Ebb
//

import SwiftUI
import WidgetKit

/// A live preview of the Apps widget in the user's colors and style.
struct WidgetPreview: View {
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults) private var backgroundHex = Appearance.defaultBackground
    @AppStorage(AppGroup.Key.textHex, store: AppGroup.defaults) private var textHex = Appearance.defaultText
    @AppStorage(AppGroup.Key.listAlignment, store: AppGroup.defaults) private var alignment = ListAlignment.leading
    @AppStorage(AppGroup.Key.listTextSize, store: AppGroup.defaults) private var textSize = ListTextSize.medium
    @AppStorage(AppGroup.Key.typeface, store: AppGroup.defaults) private var typeface = Typeface.system

    let apps: [LaunchTarget]
    let label: String

    var body: some View {
        let background = HexColor(hex: backgroundHex)?.color ?? .black
        let text = HexColor(hex: textHex)?.color ?? .white

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("ebb")
                    .font(.system(size: 30, weight: .thin))
                Spacer()
                Text(label)
                    .font(.caption.weight(.medium))
                    .opacity(0.6)
            }

            VStack(alignment: alignment.horizontal, spacing: textSize.points * 0.38) {
                if apps.isEmpty {
                    Text("Your apps will appear here")
                        .font(.system(size: textSize.points, weight: .light))
                        .opacity(0.5)
                } else {
                    ForEach(apps.prefix(AppWidgetList.capacity)) { target in
                        Text(target.name)
                            .font(.system(size: textSize.points, weight: .light))
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: alignment.frame)
        }
        .fontDesign(typeface.design)
        .foregroundStyle(text)
        .padding(22)
        .background(RoundedRectangle(cornerRadius: 26).fill(background))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.secondary.opacity(0.25)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview of your Apps widget")
    }
}

/// Step-by-step instructions for adding Ebb's widgets to the Home Screen.
struct WidgetsGuideView: View {
    var body: some View {
        List {
            ExplainerHeader(icon: "square.grid.2x2", text: "The Apps widget is your new Home Screen: your apps as plain text, opening with one tap. Apps with a mindful pause go through Ebb first.")
            Section("Add the Apps widget") {
                StepRow(number: 1, title: "Clear a page",
                        detail: "Long-press the Home Screen, tap the page dots at the bottom, and keep one page checked. Your apps stay in the App Library.")
                StepRow(number: 2, title: "Add the widget",
                        detail: "Tap Edit › Add Widget, search for Ebb, and add the large Apps widget.")
                StepRow(number: 3, title: "Make it yours",
                        detail: "Long-press the widget › Edit Widget to choose its apps. Alignment and text size follow your Widget settings unless you change them there.")
            }
            Section("Extras") {
                StepRow(number: 4, title: "Add extras",
                        detail: "Clock, Year, Life, and Time Saved come in every size. Use a Spacer to leave calm, empty room between widgets.")
                StepRow(number: 5, title: "Lock Screen",
                        detail: "Add Open Ebb to your Lock Screen so Ebb is one tap away.")
                StepRow(number: 6, title: "Empty the Dock",
                        detail: "Drag apps out of the Dock for the calmest look.")
            }
        }
        .navigationTitle("How to add widgets")
        .navigationBarTitleDisplayMode(.inline)
    }
}
