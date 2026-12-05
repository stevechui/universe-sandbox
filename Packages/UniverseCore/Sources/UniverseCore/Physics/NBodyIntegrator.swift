import Foundation

/// Direct-summation N-body gravity with a time-reversible leapfrog (kick-drift-kick) integrator.
public enum NBodyIntegrator {
    /// Fraction of the shortest pair dynamical time used as the maximum substep.
    public static let eta: Double = 0.02

    /// Gravitational accelerations for every body. O(N²).
    public static func accelerations(_ bodies: [Body]) -> [Vec3] {
        let n = bodies.count
        var acc = [Vec3](repeating: .zero, count: n)
        guard n > 1 else { return acc }
        for i in 0..<(n - 1) {
            let pi = bodies[i].position
            let mi = bodies[i].mass
            let ri = bodies[i].radius
            for j in (i + 1)..<n {
                let d = bodies[j].position - pi
                let soft = 0.05 * (ri + bodies[j].radius)
                let r2 = simd_length2_d(d) + soft * soft
                let inv = 1 / (r2 * r2.squareRoot())
                acc[i] += d * (Phys.G * bodies[j].mass * inv)
                acc[j] -= d * (Phys.G * mi * inv)
            }
        }
        return acc
    }

    /// The largest safe substep for the current configuration (seconds, positive).
    public static func maxStableStep(_ bodies: [Body]) -> Double {
        let n = bodies.count
        guard n > 1 else { return .infinity }
        var best = Double.infinity
        for i in 0..<(n - 1) {
            for j in (i + 1)..<n {
                let d = bodies[j].position - bodies[i].position
                let r = max(simd_length_d(d), bodies[i].radius + bodies[j].radius)
                let mu = Phys.G * (bodies[i].mass + bodies[j].mass)
                guard mu > 0 else { continue }
                var t = (r * r * r / mu).squareRoot()
                // Also resolve fast flybys so collisions are not tunnelled through.
                let vrel = simd_length_d(bodies[j].velocity - bodies[i].velocity)
                if vrel > 0 { t = min(t, 5 * r / vrel) }
                best = min(best, t)
            }
        }
        return eta * best
    }

    /// One kick-drift-kick leapfrog step. `dt` may be negative (reverse time).
    public static func leapfrog(_ bodies: inout [Body], dt: Double, acc: inout [Vec3]) {
        let half = dt * 0.5
        for i in bodies.indices { bodies[i].velocity += acc[i] * half }
        for i in bodies.indices { bodies[i].position += bodies[i].velocity * dt }
        acc = accelerations(bodies)
        for i in bodies.indices { bodies[i].velocity += acc[i] * half }
    }

    /// Total mechanical energy (kinetic + potential), used by tests to measure drift.
    public static func totalEnergy(_ bodies: [Body]) -> Double {
        var e = 0.0
        for b in bodies { e += 0.5 * b.mass * simd_length2_d(b.velocity) }
        for i in 0..<bodies.count {
            for j in (i + 1)..<bodies.count {
                e -= Phys.G * bodies[i].mass * bodies[j].mass / simd_length_d(bodies[j].position - bodies[i].position)
            }
        }
        return e
    }
}
