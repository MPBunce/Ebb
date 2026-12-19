//
//  PlacementDetector.swift
//  Ebb
//

import Photos
import UIKit
import WidgetKit

/// Finds Ebb's measuring colors in a screenshot.
enum PlacementDetector {
    static func frames(in cg: CGImage, scale: CGFloat) -> [Int: CGRect] {
        let width = cg.width, height = cg.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
              let buf = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return [:] }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))

        /// The palette index a pixel belongs to, or -1.
        func label(_ x: Int, _ y: Int) -> Int {
            let i = (y * width + x) * 4
            let r = Double(buf[i]) / 255, g = Double(buf[i + 1]) / 255, b = Double(buf[i + 2]) / 255
            let mx = max(r, g, b), mn = min(r, g, b)
            guard mx > 0.45, (mx - mn) / mx > 0.55 else { return -1 }
            var hue: Double
            let d = mx - mn
            if mx == r { hue = ((g - b) / d).truncatingRemainder(dividingBy: 6) }
            else if mx == g { hue = (b - r) / d + 2 }
            else { hue = (r - g) / d + 4 }
            hue = (hue / 6 + 1).truncatingRemainder(dividingBy: 1)
            let count = Double(WidgetPlacement.palette.count)
            let nearest = (hue * count).rounded()
            guard abs(hue * count - nearest) < 0.3 else { return -1 }
            return Int(nearest) % WidgetPlacement.palette.count
        }

        // Label a coarse grid, then keep each color's largest connected patch.
        let step = 3
        let gw = width / step, gh = height / step
        var grid = [Int](repeating: -1, count: gw * gh)
        for gy in 0..<gh { for gx in 0..<gw { grid[gy * gw + gx] = label(gx * step, gy * step) } }
        var seen = [Bool](repeating: false, count: gw * gh)
        var best: [Int: (count: Int, minX: Int, maxX: Int, minY: Int, maxY: Int)] = [:]
        for start in 0..<(gw * gh) where grid[start] >= 0 && !seen[start] {
            let color = grid[start]
            var stack = [start]
            seen[start] = true
            var count = 0, minX = Int.max, maxX = 0, minY = Int.max, maxY = 0
            while let p = stack.popLast() {
                count += 1
                let x = p % gw, y = p / gw
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < gw && ny < gh {
                    let q = ny * gw + nx
                    if !seen[q] && grid[q] == color { seen[q] = true; stack.append(q) }
                }
            }
            if count > (best[color]?.count ?? 0) { best[color] = (count, minX, maxX, minY, maxY) }
        }

        // Widgets are at least ~140 points across; app icons and dots are much smaller.
        let minSide = Int(140 * scale) / step
        var result: [Int: CGRect] = [:]
        for (color, patch) in best where patch.maxX - patch.minX >= minSide && patch.maxY - patch.minY >= minSide {
            // Exact edges, at full resolution, along lines a quarter of the way in (clear of the
            // rounded corners and the label in the middle).
            let x0 = patch.minX * step, x1 = patch.maxX * step, y0 = patch.minY * step, y1 = patch.maxY * step
            let rowY = y0 + (y1 - y0) / 4, colX = x0 + (x1 - x0) / 4
            func edge(_ range: [Int], _ hit: (Int) -> Bool) -> Int? { range.first(where: hit) }
            let left = edge(Array(max(0, x0 - step * 2)...x1)) { label($0, rowY) == color } ?? x0
            let right = edge(Array((x0...min(width - 1, x1 + step * 2)).reversed())) { label($0, rowY) == color } ?? x1
            let top = edge(Array(max(0, y0 - step * 2)...y1)) { label(colX, $0) == color } ?? y0
            let bottom = edge(Array((y0...min(height - 1, y1 + step * 2)).reversed())) { label(colX, $0) == color } ?? y1
            result[color] = CGRect(x: CGFloat(left) / scale, y: CGFloat(top) / scale,
                                   width: CGFloat(right - left + 1) / scale, height: CGFloat(bottom - top + 1) / scale)
        }
        return result
    }
}

/// iOS 26 lays a soft white sheen over the top of every widget (measured on the Home Screen:
/// about 10% white over the top tenth, fading out by 60% of the height, the same shape at every
/// size). Slices are darkened by that much beforehand, so once iOS adds it back they match the
/// wallpaper behind them.
enum WidgetSheen {
    /// (fraction of the widget's height from the top, white alpha iOS adds there)
    static let profile: [(Double, Double)] = [
        (0, 0.10), (0.083, 0.10), (0.125, 0.093), (0.167, 0.083), (0.223, 0.070), (0.278, 0.057),
        (0.362, 0.038), (0.445, 0.023), (0.557, 0.0097), (0.696, 0.0018), (0.8, 0),
    ]

    static func alpha(at t: Double) -> Double {
        guard let upper = profile.firstIndex(where: { $0.0 >= t }) else { return 0 }
        if upper == 0 { return profile[0].1 }
        let (t0, a0) = profile[upper - 1], (t1, a1) = profile[upper]
        return a0 + (a1 - a0) * (t - t0) / (t1 - t0)
    }

    /// The slice with the sheen taken out, so iOS putting it back lands on the original colors.
    static func compensated(_ image: CGImage) -> CGImage? {
        let width = image.width, height = image.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
              let buffer = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        for row in 0..<height {
            // Bitmap rows run top to bottom in memory.
            let a = alpha(at: (Double(row) + 0.5) / Double(height))
            guard a > 0.0005 else { continue }
            let offset = row * width * 4
            for i in stride(from: offset, to: offset + width * 4, by: 4) {
                for c in 0..<3 {
                    let value = (Double(buffer[i + c]) - a * 255) / (1 - a)
                    buffer[i + c] = UInt8(max(0, min(255, value.rounded())))
                }
            }
        }
        return context.makeImage()
    }
}
