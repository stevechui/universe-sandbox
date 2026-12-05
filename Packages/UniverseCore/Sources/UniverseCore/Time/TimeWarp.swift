import Foundation

/// Bipolar time-warp slider mapping.
///
/// Slider position `p ∈ [-1, 1]`:
/// - `|p| ≤ fineZone`: linear "fine seconds" zone, 0 → ±1 sec/second.
/// - `p > fineZone`: logarithmic from 1 sec/s to +300,000 yrs/s.
/// - `p < -fineZone`: logarithmic from -1 sec/s to -30,000 yrs/s.
public enum TimeWarp {
    public static let maxForward: Double = 300_000 * Phys.year
    public static let maxReverse: Double = -30_000 * Phys.year
    public static let fineZone: Double = 0.12

    public static func rate(forSlider p: Double) -> Double {
        let p = max(-1, min(1, p))
        let a = abs(p)
        if a <= fineZone { return p / fineZone }
        let t = (a - fineZone) / (1 - fineZone)
        let maxMag = p > 0 ? maxForward : -maxReverse
        let mag = pow(10, t * log10(maxMag))
        return p > 0 ? mag : -mag
    }

    public static func slider(forRate r: Double) -> Double {
        let a = abs(r)
        if a <= 1 { return r * fineZone }
        let maxMag = r > 0 ? maxForward : -maxReverse
        let t = min(1, log10(a) / log10(maxMag))
        let p = fineZone + t * (1 - fineZone)
        return r > 0 ? p : -p
    }

    public enum DisplayUnit: String, CaseIterable, Identifiable, Sendable {
        case auto, seconds, minutes, hours, days, years
        public var id: String { rawValue }
        public var title: String {
            switch self {
            case .auto: return "Auto"
            case .seconds: return "sec/second"
            case .minutes: return "min/second"
            case .hours: return "hrs/second"
            case .days: return "days/second"
            case .years: return "yrs/second"
            }
        }
        var seconds: Double {
            switch self {
            case .auto, .seconds: return 1
            case .minutes: return Phys.minute
            case .hours: return Phys.hour
            case .days: return Phys.day
            case .years: return Phys.year
            }
        }
    }

    /// e.g. "1.00 sec/second", "-30,000 yrs/second", "0.00 sec/second (Paused)".
    public static func format(_ rate: Double, unit: DisplayUnit = .auto) -> String {
        if rate == 0 { return "0.00 sec/second (Paused)" }
        var u = unit
        if u == .auto {
            let a = abs(rate)
            if a >= Phys.year { u = .years }
            else if a >= Phys.day { u = .days }
            else if a >= Phys.hour { u = .hours }
            else if a >= Phys.minute { u = .minutes }
            else { u = .seconds }
        }
        let v = rate / u.seconds
        let num: String
        if abs(v) >= 1000 { num = String(format: "%.0f", v).groupedThousands }
        else if abs(v) >= 0.01 { num = String(format: "%.2f", v) }
        else { num = UnitFormat.scientific(v) }
        let suffix = rate == 1 ? " (Real-Time)" : ""
        return "\(num) \(u.title)\(suffix)"
    }

    /// One-click preset buttons.
    public struct Preset: Identifiable, Sendable {
        public let label: String
        public let rate: Double
        public var id: String { label }
    }

    public static let presets: [Preset] = [
        Preset(label: "-30kyr", rate: maxReverse),
        Preset(label: "-1s", rate: -1),
        Preset(label: "0s", rate: 0),
        Preset(label: "1s", rate: 1),
        Preset(label: "+1s", rate: 1),   // nudges by +1 sec/s (handled by caller as increment)
        Preset(label: "1m", rate: Phys.minute),
        Preset(label: "1h", rate: Phys.hour),
        Preset(label: "1d", rate: Phys.day),
        Preset(label: "1yr", rate: Phys.year),
        Preset(label: "+300kyr", rate: maxForward)
    ]
}
