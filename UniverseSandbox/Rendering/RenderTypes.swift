import simd

/// Mirrors `Uniforms` in Shaders.metal.
struct Uniforms {
    var viewport: SIMD2<Float> = .zero
    var time: Float = 0
    var pixelScale: Float = 2
    var parallax: SIMD4<Float> = .zero
}

/// Mirrors `BodyInstance` in Shaders.metal (96 bytes).
struct BodyInstance {
    var center: SIMD2<Float> = .zero
    var radius: Float = 1
    var kind: Float = 0
    var color: SIMD4<Float> = .zero
    var glow: SIMD4<Float> = .zero
    var light: SIMD4<Float> = .zero
    var params: SIMD4<Float> = .zero
    var params2: SIMD4<Float> = .zero
}

/// Mirrors `ShapeInstance` in Shaders.metal (64 bytes).
struct ShapeInstance {
    var a: SIMD4<Float> = .zero
    var b: SIMD4<Float> = SIMD4(1, 1, 0, 0)
    var color: SIMD4<Float> = SIMD4(1, 1, 1, 1)
    var params: SIMD4<Float> = .zero

    enum Kind: Float { case segment = 0, band = 1, particle = 2, shockwave = 3, ring = 4, beam = 5 }

    static func segment(_ p0: SIMD2<Float>, _ p1: SIMD2<Float>, width: Float, color: SIMD4<Float>,
                        dash: Float = 0, phase: Float = 0, fadeFrom: Float = 1, fadeTo: Float = 1) -> ShapeInstance {
        ShapeInstance(a: SIMD4(p0.x, p0.y, p1.x, p1.y), b: SIMD4(fadeFrom, fadeTo, 0, 0), color: color,
                      params: SIMD4(Kind.segment.rawValue, width, dash, phase))
    }

    static func band(center: SIMD2<Float>, inner: Float, outer: Float, color: SIMD4<Float>, fill: Float, edge: Float = 1) -> ShapeInstance {
        ShapeInstance(a: SIMD4(center.x, center.y, inner, outer), color: color,
                      params: SIMD4(Kind.band.rawValue, edge, fill, 0))
    }

    static func particle(center: SIMD2<Float>, radius: Float, color: SIMD4<Float>, additive: Bool) -> ShapeInstance {
        ShapeInstance(a: SIMD4(center.x, center.y, radius, 0), color: color,
                      params: SIMD4(Kind.particle.rawValue, additive ? 1 : 0, 0, 0))
    }

    static func shockwave(center: SIMD2<Float>, radius: Float, thickness: Float, color: SIMD4<Float>) -> ShapeInstance {
        ShapeInstance(a: SIMD4(center.x, center.y, radius, thickness), color: color,
                      params: SIMD4(Kind.shockwave.rawValue, 0, 0, 0))
    }

    static func ring(center: SIMD2<Float>, inner: Float, outer: Float, tilt: Float, bodyRadius: Float,
                     front: Bool, color: SIMD4<Float>, seed: Float, glowing: Bool) -> ShapeInstance {
        ShapeInstance(a: SIMD4(center.x, center.y, inner, outer), b: SIMD4(seed, glowing ? 1 : 0, 0, 0), color: color,
                      params: SIMD4(Kind.ring.rawValue, tilt, bodyRadius, front ? 1 : 0))
    }

    static func beam(_ p0: SIMD2<Float>, _ p1: SIMD2<Float>, startWidth: Float, endWidth: Float, color: SIMD4<Float>,
                     fadeFrom: Float = 1, fadeTo: Float = 1, flicker: Float = 0) -> ShapeInstance {
        ShapeInstance(a: SIMD4(p0.x, p0.y, p1.x, p1.y), b: SIMD4(fadeFrom, fadeTo, 0, 0), color: color,
                      params: SIMD4(Kind.beam.rawValue, startWidth, endWidth, flicker))
    }
}
