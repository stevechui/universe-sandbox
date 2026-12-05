import Foundation

public enum Thermal {
    /// Cooling time constant for a body (simulated seconds). Larger bodies hold heat longer.
    public static func coolingTimescale(_ b: Body) -> Double {
        Phys.day * max(0.2, min(50, b.radius / Phys.earthRadius))
    }

    /// Relaxes current temperature towards the equilibrium temperature using simulated time.
    /// Cooling depends on |simDt| so it also proceeds while time runs in reverse.
    /// Ocean evaporation uses real time so the laser's effect is visible at any warp.
    public static func step(_ b: inout Body, simDt: Double, realDt: Double) {
        let tau = coolingTimescale(b)
        let k = 1 - exp(-abs(simDt) / tau)
        b.temperature += (b.baseTemperature - b.temperature) * k

        guard !b.kind.isGaseous else { return }
        if b.temperature > 373, b.waterDepth > 0 {
            let rate = (b.temperature - 373) * 2 // meters per real second
            b.waterDepth = max(0, b.waterDepth - rate * realDt - (b.temperature - 373) * 1e-4 * abs(simDt))
            b.pressure += rate * realDt * 1e-4  // steam thickens the atmosphere
        } else if b.temperature < 373, b.waterDepth < b.baseWaterDepth {
            // Water recondenses as the planet cools.
            b.waterDepth += (b.baseWaterDepth - b.waterDepth) * k
        }
    }

    /// Laser heating: `intensity` in 0...1 for `realDt` seconds. Smaller bodies heat faster.
    public static func heat(_ b: inout Body, intensity: Double, realDt: Double) {
        guard b.kind != .blackHole else { return }
        let sizeFactor = max(0.05, min(5, Phys.earthRadius / b.radius))
        b.temperature += intensity * 450 * sizeFactor * realDt
        b.temperature = min(b.temperature, 60_000)
    }
}
