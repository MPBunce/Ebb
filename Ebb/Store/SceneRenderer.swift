//
//  SceneRenderer.swift
//  Ebb
//
//  Draws the scene wallpapers at the screen's exact size, and cuts the slice behind every
//  spot a widget can occupy so the widgets blend into the picture.
//

import Photos
import UIKit
import WidgetKit

enum SceneRenderer {
    // MARK: Applying

    /// Renders `scene` for this iPhone, saves the widget slices, and makes it the active look.
    @discardableResult
    static func apply(_ scene: SceneWallpaper, layout: IconLayout) -> UIImage {
        let (points, scale) = screenSize()
        let image = render(scene, size: CGSize(width: points.width * scale, height: points.height * scale))
        writeSlices(of: image, scale: scale, points: points, layout: layout)
        if let cg = image.cgImage { saveSource(cg) }
        SceneSlices.fromScreenshot = false
        SceneWallpaper.current = scene
        IconLayout.current = layout
        AppGroup.defaults.set(scene.baseHex, forKey: AppGroup.Key.backgroundHex)
        AppGroup.defaults.set(scene.textHex, forKey: AppGroup.Key.textHex)
        WidgetCenter.shared.reloadAllTimelines()
        return image
    }

    enum MatchError: Error, Equatable {
        case wrongSize(expected: CGSize, got: CGSize)
        case unreadable
        case looksBusy
    }

    /// Cuts the widget slices from a screenshot of an empty Home Screen page, so widgets
    /// match the wallpaper exactly as iOS shows it.
    static func matchScreenshot(_ image: UIImage, layout: IconLayout) -> Result<Void, MatchError> {
        let (points, scale) = screenSize()
        guard let cg = image.cgImage else { return .failure(.unreadable) }
        let expected = CGSize(width: points.width * scale, height: points.height * scale)
        let got = CGSize(width: cg.width, height: cg.height)
        guard abs(got.width - expected.width) < 2, abs(got.height - expected.height) < 2 else {
            return .failure(.wrongSize(expected: expected, got: got))
        }
        if looksBusy(cg, points: points, scale: scale, layout: layout) { return .failure(.looksBusy) }
        writeSlices(of: UIImage(cgImage: cg), scale: scale, points: points, layout: layout)
        saveSource(cg)
        SceneSlices.fromScreenshot = true
        IconLayout.current = layout
        WidgetCenter.shared.reloadAllTimelines()
        return .success(())
    }

    /// True when the widget area has hard edges (icons or widgets left on the page), which
    /// would end up baked into the widgets.
    private static func looksBusy(_ cg: CGImage, points: CGSize, scale: CGFloat, layout: IconLayout) -> Bool {
        let grid = HomeGrid.for(screenWidth: points.width, height: points.height, layout: layout)
        let area = grid.frame(.large, at: WidgetSpot(row: 0, right: false))
            .union(grid.frame(.large, at: WidgetSpot(row: 2, right: false)))
        let w = 60, h = 130
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
              let crop = cg.cropping(to: CGRect(x: area.minX * scale, y: area.minY * scale,
                                                width: area.width * scale, height: area.height * scale)),
              let buf = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return false }
        ctx.interpolationQuality = .medium
        ctx.draw(crop, in: CGRect(x: 0, y: 0, width: w, height: h))
        // Count sharp jumps between neighbouring samples; wallpapers are smooth at this scale.
        var jumps = 0
        for y in 0..<h {
            for x in 1..<w {
                let i = (y * w + x) * 4, j = i - 4
                let d = abs(Int(buf[i]) - Int(buf[j])) + abs(Int(buf[i + 1]) - Int(buf[j + 1])) + abs(Int(buf[i + 2]) - Int(buf[j + 2]))
                if d > 120 { jumps += 1 }
            }
        }
        return jumps > w * h / 40
    }

    // MARK: Measured placement

    /// The wallpaper image slices are cut from, kept so measured slices can be re-cut.
    private static var sourceURL: URL? { SceneSlices.folder?.appendingPathComponent("source.png") }

    private static func saveSource(_ cg: CGImage) {
        guard let url = sourceURL, let data = UIImage(cgImage: cg).pngData() else { return }
        try? data.write(to: url)
        cutMeasuredSlices()
    }

    /// Turns on measuring: every Ebb widget fills with its own bright color.
    static func startMeasuring() {
        WidgetPlacement.isMeasuring = true
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func stopMeasuring() {
        WidgetPlacement.isMeasuring = false
        WidgetCenter.shared.reloadAllTimelines()
    }

    enum MeasureError: Error, Equatable {
        case wrongSize, noWidgetsFound, unreadable
    }

    /// Finds the measuring colors in a Home Screen screenshot and saves each widget's frame.
    /// Returns how many widgets were found.
    static func measure(_ image: UIImage) -> Result<Int, MeasureError> {
        let (points, scale) = screenSize()
        guard let cg = image.cgImage else { return .failure(.unreadable) }
        guard abs(CGFloat(cg.width) - points.width * scale) < 2, abs(CGFloat(cg.height) - points.height * scale) < 2 else {
            return .failure(.wrongSize)
        }
        var found = PlacementDetector.frames(in: cg, scale: scale)
        guard !found.isEmpty else { return .failure(.noWidgetsFound) }
        // iOS outlines widgets with a thin highlight that hides their outermost pixels, so
        // snap each one to the exact grid frame it sits on (which also tells us the icon size).
        found = found.mapValues { snapToGrid($0, points: points) }
        WidgetPlacement.frames = found
        stopMeasuring()
        cutMeasuredSlices()
        return .success(found.count)
    }

    private static func snapToGrid(_ frame: CGRect, points: CGSize) -> CGRect {
        var best: (error: CGFloat, frame: CGRect)?
        for layout in IconLayout.allCases {
            let grid = HomeGrid.for(screenWidth: points.width, height: points.height, layout: layout)
            for size in WidgetSize.allCases {
                for row in size.startRows {
                    for right in size == .small ? [false, true] : [false] {
                        let candidate = grid.frame(size, at: WidgetSpot(row: row, right: right))
                        let error = max(abs(candidate.minX - frame.minX), abs(candidate.maxX - frame.maxX),
                                        abs(candidate.minY - frame.minY), abs(candidate.maxY - frame.maxY))
                        if error < (best?.error ?? .infinity) { best = (error, candidate) }
                    }
                }
            }
        }
        if let best, best.error <= 4 { return best.frame }
        // Not on a known grid (an iPhone Ebb hasn't been measured on): pad by the outline.
        return frame.insetBy(dx: -0.7, dy: -0.7)
    }

    /// Cuts a slice of the wallpaper for every measured widget.
    static func cutMeasuredSlices() {
        guard let url = sourceURL, let data = try? Data(contentsOf: url),
              let cg = UIImage(data: data)?.cgImage, let folder = SceneSlices.folder else { return }
        let scale = screenSize().scale
        if let old = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            for file in old where file.lastPathComponent.hasPrefix("measured-") { try? FileManager.default.removeItem(at: file) }
        }
        for (index, frame) in WidgetPlacement.frames {
            let pixels = CGRect(x: (frame.minX * scale).rounded(), y: (frame.minY * scale).rounded(),
                                width: (frame.width * scale).rounded(), height: (frame.height * scale).rounded())
            guard let crop = cg.cropping(to: pixels), let slice = WidgetSheen.compensated(crop),
                  let png = UIImage(cgImage: slice).pngData(), let out = SceneSlices.measuredURL(index) else { continue }
            try? png.write(to: out)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Back to a flat color.
    static func clear() {
        SceneWallpaper.current = nil
        SceneSlices.fromScreenshot = false
        if let folder = SceneSlices.folder { try? FileManager.default.removeItem(at: folder) }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Re-cuts the slices, e.g. after changing the icon size.
    static func refreshSlices() {
        // Slices from a screenshot can't be re-cut without it; keep them.
        guard let scene = SceneWallpaper.current, !SceneSlices.fromScreenshot else { return }
        apply(scene, layout: IconLayout.current)
    }

    static func screenSize() -> (points: CGSize, scale: CGFloat) {
        let screen = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen
        let points = screen?.bounds.size ?? CGSize(width: 402, height: 874)
        return (points, screen?.scale ?? 3)
    }

    private static func writeSlices(of image: UIImage, scale: CGFloat, points: CGSize, layout: IconLayout) {
        guard let folder = SceneSlices.folder, let cg = image.cgImage else { return }
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let grid = HomeGrid.for(screenWidth: points.width, height: points.height, layout: layout)
        for size in WidgetSize.allCases {
            for row in size.startRows {
                for right in size == .small ? [false, true] : [false] {
                    let spot = WidgetSpot(row: row, right: right)
                    let frame = grid.frame(size, at: spot)
                    // Rounded to the widget's own pixel size, so iOS draws the slice 1:1 with no
                    // resampling blur (which would soften fine detail and show the edges).
                    let pixels = CGRect(x: (frame.minX * scale).rounded(), y: (frame.minY * scale).rounded(),
                                        width: (frame.width * scale).rounded(), height: (frame.height * scale).rounded())
                    guard let crop = cg.cropping(to: pixels),
                          let slice = WidgetSheen.compensated(crop),
                          let data = UIImage(cgImage: slice).pngData(),
                          let url = SceneSlices.url(for: size, at: spot) else { continue }
                    try? data.write(to: url)
                }
            }
        }
    }

    static func saveToPhotos(_ image: UIImage, name: String) async -> Wallpaper.SaveResult {
        guard let png = image.pngData() else { return .failed("The wallpaper image couldn't be created.") }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let options = PHAssetResourceCreationOptions()
                options.originalFilename = "Ebb \(name).png"
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: options)
            }
            return .saved
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    // MARK: Drawing

    static func render(_ scene: SceneWallpaper, size: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let painter = Painter(cg: context.cgContext, size: size)
            switch scene {
            case .night: painter.night()
            case .dusk: painter.dusk()
            case .aurora: painter.aurora()
            case .forest: painter.forest()
            case .dunes: painter.dunes()
            }
        }
    }

    /// A small preview of a scene for the picker.
    static func thumbnail(_ scene: SceneWallpaper) -> UIImage {
        render(scene, size: CGSize(width: 240, height: 520))
    }
}
