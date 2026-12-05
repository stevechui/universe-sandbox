import CoreGraphics
import Foundation
import UniverseCore

/// 2.5D top-down camera with a floating origin: world positions are kept in Double meters and only
/// the difference to the camera center is converted to Float points, so extreme zooms stay stable.
struct Camera {
    /// World position (meters) at the center of the screen.
    var center = SIMD2<Double>(0, 0)
    /// Zoom factor. At 1× one AU spans `pointsPerAU` points.
    var zoom: Double = 0.45
    var viewSize = CGSize(width: 390, height: 844)

    static let pointsPerAU: Double = 140
    static let minZoom: Double = 0.000_01
    static let maxZoom: Double = 1_000
    /// True-scale mode allows zooming far enough to see planets at their real size.
    static let maxZoomTrueScale: Double = 10_000_000

    var metersPerPoint: Double { Phys.AU / (Camera.pointsPerAU * zoom) }

    func toScreen(_ p: Vec3) -> SIMD2<Float> {
        let dx = (p.x - center.x) / metersPerPoint
        let dy = (p.y - center.y) / metersPerPoint
        return SIMD2(Float(viewSize.width / 2 + dx), Float(viewSize.height / 2 - dy))
    }

    func toScreenPoint(_ p: Vec3) -> CGPoint {
        let s = toScreen(p)
        return CGPoint(x: CGFloat(s.x), y: CGFloat(s.y))
    }

    func toWorld(_ pt: CGPoint) -> Vec3 {
        let dx = (Double(pt.x) - viewSize.width / 2) * metersPerPoint
        let dy = (viewSize.height / 2 - Double(pt.y)) * metersPerPoint
        return Vec3(center.x + dx, center.y + dy, 0)
    }

    /// Converts a length in meters to points.
    func points(_ meters: Double) -> Double { meters / metersPerPoint }

    /// Zooms by `factor` keeping the world point under `anchor` fixed on screen.
    mutating func zoom(by factor: Double, around anchor: CGPoint, maxZoom: Double) {
        let before = toWorld(anchor)
        zoom = max(Camera.minZoom, min(maxZoom, zoom * factor))
        let after = toWorld(anchor)
        center.x += before.x - after.x
        center.y += before.y - after.y
    }

    mutating func pan(by translation: CGSize) {
        center.x -= Double(translation.width) * metersPerPoint
        center.y += Double(translation.height) * metersPerPoint
    }

    /// Parallax offset for the starfield (kept small to preserve Float precision).
    var parallax: SIMD2<Float> {
        let unit = Phys.AU / 400
        let x = (center.x / unit).truncatingRemainder(dividingBy: 200_000)
        let y = (center.y / unit).truncatingRemainder(dividingBy: 200_000)
        return SIMD2(Float(x), Float(-y))
    }

    var zoomLabel: String {
        if zoom >= 100 { return String(format: "%.0fx", zoom) }
        if zoom >= 1 { return String(format: "%.1fx", zoom) }
        if zoom >= 0.01 { return String(format: "%.3fx", zoom) }
        return String(format: "%.5fx", zoom)
    }
}
