//
//  WallpaperMatchSection.swift
//  Ebb
//

import Photos
import PhotosUI
import SwiftUI
import WidgetKit

/// The iPhone settings that can make widgets stand out from a matching wallpaper.
struct SeamlessTips: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("If you can still see widget edges", systemImage: "eye")
                .font(.subheadline.weight(.semibold))
            tip("Home Screen isn't blurred",
                "Settings › Wallpaper › Customize under the Home Screen › pick the photo itself, not Blur, Color, or Gradient.")
            tip("Widgets aren't tinted",
                "Long-press the Home Screen › Edit › Customize › choose Default or Dark. Clear and Tinted recolor widgets so they won't match.")
            tip("Dark Mode doesn't dim the wallpaper",
                "In Dark Mode iPhone can darken the wallpaper but not the widgets. Turn off Dark Appearance Dims Wallpaper in Settings › Wallpaper.")
            tip("Colors match exactly",
                "If you changed colors in Ebb, save the wallpaper again and reapply it. Widgets and wallpaper must be the same color.")
        }
    }

    private func tip(_ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "checkmark.circle")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.medium))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Measures a Home Screen screenshot and tunes the widgets so their edges disappear.
struct WallpaperMatchSection: View {
    let background: HexColor

    @State private var pickedItem: PhotosPickerItem?
    @State private var status: Status?
    @State private var tuned: HexColor

    enum Status: Equatable {
        case checking
        case perfect
        case corrected(Double)
        case failed(String)
    }

    init(background: HexColor) {
        self.background = background
        _tuned = State(initialValue: WidgetTuning.widgetColor(for: background))
    }

    var body: some View {
        Section {
            PhotosPicker(selection: $pickedItem, matching: .screenshots) {
                Label("Match widgets to my wallpaper", systemImage: "wand.and.stars")
            }
            .onChange(of: pickedItem) { _, item in
                guard let item else { return }
                Task { await analyze(item) }
            }

            if let status {
                switch status {
                case .checking:
                    ProgressView("Measuring…")
                case .perfect:
                    Label("Your widgets already match your wallpaper.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                case .corrected(let difference):
                    Label("Widgets were \(Int(difference.rounded())) step\(Int(difference.rounded()) == 1 ? "" : "s") off. They're adjusted now; check your Home Screen in a few seconds.",
                          systemImage: "checkmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(.green)
                case .failed(let message):
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                Text("Fine-tune widgets")
                Spacer()
                Button("Darker", systemImage: "minus") { nudge(-1) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                Text(offsetLabel)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 32)
                Button("Lighter", systemImage: "plus") { nudge(1) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
            }

            if tuned != background {
                Button("Reset widgets to the original color", role: .destructive) {
                    tuned = background
                    WidgetTuning.setWidgetColor(nil, for: background)
                    WidgetCenter.shared.reloadAllTimelines()
                    status = nil
                }
            }
        } header: {
            Text("Make it seamless")
        } footer: {
            Text("iPhone draws wallpapers slightly differently from widgets, most visibly with light colors. With Ebb's wallpaper set, take a screenshot of your Home Screen (side button + volume up) and choose it here. Ebb measures the difference and adjusts the widgets to match. Repeat if you can still see an edge.")
        }
    }

    private var offsetLabel: String {
        let steps = Int(((tuned.red + tuned.green + tuned.blue - background.red - background.green - background.blue) / 3 * 255).rounded())
        return steps == 0 ? "0" : (steps > 0 ? "+\(steps)" : "\(steps)")
    }

    private func nudge(_ steps: Int) {
        tuned = WallpaperMatcher.nudge(tuned, steps: steps)
        WidgetTuning.setWidgetColor(tuned, for: background)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func analyze(_ item: PhotosPickerItem) async {
        status = .checking
        defer { pickedItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data)?.cgImage
        else {
            status = .failed("Couldn't open that screenshot.")
            return
        }
        switch WallpaperMatcher.measure(image, base: background, widgetColor: tuned) {
        case .success(let measurement) where measurement.difference < 1:
            status = .perfect
        case .success(let measurement):
            tuned = WallpaperMatcher.widgetColor(current: tuned, measurement: measurement)
            WidgetTuning.setWidgetColor(tuned, for: background)
            WidgetCenter.shared.reloadAllTimelines()
            status = .corrected(measurement.difference)
        case .failure:
            status = .failed("Couldn't find Ebb's wallpaper in that screenshot. Set the wallpaper from Ebb first (same color as your widgets), then take the screenshot on your Home Screen.")
        }
    }
}
