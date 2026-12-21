//
//  AppearanceView.swift
//  Ebb
//
//  Background/text colors shared by the app and every widget, plus wallpapers in the
//  same color so the widgets blend into the Home Screen.
//

import Photos
import PhotosUI
import SwiftUI
import WidgetKit

struct AppearanceView: View {
    @AppStorage(AppGroup.Key.backgroundHex, store: AppGroup.defaults)
    private var backgroundHex = Appearance.defaultBackground
    @AppStorage(AppGroup.Key.textHex, store: AppGroup.defaults)
    private var textHex = Appearance.defaultText

    private var background: HexColor { HexColor(hex: backgroundHex) ?? HexColor(red: 0, green: 0, blue: 0) }
    private var text: HexColor { HexColor(hex: textHex) ?? HexColor(red: 1, green: 1, blue: 1) }

    var body: some View {
        Form {
            ScenesSection()
            ScreenMatchSection()

            Section {
                HStack(spacing: 16) {
                    ForEach(Appearance.wallpaperPresets) { preset in
                        WallpaperCard(
                            title: preset.name,
                            background: HexColor(hex: preset.background)!,
                            text: HexColor(hex: preset.text)!,
                            isSelected: backgroundHex == preset.background
                        ) {
                            apply(preset)
                        }
                    }
                    if !Appearance.wallpaperPresets.contains(where: { $0.background == backgroundHex }) {
                        WallpaperCard(title: "Your color", background: background, text: text, isSelected: true) {}
                    }
                }
                .padding(.vertical, 8)

                WallpaperSaveFlow(background: background)
            } header: {
                Text("Wallpaper")
            } footer: {
                Text("Because the wallpaper and widgets share one color, the widgets blend in and only the app names show. iPhone doesn't let apps change your wallpaper, so you set it from Photos.")
            }

            WallpaperMatchSection(background: background)

            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Appearance.presets) { preset in
                            Button {
                                apply(preset)
                            } label: {
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(HexColor(hex: preset.background)!.color)
                                        .overlay {
                                            Text("Aa")
                                                .font(.caption.weight(.medium))
                                                .foregroundStyle(HexColor(hex: preset.text)!.color)
                                        }
                                        .overlay {
                                            Circle().strokeBorder(
                                                backgroundHex == preset.background ? Color.accentColor : Color.secondary.opacity(0.3),
                                                lineWidth: backgroundHex == preset.background ? 2 : 1
                                            )
                                        }
                                        .frame(width: 48, height: 48)
                                    Text(preset.name)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }

                ColorPicker("Background", selection: colorBinding($backgroundHex), supportsOpacity: false)
                ColorPicker("Text", selection: colorBinding($textHex), supportsOpacity: false)
                Button("Pick a readable text color") {
                    textHex = background.isDark ? Appearance.defaultText : "#1F1D1A"
                }
            } header: {
                Text("Colors")
            } footer: {
                Text("Used by Ebb and all of its widgets. iOS doesn't allow see-through widgets, so matching colors is how they disappear into your wallpaper.")
            }
        }
        .navigationTitle("Colors & wallpaper")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: backgroundHex) { WidgetCenter.shared.reloadAllTimelines() }
        .onChange(of: textHex) { WidgetCenter.shared.reloadAllTimelines() }
    }

    private func apply(_ preset: ColorPreset) {
        if SceneWallpaper.current != nil { SceneRenderer.clear() }
        backgroundHex = preset.background
        textHex = preset.text
    }

    private func colorBinding(_ hex: Binding<String>) -> Binding<Color> {
        Binding {
            HexColor(hex: hex.wrappedValue)?.color ?? .black
        } set: { color in
            hex.wrappedValue = HexColor(color).hex
        }
    }
}
