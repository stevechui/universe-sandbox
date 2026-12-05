import Foundation
import simd
import UniverseCore

/// Screen-space particle effects anchored to world positions (or to a body), so they look the same
/// at every zoom level: collision debris, shockwaves, steam, laser sparks and spawn sparkles.
final class ParticleSystem {
    struct Particle {
        enum Kind { case dot, shock }
        var kind: Kind
        var anchor: Vec3          // world anchor (meters)
        var bodyID: UUID?         // if set, follows this body
        var offset: SIMD2<Float>  // points from anchor
        var velocity: SIMD2<Float>
        var life: Float
        var maxLife: Float
        var size: Float
        var grow: Float
        var color: SIMD4<Float>
        var additive: Bool
        var drag: Float
    }

    private(set) var particles: [Particle] = []
    let maxParticles = 2_500

    func update(dt: Float) {
        guard !particles.isEmpty else { return }
        for i in particles.indices {
            particles[i].life -= dt
            particles[i].offset += particles[i].velocity * dt
            particles[i].velocity *= max(0, 1 - particles[i].drag * dt)
            particles[i].size += particles[i].grow * dt
        }
        particles.removeAll { $0.life <= 0 }
    }

    private func add(_ p: Particle) {
        if particles.count >= maxParticles { particles.removeFirst(particles.count - maxParticles + 1) }
        particles.append(p)
    }

    func explosion(at world: Vec3, radiusPts: Float, energy: Double, color: SIMD3<Float>) {
        let scale = max(1, min(4, Float(log10(max(energy, 1)) - 25) * 0.5 + 1))
        add(Particle(kind: .shock, anchor: world, bodyID: nil, offset: .zero, velocity: .zero, life: 1.2, maxLife: 1.2,
                     size: radiusPts, grow: 220 * scale, color: SIMD4(1, 0.8, 0.5, 1), additive: true, drag: 0))
        add(Particle(kind: .shock, anchor: world, bodyID: nil, offset: .zero, velocity: .zero, life: 0.7, maxLife: 0.7,
                     size: radiusPts * 0.5, grow: 140 * scale, color: SIMD4(0.7, 0.85, 1, 1), additive: true, drag: 0))
        let count = Int(60 * scale)
        for _ in 0..<count {
            let ang = Float.random(in: 0..<(2 * .pi))
            let spd = Float.random(in: 30...260) * scale
            let hot = Float.random(in: 0...1)
            let c = SIMD4<Float>(1, 0.4 + 0.5 * hot, 0.1 + 0.4 * hot * hot, 1) * 0.5 + SIMD4(color * 0.5, 0.5)
            add(Particle(kind: .dot, anchor: world, bodyID: nil, offset: SIMD2(cos(ang), sin(ang)) * radiusPts * 0.5,
                         velocity: SIMD2(cos(ang), sin(ang)) * spd, life: Float.random(in: 0.6...2.2), maxLife: 2.2,
                         size: Float.random(in: 1.2...3.5), grow: -0.6, color: c, additive: true, drag: 1.2))
        }
        // Flash.
        add(Particle(kind: .dot, anchor: world, bodyID: nil, offset: .zero, velocity: .zero, life: 0.35, maxLife: 0.35,
                     size: max(12, radiusPts * 2.5) * scale, grow: 80, color: SIMD4(1, 0.95, 0.85, 1), additive: true, drag: 0))
    }

    /// Steam rising off a boiling ocean: emitted from the limb, drifting outward.
    func steam(body: Body, radiusPts: Float, intensity: Float) {
        // Emission and size scale with the body's on-screen size so the plume stays proportional.
        guard Float.random(in: 0...1) < min(1, intensity * 0.5) else { return }
        let r = max(radiusPts, 2)
        let ang = Float.random(in: 0..<(2 * .pi))
        let dir = SIMD2<Float>(cos(ang), sin(ang))
        add(Particle(kind: .dot, anchor: body.position, bodyID: body.id, offset: dir * r * Float.random(in: 0.8...1.0),
                     velocity: dir * r * Float.random(in: 0.3...0.9) + SIMD2(0, -r * 0.3), life: Float.random(in: 0.8...1.6), maxLife: 1.6,
                     size: r * Float.random(in: 0.15...0.3), grow: r * 0.2, color: SIMD4(0.9, 0.93, 1, 0.22), additive: false, drag: 0.6))
    }

    /// Frost crystals glinting on a freezing body.
    func frost(body: Body, radiusPts: Float) {
        let ang = Float.random(in: 0..<(2 * .pi))
        let r = Float.random(in: 0.2...0.95) * radiusPts
        add(Particle(kind: .dot, anchor: body.position, bodyID: body.id, offset: SIMD2(cos(ang), sin(ang)) * r,
                     velocity: .zero, life: 0.6, maxLife: 0.6, size: 1.8, grow: 0, color: SIMD4(0.8, 0.95, 1, 1),
                     additive: true, drag: 0))
    }

    func sparks(at world: Vec3, bodyID: UUID?, offset: SIMD2<Float>, color: SIMD3<Float>) {
        for _ in 0..<3 {
            let ang = Float.random(in: 0..<(2 * .pi))
            add(Particle(kind: .dot, anchor: world, bodyID: bodyID, offset: offset,
                         velocity: SIMD2(cos(ang), sin(ang)) * Float.random(in: 40...160), life: Float.random(in: 0.2...0.6),
                         maxLife: 0.6, size: Float.random(in: 1...2.2), grow: -1, color: SIMD4(color, 1), additive: true, drag: 3))
        }
    }

    func sparkle(at world: Vec3, radiusPts: Float) {
        add(Particle(kind: .shock, anchor: world, bodyID: nil, offset: .zero, velocity: .zero, life: 0.5, maxLife: 0.5,
                     size: radiusPts, grow: 90, color: SIMD4(0.5, 0.9, 1, 0.8), additive: true, drag: 0))
    }

    func clear() { particles.removeAll() }
}
