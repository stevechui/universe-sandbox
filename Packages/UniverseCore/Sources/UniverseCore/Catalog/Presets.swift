import Foundation

/// Factory functions for real and template bodies. All returned bodies sit at the origin at rest.
public enum Presets {
    // MARK: Solar System

    public static func sun() -> Body {
        Body(name: "Sun", subtitle: "G2V Main-Sequence Star", kind: .star, mass: Phys.sunMass, radius: Phys.sunRadius,
             dayLength: 609.1, temperature: 5_772, temperatureSpread: 0, surfaceColor: RGB(1.0, 0.86, 0.55),
             glowColor: RGB(1.0, 0.75, 0.35), seed: 1, age: 145_000)
    }
    public static func mercury() -> Body {
        Body(name: "Mercury", subtitle: "Terrestrial Planet", kind: .rockyPlanet, mass: 3.301e23, radius: 2.4397e6,
             dayLength: 4_222.6, temperature: 440, temperatureSpread: 260, pressure: 0, ozone: 0,
             atmosphere: AtmosphereMix(o2: 0.42, n2: 0, co2: 0, other: 0.58), surfaceColor: RGB(0.58, 0.55, 0.52),
             glowColor: RGB(0.6, 0.6, 0.6), seed: 11, age: 143_000)
    }
    public static func venus() -> Body {
        Body(name: "Venus", subtitle: "Terrestrial Planet", kind: .rockyPlanet, mass: 4.867e24, radius: 6.0518e6,
             dayLength: -5_832.5, temperature: 737, temperatureSpread: 5, pressure: 92, ozone: 0,
             atmosphere: .venus, surfaceColor: RGB(0.92, 0.80, 0.55), glowColor: RGB(1.0, 0.9, 0.6), seed: 12, age: 143_000)
    }
    public static func earth() -> Body {
        var b = Body(name: "Earth", subtitle: "Terrestrial Planet · Home", kind: .oceanPlanet, mass: Phys.earthMass,
                     radius: Phys.earthRadius, dayLength: 23.934, temperature: 288, temperatureSpread: 70, pressure: 1,
                     waterDepth: 3_688, ozone: 300, atmosphere: .earth, surfaceColor: RGB(0.25, 0.45, 0.25),
                     glowColor: RGB(0.45, 0.7, 1.0), seed: 3, age: 143_000)
        b.recomputeLifeLikelihood()
        b.lifeLikelihood = 100
        return b
    }
    public static func moon() -> Body {
        Body(name: "Moon", subtitle: "Natural Satellite", kind: .moon, mass: 7.342e22, radius: 1.7374e6,
             dayLength: 655.7, temperature: 250, temperatureSpread: 140, surfaceColor: RGB(0.62, 0.62, 0.6),
             glowColor: RGB(0.7, 0.7, 0.7), seed: 31, age: 142_000)
    }
    public static func mars() -> Body {
        Body(name: "Mars", subtitle: "Terrestrial Planet", kind: .rockyPlanet, mass: 6.417e23, radius: 3.3895e6,
             dayLength: 24.623, temperature: 210, temperatureSpread: 80, pressure: 0.006, waterDepth: 0, ozone: 0.5,
             atmosphere: .mars, surfaceColor: RGB(0.75, 0.38, 0.2), glowColor: RGB(0.9, 0.6, 0.45), seed: 4, age: 143_000)
    }
    public static func jupiter() -> Body {
        Body(name: "Jupiter", subtitle: "Gas Giant", kind: .gasGiant, mass: Phys.jupiterMass, radius: Phys.jupiterRadius,
             dayLength: 9.925, temperature: 165, temperatureSpread: 15, pressure: 1_000,
             atmosphere: AtmosphereMix(o2: 0, n2: 0, co2: 0, other: 1), surfaceColor: RGB(0.82, 0.68, 0.52),
             glowColor: RGB(0.9, 0.8, 0.7), rings: Rings(inner: 1.4, outer: 1.8, tint: RGB(0.35, 0.3, 0.25)),
             seed: 5, age: 143_000)
    }
    public static func saturn() -> Body {
        Body(name: "Saturn", subtitle: "Gas Giant", kind: .gasGiant, mass: 5.683e26, radius: 5.8232e7,
             dayLength: 10.7, temperature: 134, temperatureSpread: 10, pressure: 1_000,
             atmosphere: AtmosphereMix(o2: 0, n2: 0, co2: 0, other: 1), surfaceColor: RGB(0.88, 0.78, 0.55),
             glowColor: RGB(0.95, 0.88, 0.7), rings: Rings(inner: 1.24, outer: 2.27, tint: RGB(0.86, 0.78, 0.62)),
             seed: 6, age: 143_000)
    }
    public static func uranus() -> Body {
        Body(name: "Uranus", subtitle: "Ice Giant", kind: .iceGiant, mass: 8.681e25, radius: 2.5362e7,
             dayLength: -17.24, temperature: 76, temperatureSpread: 5, pressure: 1_000,
             atmosphere: AtmosphereMix(o2: 0, n2: 0, co2: 0, other: 1), surfaceColor: RGB(0.6, 0.85, 0.88),
             glowColor: RGB(0.7, 0.9, 1.0), rings: Rings(inner: 1.6, outer: 2.0, tint: RGB(0.4, 0.45, 0.5)),
             seed: 7, age: 143_000)
    }
    public static func neptune() -> Body {
        Body(name: "Neptune", subtitle: "Ice Giant", kind: .iceGiant, mass: 1.024e26, radius: 2.4622e7,
             dayLength: 16.11, temperature: 72, temperatureSpread: 5, pressure: 1_000,
             atmosphere: AtmosphereMix(o2: 0, n2: 0, co2: 0, other: 1), surfaceColor: RGB(0.25, 0.42, 0.9),
             glowColor: RGB(0.4, 0.6, 1.0), seed: 8, age: 143_000)
    }
    public static func pluto() -> Body {
        Body(name: "Pluto", subtitle: "Dwarf Planet", kind: .moon, mass: 1.303e22, radius: 1.1883e6,
             dayLength: -153.3, temperature: 44, temperatureSpread: 10, pressure: 1e-5,
             surfaceColor: RGB(0.85, 0.75, 0.62), seed: 9, age: 143_000, composition: .icyBody)
    }
    public static func titan() -> Body {
        Body(name: "Titan", subtitle: "Moon of Saturn", kind: .moon, mass: 1.345e23, radius: 2.5747e6,
             dayLength: 382.7, temperature: 94, temperatureSpread: 3, pressure: 1.45,
             atmosphere: AtmosphereMix(o2: 0, n2: 0.95, co2: 0, other: 0.05), surfaceColor: RGB(0.85, 0.62, 0.3),
             glowColor: RGB(0.9, 0.7, 0.35), seed: 61, age: 142_000, composition: .icyBody)
    }
    public static func halley() -> Body {
        Body(name: "Halley's Comet", subtitle: "Periodic Comet 1P/Halley", kind: .comet, mass: 2.2e14, radius: 5.5e3,
             dayLength: 52.8, temperature: 200, temperatureSpread: 100, surfaceColor: RGB(0.3, 0.3, 0.32),
             glowColor: RGB(0.6, 0.85, 1.0), cometTail: true, seed: 99, age: 140_000, composition: .icyBody)
    }

    /// The default universe: Sun, eight planets, Moon, Titan, Pluto and Halley's Comet on realistic orbits.
    public static func solarSystem() -> [Body] {
        let s = sun()
        var bodies: [Body] = [s]
        // (body, semi-major axis AU, eccentricity, starting angle)
        let planets: [(Body, Double, Double, Double)] = [
            (mercury(), 0.387, 0.2056, 0.3),
            (venus(), 0.723, 0.0068, 2.1),
            (earth(), 1.000, 0.0167, 4.0),
            (mars(), 1.524, 0.0934, 5.5),
            (jupiter(), 5.203, 0.0489, 1.1),
            (saturn(), 9.537, 0.0565, 3.3),
            (uranus(), 19.19, 0.0457, 5.0),
            (neptune(), 30.07, 0.0113, 0.6),
            (pluto(), 39.48, 0.2488, 2.6)
        ]
        for (template, a, e, angle) in planets {
            var p = template
            Orbits.place(&p, around: s, distance: a * Phys.AU * (1 - e), eccentricity: e, angle: angle)
            bodies.append(p)
        }
        if let e = bodies.first(where: { $0.name == "Earth" }) {
            var m = moon()
            Orbits.place(&m, around: e, distance: 3.844e8, eccentricity: 0.0549, angle: 1.0)
            bodies.append(m)
        }
        if let sat = bodies.first(where: { $0.name == "Saturn" }) {
            var t = titan()
            Orbits.place(&t, around: sat, distance: 1.22187e9, eccentricity: 0.0288, angle: 0.5)
            bodies.append(t)
        }
        var h = halley()
        Orbits.place(&h, around: s, distance: 0.586 * Phys.AU, eccentricity: 0.967, angle: 3.9, retrograde: true)
        bodies.append(h)
        return bodies
    }

    // MARK: Templates (used by the catalog)

    public static func genericMoon(seed: UInt32) -> Body {
        var rng = SplitMix64(seed: UInt64(seed) &+ 0xA11CE)
        let r = rng.range(2e5, 2.6e6)
        return Body(name: "Moon", subtitle: "Natural Satellite", kind: .moon, mass: 3_000 * 4 / 3 * .pi * r * r * r,
                    radius: r, dayLength: rng.range(10, 700), temperature: rng.range(40, 260), temperatureSpread: rng.range(5, 120),
                    surfaceColor: RGB.gray(rng.range(0.4, 0.8)), seed: seed, age: rng.range(50_000, 143_000))
    }

    static func romanNumeral(_ n: Int) -> String {
        let vals = [(10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var n = max(1, min(39, n)); var s = ""
        for (v, r) in vals { while n >= v { s += r; n -= v } }
        return s
    }
}

extension RGB {
    static func gray(_ v: Double) -> RGB { RGB(v, v, v * 0.97) }
}

/// Small deterministic RNG (SplitMix64).
public struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    public mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }
    /// Log-uniform sample between a and b (both > 0).
    public mutating func logRange(_ a: Double, _ b: Double) -> Double { exp(range(log(a), log(b))) }
    public mutating func int(_ n: Int) -> Int { Int(next() % UInt64(max(1, n))) }
}
