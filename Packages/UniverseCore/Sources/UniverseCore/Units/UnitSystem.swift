import Foundation

/// The four measurement systems the supervising monitor can display.
public enum UnitSystem: String, CaseIterable, Codable, Identifiable, Sendable {
    case metric      // km / kg / K / atm
    case earth       // R⊕ / M⊕ / °C
    case jovian      // R_J / M_J / bar
    case solar       // R☉ / M☉ / °F

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .metric: return "Metric SI"
        case .earth: return "Earth-relative"
        case .jovian: return "Gas-Giant"
        case .solar: return "Stellar / Solar"
        }
    }

    public var shortTitle: String {
        switch self {
        case .metric: return "km·kg·K·atm"
        case .earth: return "R⊕·M⊕·°C"
        case .jovian: return "R_J·M_J·bar"
        case .solar: return "R☉·M☉·°F"
        }
    }

    /// Formats a diameter given in meters.
    public func diameter(_ meters: Double) -> String {
        switch self {
        case .metric: return UnitFormat.number(meters / 1000) + " km"
        case .earth: return UnitFormat.number(meters / (2 * Phys.earthRadius)) + " D⊕"
        case .jovian: return UnitFormat.number(meters / (2 * Phys.jupiterRadius)) + " D_J"
        case .solar: return UnitFormat.number(meters / (2 * Phys.sunRadius)) + " D☉"
        }
    }

    /// Formats a radius given in meters.
    public func radius(_ meters: Double) -> String {
        switch self {
        case .metric: return UnitFormat.number(meters / 1000) + " km"
        case .earth: return UnitFormat.number(meters / Phys.earthRadius) + " R⊕"
        case .jovian: return UnitFormat.number(meters / Phys.jupiterRadius) + " R_J"
        case .solar: return UnitFormat.number(meters / Phys.sunRadius) + " R☉"
        }
    }

    public func mass(_ kg: Double) -> String {
        switch self {
        case .metric: return UnitFormat.scientific(kg) + " kg"
        case .earth: return UnitFormat.number(kg / Phys.earthMass) + " M⊕"
        case .jovian: return UnitFormat.number(kg / Phys.jupiterMass) + " M_J"
        case .solar: return UnitFormat.number(kg / Phys.sunMass) + " M☉"
        }
    }

    public func temperature(_ kelvin: Double) -> String {
        switch self {
        case .metric, .jovian: return UnitFormat.number(kelvin) + " K"
        case .earth: return UnitFormat.number(kelvin - 273.15) + " °C"
        case .solar: return UnitFormat.number((kelvin - 273.15) * 9 / 5 + 32) + " °F"
        }
    }

    public func pressure(_ atm: Double) -> String {
        switch self {
        case .jovian: return UnitFormat.number(atm * 1.013_25) + " bar"
        default: return UnitFormat.number(atm) + " atm"
        }
    }

    public func gravity(_ ms2: Double) -> String {
        switch self {
        case .metric, .jovian: return UnitFormat.number(ms2) + " m/s²"
        case .earth, .solar: return UnitFormat.number(ms2 / 9.806_65) + " g"
        }
    }

    public func speed(_ ms: Double) -> String {
        UnitFormat.number(ms / 1000) + " km/s"
    }
}

public enum UnitFormat {
    /// Human-friendly number with 3–4 significant digits, switching to scientific for extremes.
    public static func number(_ v: Double) -> String {
        guard v.isFinite else { return "∞" }
        let a = abs(v)
        if a == 0 { return "0" }
        if a >= 1e7 || a < 1e-3 { return scientific(v) }
        if a >= 1000 { return String(format: "%.0f", v).groupedThousands }
        if a >= 100 { return String(format: "%.1f", v) }
        if a >= 1 { return String(format: "%.2f", v) }
        return String(format: "%.3f", v)
    }

    public static func scientific(_ v: Double) -> String {
        guard v.isFinite else { return "∞" }
        if v == 0 { return "0" }
        let e = Int(floor(log10(abs(v))))
        let m = v / pow(10, Double(e))
        return String(format: "%.2f×10", m) + superscript(e)
    }

    static func superscript(_ n: Int) -> String {
        let map: [Character: Character] = ["0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴",
                                           "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "-": "⁻"]
        return String(String(n).compactMap { map[$0] })
    }

    /// Formats a duration in seconds (sign preserved) using the most natural unit.
    public static func duration(_ seconds: Double) -> String {
        let a = abs(seconds)
        let sign = seconds < 0 ? "-" : ""
        if a < Phys.minute { return sign + String(format: "%.1f s", a) }
        if a < Phys.hour { return sign + String(format: "%.1f min", a / Phys.minute) }
        if a < Phys.day * 2 { return sign + String(format: "%.1f h", a / Phys.hour) }
        if a < Phys.year { return sign + String(format: "%.1f days", a / Phys.day) }
        return sign + number(a / Phys.year) + " yr"
    }
}

extension String {
    var groupedThousands: String {
        var digits = self
        var neg = false
        if digits.hasPrefix("-") { neg = true; digits.removeFirst() }
        var out = ""
        for (i, ch) in digits.reversed().enumerated() {
            if i > 0 && i % 3 == 0 { out.append(",") }
            out.append(ch)
        }
        return (neg ? "-" : "") + String(out.reversed())
    }
}
