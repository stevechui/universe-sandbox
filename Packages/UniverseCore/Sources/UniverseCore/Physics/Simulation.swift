import Foundation

public struct StepResult: Sendable {
    public enum Mode: String, Sendable { case paused, nbody, kepler }
    public var mode: Mode = .paused
    public var substeps: Int = 0
    public var collisions: [CollisionEvent] = []
    /// Bodies removed by the watchdog because their state became non-finite.
    public var watchdogRemoved: [String] = []
}

/// Owns the simulated universe and advances it in time.
public final class Simulation {
    public var bodies: [Body]
    /// Simulated seconds elapsed since the universe was created (negative if run backwards).
    public var time: Double
    /// Budget of pairwise force evaluations per frame before switching to analytic Kepler mode.
    public var pairBudgetPerFrame: Int = 600_000

    public init(bodies: [Body] = [], time: Double = 0) {
        self.bodies = bodies
        self.time = time
    }

    public func index(of id: UUID) -> Int? { bodies.firstIndex { $0.id == id } }

    public func body(_ id: UUID) -> Body? { index(of: id).map { bodies[$0] } }

    public func update(_ id: UUID, _ change: (inout Body) -> Void) {
        guard let i = index(of: id) else { return }
        change(&bodies[i])
    }

    public func remove(_ id: UUID) {
        bodies.removeAll { $0.id == id }
        for i in bodies.indices where bodies[i].orbitParent == id { bodies[i].orbitParent = nil }
    }

    public func add(_ body: Body) { bodies.append(body) }

    /// Advances the universe by `warp × realDt` simulated seconds.
    @discardableResult
    public func step(realDt: Double, warp: Double) -> StepResult {
        var result = StepResult()
        let simDt = warp * realDt

        if simDt != 0 && !bodies.isEmpty {
            let n = bodies.count
            let dtMax = NBodyIntegrator.maxStableStep(bodies)
            let needed = dtMax.isFinite ? Int((abs(simDt) / dtMax).rounded(.up)) : 1
            let maxSub = max(4, pairBudgetPerFrame / max(1, n * n))

            if needed <= maxSub {
                result.mode = .nbody
                let sub = max(1, needed)
                let h = simDt / Double(sub)
                var acc = NBodyIntegrator.accelerations(bodies)
                for _ in 0..<sub {
                    NBodyIntegrator.leapfrog(&bodies, dt: h, acc: &acc)
                    let events = Collisions.resolve(&bodies)
                    if !events.isEmpty {
                        result.collisions += events
                        acc = NBodyIntegrator.accelerations(bodies)
                    }
                }
                result.substeps = sub
            } else {
                result.mode = .kepler
                Kepler.propagateHierarchy(&bodies, dt: simDt)
                result.collisions = Collisions.resolve(&bodies)
                result.substeps = 1
            }
            time += simDt
        }

        // Rotation (visual phase change capped per frame so extreme warps do not strobe), aging, climate.
        for i in bodies.indices {
            let period = max(0.01, bodies[i].dayLength) * Phys.hour
            let dPhase = 2 * .pi * simDt / period
            bodies[i].rotationPhase = fmod(bodies[i].rotationPhase + max(-0.06, min(0.06, dPhase)), 2 * .pi)
            bodies[i].age = max(0, bodies[i].age + simDt / Phys.gigasecond)
            Thermal.step(&bodies[i], simDt: simDt, realDt: realDt)
        }

        result.watchdogRemoved = watchdog()
        return result
    }

    /// Removes bodies whose state is no longer finite. Returns their names.
    public func watchdog() -> [String] {
        var removed: [String] = []
        bodies.removeAll { b in
            let ok = b.position.x.isFinite && b.position.y.isFinite && b.position.z.isFinite &&
                b.velocity.x.isFinite && b.velocity.y.isFinite && b.velocity.z.isFinite &&
                b.mass.isFinite && b.mass > 0 && b.radius.isFinite && b.radius > 0 && b.temperature.isFinite
            if !ok { removed.append(b.name) }
            return !ok
        }
        return removed
    }

    /// Adds a moon on a circular orbit around `parentID`. Returns the new moon's id.
    @discardableResult
    public func spawnMoon(around parentID: UUID, name: String? = nil) -> UUID? {
        guard let p = body(parentID) else { return nil }
        let count = bodies.filter { $0.orbitParent == parentID && $0.kind == .moon }.count
        var moon = Presets.genericMoon(seed: UInt32(truncatingIfNeeded: bodies.count &* 7919 &+ count))
        moon.name = name ?? "\(p.name) \(Presets.romanNumeral(count + 1))"
        moon.radius = max(2e5, min(p.radius * 0.27, 2.6e6))
        moon.mass = 3344 * moon.volume   // lunar density
        let distance = p.radius * (12 + Double(count) * 8)
        Orbits.place(&moon, around: p, distance: distance, angle: Double(count) * 2.1)
        bodies.append(moon)
        return moon.id
    }

    /// Makes `childID` revolve around `parentID` on a circular orbit at its current distance
    /// (or a sensible default distance if overlapping).
    public func revolve(_ childID: UUID, around parentID: UUID) {
        guard childID != parentID, let ci = index(of: childID), let p = body(parentID) else { return }
        var c = bodies[ci]
        var d = simd_length_d(c.position - p.position)
        if d < (p.radius + c.radius) * 3 { d = (p.radius + c.radius) * 20 }
        let angle = atan2(c.position.y - p.position.y, c.position.x - p.position.x)
        Orbits.place(&c, around: p, distance: d, angle: angle)
        bodies[ci] = c
    }

    /// Sets the orbital speed (relative to its parent) while keeping direction of travel.
    public func setOrbitalSpeed(_ id: UUID, speed: Double) {
        guard let i = index(of: id) else { return }
        let parentVel = bodies[i].orbitParent.flatMap { body($0)?.velocity } ?? .zero
        let rel = bodies[i].velocity - parentVel
        let len = simd_length_d(rel)
        let dir = len > 0 ? rel / len : Vec3(1, 0, 0)
        bodies[i].velocity = parentVel + dir * speed
    }
}
