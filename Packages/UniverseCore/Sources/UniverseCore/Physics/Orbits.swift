import Foundation

public enum Orbits {
    /// For each body, the index of the body whose Hill sphere it lies in most tightly (nil = root).
    public static func hillHierarchy(_ bodies: [Body]) -> [Int?] {
        let order = bodies.indices.sorted { bodies[$0].mass > bodies[$1].mass }
        var parent = [Int?](repeating: nil, count: bodies.count)
        var hill = [Double](repeating: .infinity, count: bodies.count)
        var processed: [Int] = []
        for i in order {
            var best: Int? = nil
            var bestHill = Double.infinity
            for j in processed where bodies[j].mass > bodies[i].mass {
                let d = simd_length_d(bodies[i].position - bodies[j].position)
                if d < hill[j] && (best == nil || hill[j] < bestHill) {
                    best = j
                    bestHill = hill[j]
                }
            }
            parent[i] = best
            if let p = best {
                let d = simd_length_d(bodies[i].position - bodies[p].position)
                hill[i] = d * cbrt(bodies[i].mass / (3 * bodies[p].mass))
            }
            processed.append(i)
        }
        return parent
    }

    /// The body that should be treated as `index`'s orbital primary (Hill hierarchy).
    public static func dominantAttractor(of index: Int, in bodies: [Body]) -> Int? {
        hillHierarchy(bodies)[index]
    }

    /// The dominant attractor for an arbitrary point (used when spawning).
    public static func dominantAttractor(at point: Vec3, mass: Double, in bodies: [Body]) -> Int? {
        let probe = Body(name: "probe", kind: .asteroid, mass: mass, radius: 1, position: point)
        let all = bodies + [probe]
        return hillHierarchy(all)[all.count - 1]
    }

    /// Velocity for a circular orbit of a body at `position` around `parent` (counter-clockwise in the XY plane).
    public static func circularVelocity(position: Vec3, mass: Double, around parent: Body) -> Vec3 {
        let rel = position - parent.position
        let r = simd_length_d(rel)
        guard r > 0 else { return parent.velocity }
        let v = (Phys.G * (parent.mass + mass) / r).squareRoot()
        let tangent = Vec3(-rel.y, rel.x, 0) / max(1e-12, (rel.x * rel.x + rel.y * rel.y).squareRoot())
        return parent.velocity + tangent * v
    }

    /// Places `child` on an orbit around `parent` at `distance` with optional eccentricity
    /// (child starts at periapsis) and angle in the XY plane.
    public static func place(_ child: inout Body, around parent: Body, distance: Double,
                             eccentricity e: Double = 0, angle: Double = 0, retrograde: Bool = false) {
        let dir = Vec3(cos(angle), sin(angle), 0)
        child.position = parent.position + dir * distance
        let mu = Phys.G * (parent.mass + child.mass)
        // Vis-viva at periapsis for semi-major axis a = rp / (1 - e).
        let a = distance / (1 - e)
        let v = (mu * (2 / distance - 1 / a)).squareRoot()
        var tangent = Vec3(-dir.y, dir.x, 0)
        if retrograde { tangent = -tangent }
        child.velocity = parent.velocity + tangent * v
        child.orbitParent = parent.id
    }

    /// Orbital period of `body` around `parent` from current state (seconds), or nil if unbound.
    public static func period(of body: Body, around parent: Body) -> Double? {
        let r = simd_length_d(body.position - parent.position)
        let v2 = simd_length2_d(body.velocity - parent.velocity)
        let mu = Phys.G * (parent.mass + body.mass)
        let alpha = 2 / r - v2 / mu
        guard alpha > 0 else { return nil }
        let a = 1 / alpha
        return 2 * .pi * (a * a * a / mu).squareRoot()
    }

    /// Distance from the parent to the inner and outer edges of the liquid-water habitable zone, in meters.
    /// Uses L ∝ R²T⁴ scaled to the Sun's conservative HZ of 0.95–1.67 AU.
    public static func habitableZone(for star: Body) -> (inner: Double, outer: Double)? {
        let L = effectiveLuminosity(star)
        guard L > 0 else { return nil }
        let scale = (L / Phys.sunLuminosity).squareRoot()
        return (0.95 * Phys.AU * scale, 1.67 * Phys.AU * scale)
    }

    /// Radiated power used for habitable zones and lighting: stars and brown dwarfs via L = 4πR²σT⁴;
    /// black holes with an accretion disk at a quiescent 10⁻⁶ of the Eddington luminosity.
    public static func effectiveLuminosity(_ b: Body) -> Double {
        if b.kind.isLuminous { return b.luminosity }
        if b.kind == .blackHole, b.rings != nil { return 1.26e31 * (b.mass / Phys.sunMass) * 1e-6 }
        return 0
    }

    /// Predicts the path of a test particle from `start` with `velocity` under the gravity of `bodies`
    /// (treated as fixed during the preview). Returns sampled points; stops on impact.
    public static func previewTrajectory(start: Vec3, velocity: Vec3, bodies: [Body],
                                         steps: Int = 600, horizon: Double? = nil) -> [Vec3] {
        var p = start, v = velocity
        var pts: [Vec3] = [p]
        pts.reserveCapacity(steps + 1)
        // Choose a horizon: roughly one orbit around the dominant attractor, or one year.
        var total = horizon ?? Phys.year
        if horizon == nil, let idx = dominantAttractor(at: start, mass: 1, in: bodies) {
            let r = simd_length_d(start - bodies[idx].position)
            let mu = Phys.G * bodies[idx].mass
            let rel = simd_length2_d(velocity - bodies[idx].velocity)
            let alpha = 2 / r - rel / mu
            if alpha > 0 {
                let a = 1 / alpha
                total = min(4 * Phys.year * 50, 2 * .pi * (a * a * a / mu).squareRoot() * 1.05)
            } else {
                total = 4 * r / max(1, rel.squareRoot())
            }
        }
        let dt = total / Double(steps)
        func acc(_ x: Vec3) -> (Vec3, Bool) {
            var a = Vec3.zero
            for b in bodies {
                let d = b.position - x
                let r2 = simd_length2_d(d)
                if r2 < b.radius * b.radius { return (a, true) }
                a += d * (Phys.G * b.mass / (r2 * r2.squareRoot()))
            }
            return (a, false)
        }
        // Substep for accuracy near massive bodies.
        let sub = 8
        let h = dt / Double(sub)
        var (a, hit) = acc(p)
        for _ in 0..<steps {
            for _ in 0..<sub {
                v += a * (h * 0.5)
                p += v * h
                (a, hit) = acc(p)
                v += a * (h * 0.5)
                if hit { pts.append(p); return pts }
            }
            pts.append(p)
        }
        return pts
    }
}
