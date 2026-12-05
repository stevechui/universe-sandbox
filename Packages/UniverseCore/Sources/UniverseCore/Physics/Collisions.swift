import Foundation

public struct CollisionEvent: Sendable {
    public var position: Vec3
    public var survivorID: UUID
    public var destroyedID: UUID
    public var survivorName: String
    public var destroyedName: String
    /// Kinetic energy of the impact in joules (relative frame).
    public var energy: Double
    /// Radius of the merged body (m), useful for FX scaling.
    public var radius: Double
}

public enum Collisions {
    /// Specific heat used to convert impact energy into a temperature rise (J/kg/K).
    static let specificHeat: Double = 1_000

    /// Detects overlapping pairs and merges them (the more massive body survives).
    /// Mass and momentum are conserved, radius grows as the cube root of summed volumes.
    public static func resolve(_ bodies: inout [Body]) -> [CollisionEvent] {
        var events: [CollisionEvent] = []
        var i = 0
        while i < bodies.count {
            var j = i + 1
            var merged = false
            while j < bodies.count {
                let d = simd_length_d(bodies[j].position - bodies[i].position)
                if d < bodies[i].radius + bodies[j].radius {
                    let (keep, lose) = bodies[i].mass >= bodies[j].mass ? (i, j) : (j, i)
                    events.append(merge(&bodies, keep: keep, lose: lose))
                    bodies.remove(at: lose)
                    merged = true
                    break
                }
                j += 1
            }
            if !merged { i += 1 }
        }
        return events
    }

    static func merge(_ bodies: inout [Body], keep: Int, lose: Int) -> CollisionEvent {
        let a = bodies[keep], b = bodies[lose]
        let m = a.mass + b.mass
        let mu = a.mass * b.mass / m
        let vrel = simd_length2_d(a.velocity - b.velocity)
        let energy = 0.5 * mu * vrel

        var s = a
        s.velocity = (a.velocity * a.mass + b.velocity * b.mass) / m
        s.position = (a.position * a.mass + b.position * b.mass) / m
        s.mass = m
        if a.kind == .blackHole {
            // Event horizon scales linearly with mass.
            s.radius = a.radius * m / a.mass
        } else {
            s.radius = cbrt(a.radius * a.radius * a.radius + b.radius * b.radius * b.radius)
        }
        // Mix composition by mass.
        var mix: [Int: Double] = [:]
        for (z, f) in a.composition.fractions { mix[z, default: 0] += f * a.mass / m }
        for (z, f) in b.composition.fractions { mix[z, default: 0] += f * b.mass / m }
        s.composition = Composition(mix)
        // Impact heating (capped so planets glow but do not explode numerically).
        if !a.kind.isLuminous && a.kind != .blackHole {
            let dT = min(6_000, energy / (m * specificHeat))
            s.temperature += dT
        }
        s.waterDepth = (a.waterDepth * a.mass + b.waterDepth * b.mass) / m
        s.similarity = max(0, a.similarity - 100 * b.mass / m - min(30, log10(max(1, energy)) / 2))
        s.recomputeLifeLikelihood()

        // Re-parent orphans.
        let lostID = b.id
        for k in bodies.indices where bodies[k].orbitParent == lostID { bodies[k].orbitParent = a.id }
        bodies[keep] = s
        return CollisionEvent(position: s.position, survivorID: a.id, destroyedID: b.id,
                              survivorName: a.name, destroyedName: b.name, energy: energy, radius: s.radius)
    }
}
