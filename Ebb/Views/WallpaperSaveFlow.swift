//
//  WallpaperSaveFlow.swift
//  Ebb
//

import Photos
import PhotosUI
import SwiftUI
import WidgetKit

/// A phone-shaped preview of a wallpaper with widget text on it.
struct WallpaperCard: View {
    let title: String
    let background: HexColor
    let text: HexColor
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 14)
                    .fill(background.color)
                    .aspectRatio(9 / 19.5, contentMode: .fit)
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("9:41").font(.system(size: 20, weight: .thin))
                            Spacer().frame(height: 18)
                            ForEach(["Phone", "Messages", "Maps", "Music"], id: \.self) {
                                Text($0).font(.system(size: 10, weight: .light))
                            }
                        }
                        .foregroundStyle(text.color)
                        .padding(10)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(isSelected ? Color.accentColor : Color.secondary.opacity(0.3),
                                          lineWidth: isSelected ? 2 : 1)
                    }
                    .frame(height: 170)
                Text(title)
                    .font(.footnote)
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) wallpaper")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

enum Wallpaper {
    /// A solid wallpaper at the device's full resolution, in plain sRGB so it matches
    /// the widgets' color exactly.
    static func render(background: HexColor) -> UIImage {
        let screen = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen
        let size = screen?.nativeBounds.size ?? CGSize(width: 1206, height: 2622)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            background.uiColor.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    enum SaveResult: Equatable {
        case saved
        case denied
        case failed(String)
    }

    /// Saves a wallpaper in `background`'s color to the photo library. It's saved as a
    /// lossless PNG; compressed formats can shift a flat color just enough to show
    /// the widget edges.
    static func saveToPhotos(background: HexColor) async -> SaveResult {
        guard let png = render(background: background).pngData() else {
            return .failed("The wallpaper image couldn't be created.")
        }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let options = PHAssetResourceCreationOptions()
                options.originalFilename = "Ebb Wallpaper \(background.hex.dropFirst()).png"
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: options)
            }
            return .saved
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

/// Saves the matching wallpaper, then walks the user through setting it, since iOS
/// doesn't let apps change the wallpaper themselves.
struct WallpaperSaveFlow: View {
    @Environment(\.openURL) private var openURL
    let background: HexColor

    @State private var result: Wallpaper.SaveResult?
    @State private var isSaving = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                isSaving = true
                Task {
                    let outcome = await Wallpaper.saveToPhotos(background: background)
                    withAnimation { result = outcome }
                    isSaving = false
                }
            } label: {
                Label(isSaving ? "Saving…" : (result == .saved ? "Save again" : "Save wallpaper to Photos"),
                      systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
            .disabled(isSaving)

            switch result {
            case .saved:
                savedGuide
            case .denied:
                VStack(alignment: .leading, spacing: 8) {
                    Text("Ebb needs permission to add the wallpaper to Photos.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .font(.footnote.weight(.semibold))
                }
            case .failed(let reason):
                Text("Couldn't save the wallpaper. \(reason)")
                    .font(.footnote)
                    .foregroundStyle(.red)
            case nil:
                EmptyView()
            }
        }
        .buttonStyle(.borderless)
    }

    private var savedGuide: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Saved to Photos", systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.green)

            StepRow(number: 1, title: "Open the wallpaper",
                    detail: "In Photos it's the newest picture, at the bottom of your library.")
            StepRow(number: 2, title: "Tap Share › Use as Wallpaper",
                    detail: "Share is the square with an arrow, bottom left. Don't zoom or swipe to another look; keep it on Natural.")
            StepRow(number: 3, title: "Tap Add › Set as Wallpaper Pair",
                    detail: "Home and Lock Screens then match your widgets.")

            Button {
                if let url = URL(string: "photos-redirect://") { openURL(url) }
            } label: {
                Label("Open Photos", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(.primary)
            .foregroundStyle(Color(.systemBackground))

            Divider().padding(.vertical, 4)
            SeamlessTips()
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}
