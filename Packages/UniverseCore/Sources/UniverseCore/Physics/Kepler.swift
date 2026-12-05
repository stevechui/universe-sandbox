import Foundation

/// Analytic two-body propagation using universal variables (Curtis, Algorithm 3.4).
/// Used when the time warp is too extreme for N-body substeps to resolve orbits.
public enum Kepler {
    static func stumpffC(_ z: Double) -> Double {
        if z > 1e-6 { return (1 - cos(z.squareRoot())) / z }
        if z < -1e-6 { return (cosh((-z).squareRoot()) - 1) / (-z) }
        return 1.0 / 2 - z / 24 + z * z / 720
    }

    static func stumpffS(_ z: Double) -> Double {
        if z > 1e-6 { let s = z.squareRoot(); return (s - sin(s)) / (s * s * s) }
        if z < -1e-6 { let s = (-z).squareRoot(); return (sinh(s) - s) / (s * s * s) }
        return 1.0 / 6 - z / 120 + z * z / 5040
    }

    /// Propagates a relative state vector by `dt` seconds (negative = backwards).
    /// Returns nil if the solver fails to converge.
    public static func propagate(r0 R0: Vec3, v0 V0: Vec3, mu: Double, dt rawDt: Double) -> (Vec3, Vec3)? {
        let r0 = simd_length_d(R0)
        guard r0 > 0, mu > 0 else { return nil }
        let v0sq = simd_length2_d(V0)
        let vr0 = (R0 * V0).sum() / r0
        let alpha = 2 / r0 - v0sq / mu
        let sqrtMu = mu.squareRoot()

        // Bound orbits are periodic: reduce dt modulo the period to keep Newton's method well conditioned.
        var dt = rawDt
        if alpha > 1e-30 {
            let a = 1 / alpha
            let period = 2 * .pi * (a * a * a / mu).squareRoot()
            if period.isFinite && period > 0 { dt = fmod(rawDt, period) }
        }
        if dt == 0 { return (R0, V0) }

        var chi: Double
        if alpha > 1e-30 {
            chi = sqrtMu * alpha * dt
        } else if alpha < -1e-30 {
            let a = 1 / alpha
            let sgn: Double = dt >= 0 ? 1 : -1
            let num = -2 * mu * alpha * dt
            let den = (R0 * V0).sum() + sgn * (-mu * a).squareRoot() * (1 - r0 * alpha)
            chi = sgn * (-a).squareRoot() * log(max(1e-12, abs(num / den)))
        } else {
            chi = sqrtMu * dt / r0
        }

        var converged = false
        for _ in 0..<60 {
            let z = alpha * chi * chi
            let C = stumpffC(z), S = stumpffS(z)
            let F = r0 * vr0 / sqrtMu * chi * chi * C + (1 - alpha * r0) * chi * chi * chi * S + r0 * chi - sqrtMu * dt
            let dF = r0 * vr0 / sqrtMu * chi * (1 - alpha * chi * chi * S) + (1 - alpha * r0) * chi * chi * C + r0
            guard dF != 0, dF.isFinite else { break }
            let step = F / dF
            chi -= step
            if abs(step) < 1e-9 * max(1, abs(chi)) { converged = true; break }
        }
        guard converged, chi.isFinite else { return nil }

        let z = alpha * chi * chi
        let C = stumpffC(z), S = stumpffS(z)
        let f = 1 - chi * chi / r0 * C
        let g = dt - chi * chi * chi * S / sqrtMu
        let R = R0 * f + V0 * g
        let r = simd_length_d(R)
        guard r > 0 else { return nil }
        let fdot = sqrtMu / (r * r0) * (alpha * chi * chi * chi * S - chi)
        let gdot = 1 - chi * chi / r * C
        let V = R0 * fdot + V0 * gdot
        guard R.x.isFinite, V.x.isFinite else { return nil }
        return (R, V)
    }

    /// Builds a hierarchy (each body's dominant parent by Hill sphere) and propagates every body
    /// analytically around its parent. N-body perturbations and collisions are ignored.
    public static func propagateHierarchy(_ bodies: inout [Body], dt: Double) {
        let parents = Orbits.hillHierarchy(bodies)
        let old = bodies
        // Process in mass-descending order so parents are updated before children.
        let order = bodies.indices.sorted { old[$0].mass > old[$1].mass }
        for i in order {
            guard let p = parents[i] else {
                bodies[i].position = old[i].position + old[i].velocity * dt
                continue
            }
            let rel = old[i].position - old[p].position
            let vrel = old[i].velocity - old[p].velocity
            let mu = Phys.G * (old[p].mass + old[i].mass)
            if let (R, V) = propagate(r0: rel, v0: vrel, mu: mu, dt: dt) {
                bodies[i].position = bodies[p].position + R
                bodies[i].velocity = bodies[p].velocity + V
            } else {
                bodies[i].position = bodies[p].position + rel + vrel * dt
                bodies[i].velocity = bodies[p].velocity + vrel
            }
        }
    }
}
