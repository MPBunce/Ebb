//
//  WidgetStyle.swift
//  Ebb
//

import AppIntents
import SwiftUI
import UIKit
import WidgetKit

struct EbbWidgetStyle: ViewModifier {
    @Environment(\.widgetFamily) private var family
    let spot: WidgetSpot?
    let identity: String

    private var placementKey: String? {
        WidgetSize(family).map { WidgetPlacement.key(identity: identity, size: $0) }
    }

    private var sceneSlice: UIImage? {
        guard let size = WidgetSize(family) else { return nil }
        if let key = placementKey, let data = WidgetPlacement.measuredSlice(for: key) {
            return UIImage(data: data)
        }
        guard let spot, let data = SceneSlices.data(for: size, at: spot) else { return nil }
        return UIImage(data: data)
    }

    func body(content: Content) -> some View {
        let isAccessory = [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains(family)
        if isAccessory {
            // Lock Screen widgets are tinted by the system.
            content.containerBackground(.clear, for: .widget)
        } else if WidgetPlacement.isMeasuring, let key = placementKey {
            // A solid color Ebb can find in a screenshot of the Home Screen.
            let c = WidgetPlacement.palette[WidgetPlacement.colorIndex(for: key)]
            VStack(spacing: 6) {
                Image(systemName: "viewfinder")
                Text("Measuring")
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(.black.opacity(0.35))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .containerBackground(Color(.sRGB, red: c.red, green: c.green, blue: c.blue), for: .widget)
        } else if let slice = sceneSlice {
            content
                .fontDesign(WidgetStyle.typeface.design)
                .foregroundStyle(Appearance.text.color)
                .containerBackground(for: .widget) {
                    Image(uiImage: slice)
                        .resizable()
                }
        } else {
            content
                .fontDesign(WidgetStyle.typeface.design)
                .foregroundStyle(Appearance.text.color)
                .containerBackground(Appearance.widgetBackground.color, for: .widget)
        }
    }
}

extension WidgetSize {
    init?(_ family: WidgetFamily) {
        switch family {
        case .systemSmall: self = .small
        case .systemMedium: self = .medium
        case .systemLarge: self = .large
        default: return nil
        }
    }
}

/// Edit Widget › Row: which icon row the widget's top edge sits on. Only matters with a
/// scene wallpaper, where it picks the slice of the picture behind the widget.
enum WidgetRowOption: String, AppEnum {
    case row1, row2, row3, row4, row5

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Row"
    static let caseDisplayRepresentations: [WidgetRowOption: DisplayRepresentation] = [
        .row1: "Top", .row2: "2nd row", .row3: "3rd row", .row4: "4th row", .row5: "5th row",
    ]

    var index: Int {
        switch self {
        case .row1: 0
        case .row2: 1
        case .row3: 2
        case .row4: 3
        case .row5: 4
        }
    }
}

/// Edit Widget › Side, for small widgets on a scene wallpaper.
enum WidgetSideOption: String, AppEnum {
    case left, right

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Side"
    static let caseDisplayRepresentations: [WidgetSideOption: DisplayRepresentation] = [
        .left: "Left", .right: "Right",
    ]
}

extension WidgetSpot {
    init(row: WidgetRowOption, side: WidgetSideOption) {
        self.init(row: row.index, right: side == .right)
    }
}

/// For widgets with no other options: just where they sit, for scene wallpapers.
struct PositionIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Position"
    static let description = IntentDescription("Where this widget sits, so it matches a scene wallpaper.")

    @Parameter(title: "Row", default: .row1)
    var row: WidgetRowOption

    @Parameter(title: "Side", default: .left)
    var side: WidgetSideOption

    var spot: WidgetSpot { WidgetSpot(row: row, side: side) }
}

extension View {
    /// Ebb's colors from shared settings, so widgets blend into a matching wallpaper. With a
    /// scene wallpaper the widget draws the slice of the picture behind it: the spot Ebb
    /// measured from a screenshot if it has one, else `spot` from Edit Widget.
    /// `identity` tells this widget apart from others of the same size (kind and settings).
    func ebbWidgetStyle(spot: WidgetSpot? = nil, identity: String = "") -> some View {
        modifier(EbbWidgetStyle(spot: spot, identity: identity))
    }
}
