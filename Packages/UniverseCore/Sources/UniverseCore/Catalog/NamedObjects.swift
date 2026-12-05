import Foundation

public struct NamedObject {
    public let name: String
    public let subtitle: String
    public let kind: BodyClass
    public let make: () -> Body
}

/// Real astronomical objects that occupy the first entries of each catalog category.
public enum NamedObjects {
    public static func list(_ c: CatalogCategory) -> [NamedObject] {
        switch c {
        case .stars: return stars
        case .blackHoles: return blackHoles
        case .planets: return planets
        case .gasGiants: return gasGiants
        case .exoplanets: return exoplanets
        case .brownDwarfs: return brownDwarfs
        case .smallBodies: return smallBodies
        }
    }

    static func star(_ name: String, _ sub: String, rSun: Double, mSun: Double, t: Double, seed: UInt32) -> NamedObject {
        NamedObject(name: name, subtitle: sub, kind: .star) {
            let col = RGB.blackbody(t)
            return Body(name: name, subtitle: sub, kind: .star, mass: mSun * Phys.sunMass, radius: rSun * Phys.sunRadius,
                        dayLength: 600, temperature: t, temperatureSpread: 0, surfaceColor: col, glowColor: col,
                        seed: seed, age: 100_000)
        }
    }

    static let stars: [NamedObject] = [
        NamedObject(name: "Sun", subtitle: "G2V Main-Sequence Star", kind: .star, make: Presets.sun),
        star("Sirius A", "A1V Main-Sequence Star", rSun: 1.711, mSun: 2.063, t: 9_940, seed: 101),
        star("Betelgeuse", "M1-M2 Red Supergiant", rSun: 764, mSun: 16.5, t: 3_600, seed: 102),
        star("Rigel", "B8 Blue Supergiant", rSun: 78.9, mSun: 21, t: 12_100, seed: 103),
        star("Vega", "A0V Main-Sequence Star", rSun: 2.36, mSun: 2.14, t: 9_602, seed: 104),
        star("Proxima Centauri", "M5.5V Red Dwarf", rSun: 0.1542, mSun: 0.1221, t: 3_042, seed: 105),
        star("Alpha Centauri A", "G2V Main-Sequence Star", rSun: 1.2234, mSun: 1.0788, t: 5_790, seed: 106),
        star("Polaris", "F7Ib Yellow Supergiant", rSun: 37.5, mSun: 5.4, t: 6_015, seed: 107),
        star("Antares", "M1.5Iab Red Supergiant", rSun: 680, mSun: 12, t: 3_660, seed: 108),
        star("Stephenson 2-18", "Red Hypergiant", rSun: 2_150, mSun: 40, t: 3_200, seed: 109),
        star("UY Scuti", "M4Ia Red Supergiant", rSun: 909, mSun: 8, t: 3_550, seed: 110),
        star("VY Canis Majoris", "M3-M4.5 Red Hypergiant", rSun: 1_420, mSun: 17, t: 3_490, seed: 111),
        star("Aldebaran", "K5III Red Giant", rSun: 45.1, mSun: 1.16, t: 3_900, seed: 112),
        star("Arcturus", "K1.5III Red Giant", rSun: 25.4, mSun: 1.08, t: 4_286, seed: 113),
        star("Eta Carinae A", "Luminous Blue Variable", rSun: 240, mSun: 100, t: 25_000, seed: 114),
        star("Deneb", "A2Ia Blue-White Supergiant", rSun: 203, mSun: 19, t: 8_525, seed: 115),
        star("Barnard's Star", "M4V Red Dwarf", rSun: 0.187, mSun: 0.162, t: 3_195, seed: 116),
        star("TRAPPIST-1", "M8V Ultra-Cool Dwarf", rSun: 0.1192, mSun: 0.0898, t: 2_566, seed: 117),
        star("Kepler-186", "M1V Red Dwarf", rSun: 0.523, mSun: 0.544, t: 3_755, seed: 118),
        star("Altair", "A7V Main-Sequence Star", rSun: 1.79, mSun: 1.86, t: 7_670, seed: 119),
        star("Sirius B", "DA2 White Dwarf", rSun: 0.0084, mSun: 1.018, t: 25_000, seed: 120)
    ]

    static func bh(_ name: String, _ sub: String, mSun: Double, seed: UInt32) -> NamedObject {
        NamedObject(name: name, subtitle: sub, kind: .blackHole) {
            Catalog.blackHole(name: name, subtitle: sub, mass: mSun * Phys.sunMass, seed: seed, age: 300_000)
        }
    }

    static let blackHoles: [NamedObject] = [
        bh("Sagittarius A*", "Supermassive Black Hole · Milky Way Core", mSun: 4.297e6, seed: 201),
        bh("TON 618", "Ultramassive Black Hole · Quasar", mSun: 4.07e10, seed: 202),
        bh("M87*", "Supermassive Black Hole · Messier 87", mSun: 6.5e9, seed: 203),
        bh("Cygnus X-1", "Stellar-Mass Black Hole · X-ray Binary", mSun: 21.2, seed: 204),
        bh("Gaia BH1", "Dormant Stellar Black Hole", mSun: 9.62, seed: 205),
        bh("Gaia BH3", "Dormant Stellar Black Hole", mSun: 32.7, seed: 206),
        bh("V404 Cygni", "Stellar-Mass Black Hole", mSun: 9, seed: 207),
        bh("GW150914 Remnant", "Merger Remnant Black Hole", mSun: 62, seed: 208)
    ]

    static let planets: [NamedObject] = [
        NamedObject(name: "Mercury", subtitle: "Terrestrial Planet", kind: .rockyPlanet, make: Presets.mercury),
        NamedObject(name: "Venus", subtitle: "Terrestrial Planet", kind: .rockyPlanet, make: Presets.venus),
        NamedObject(name: "Earth", subtitle: "Terrestrial Planet · Home", kind: .oceanPlanet, make: Presets.earth),
        NamedObject(name: "Mars", subtitle: "Terrestrial Planet", kind: .rockyPlanet, make: Presets.mars),
        NamedObject(name: "Pluto", subtitle: "Dwarf Planet", kind: .moon, make: Presets.pluto)
    ]

    static let gasGiants: [NamedObject] = [
        NamedObject(name: "Jupiter", subtitle: "Gas Giant", kind: .gasGiant, make: Presets.jupiter),
        NamedObject(name: "Saturn", subtitle: "Gas Giant", kind: .gasGiant, make: Presets.saturn),
        NamedObject(name: "Uranus", subtitle: "Ice Giant", kind: .iceGiant, make: Presets.uranus),
        NamedObject(name: "Neptune", subtitle: "Ice Giant", kind: .iceGiant, make: Presets.neptune)
    ]

    static func exo(_ name: String, _ sub: String, kind: BodyClass, rE: Double, mE: Double, t: Double,
                    water: Double = 0, pressure: Double = 1, color: RGB, seed: UInt32) -> NamedObject {
        NamedObject(name: name, subtitle: sub, kind: kind) {
            var b = Body(name: name, subtitle: sub, kind: kind, mass: mE * Phys.earthMass, radius: rE * Phys.earthRadius,
                         dayLength: 30, temperature: t, temperatureSpread: 40, pressure: pressure, waterDepth: water,
                         ozone: water > 0 ? 150 : 0, atmosphere: water > 0 ? .earth : .hydrogen, surfaceColor: color,
                         glowColor: RGB(0.5, 0.7, 1.0), seed: seed, age: 150_000)
            b.recomputeLifeLikelihood()
            return b
        }
    }

    static let exoplanets: [NamedObject] = [
        exo("Kepler-186f", "Earth-size Habitable-Zone Exoplanet", kind: .oceanPlanet, rE: 1.17, mE: 1.71, t: 188, water: 2_000, color: RGB(0.4, 0.35, 0.3), seed: 301),
        exo("Kepler-452b", "Super-Earth · Earth's Cousin", kind: .oceanPlanet, rE: 1.63, mE: 5, t: 265, water: 3_000, color: RGB(0.35, 0.45, 0.3), seed: 302),
        exo("Proxima Centauri b", "Nearest Exoplanet", kind: .rockyPlanet, rE: 1.07, mE: 1.07, t: 234, water: 500, color: RGB(0.55, 0.4, 0.35), seed: 303),
        exo("TRAPPIST-1e", "Habitable-Zone Exoplanet", kind: .oceanPlanet, rE: 0.92, mE: 0.69, t: 251, water: 2_500, color: RGB(0.4, 0.45, 0.5), seed: 304),
        exo("51 Pegasi b", "First Hot Jupiter Discovered", kind: .gasGiant, rE: 21, mE: 150, t: 1_284, pressure: 1_000, color: RGB(0.75, 0.5, 0.35), seed: 305),
        exo("HD 209458 b", "Osiris · Evaporating Hot Jupiter", kind: .gasGiant, rE: 15.3, mE: 219, t: 1_450, pressure: 1_000, color: RGB(0.6, 0.55, 0.7), seed: 306),
        exo("WASP-12b", "Tidally Stretched Hot Jupiter", kind: .gasGiant, rE: 21.3, mE: 466, t: 2_580, pressure: 1_000, color: RGB(0.9, 0.45, 0.25), seed: 307),
        exo("55 Cancri e", "Lava World Super-Earth", kind: .rockyPlanet, rE: 1.88, mE: 8.0, t: 2_000, pressure: 5, color: RGB(0.4, 0.2, 0.15), seed: 308),
        exo("K2-18b", "Hycean Sub-Neptune Candidate", kind: .iceGiant, rE: 2.61, mE: 8.63, t: 255, water: 50_000, pressure: 100, color: RGB(0.45, 0.6, 0.8), seed: 309),
        exo("TOI-700 d", "Habitable-Zone Earth-size Planet", kind: .oceanPlanet, rE: 1.14, mE: 1.72, t: 268, water: 3_000, color: RGB(0.35, 0.5, 0.35), seed: 310),
        exo("GJ 1214 b", "Waterworld / Mini-Neptune", kind: .iceGiant, rE: 2.74, mE: 8.17, t: 555, water: 20_000, pressure: 100, color: RGB(0.6, 0.7, 0.75), seed: 311),
        exo("Gliese 581c", "Super-Earth", kind: .rockyPlanet, rE: 1.5, mE: 5.5, t: 330, water: 200, color: RGB(0.6, 0.5, 0.35), seed: 312)
    ]

    static let brownDwarfs: [NamedObject] = [
        NamedObject(name: "Luhman 16A", subtitle: "L7.5 Brown Dwarf", kind: .brownDwarf) {
            Body(name: "Luhman 16A", subtitle: "L7.5 Brown Dwarf", kind: .brownDwarf, mass: 34.2 * Phys.jupiterMass,
                 radius: 0.85 * Phys.jupiterRadius, dayLength: 5, temperature: 1_210, temperatureSpread: 50, pressure: 1_000,
                 surfaceColor: RGB(0.6, 0.25, 0.15), glowColor: RGB(1.0, 0.45, 0.2), seed: 401, age: 20_000)
        },
        NamedObject(name: "WISE 0855−0714", subtitle: "Y4 Coldest Brown Dwarf", kind: .brownDwarf) {
            Body(name: "WISE 0855−0714", subtitle: "Y4 Coldest Brown Dwarf", kind: .brownDwarf, mass: 6 * Phys.jupiterMass,
                 radius: 1.0 * Phys.jupiterRadius, dayLength: 10, temperature: 285, temperatureSpread: 20, pressure: 1_000,
                 surfaceColor: RGB(0.35, 0.2, 0.25), glowColor: RGB(0.6, 0.25, 0.3), seed: 402, age: 100_000)
        },
        NamedObject(name: "Gliese 229B", subtitle: "T7 Brown Dwarf", kind: .brownDwarf) {
            Body(name: "Gliese 229B", subtitle: "T7 Brown Dwarf", kind: .brownDwarf, mass: 70 * Phys.jupiterMass,
                 radius: 0.92 * Phys.jupiterRadius, dayLength: 8, temperature: 900, temperatureSpread: 40, pressure: 1_000,
                 surfaceColor: RGB(0.5, 0.2, 0.3), glowColor: RGB(0.9, 0.35, 0.35), seed: 403, age: 100_000)
        },
        NamedObject(name: "Teide 1", subtitle: "M8 Young Brown Dwarf", kind: .brownDwarf) {
            Body(name: "Teide 1", subtitle: "M8 Young Brown Dwarf", kind: .brownDwarf, mass: 57 * Phys.jupiterMass,
                 radius: 1.1 * Phys.jupiterRadius, dayLength: 6, temperature: 2_600, temperatureSpread: 40, pressure: 1_000,
                 surfaceColor: RGB(0.8, 0.35, 0.2), glowColor: RGB(1.0, 0.5, 0.25), seed: 404, age: 3_800)
        }
    ]

    static func small(_ name: String, _ sub: String, kind: BodyClass, r: Double, m: Double, t: Double,
                      color: RGB, pressure: Double = 0, tail: Bool = false, seed: UInt32) -> NamedObject {
        NamedObject(name: name, subtitle: sub, kind: kind) {
            Body(name: name, subtitle: sub, kind: kind, mass: m, radius: r, dayLength: 40, temperature: t,
                 temperatureSpread: 40, pressure: pressure, surfaceColor: color, glowColor: RGB(0.6, 0.85, 1.0),
                 cometTail: tail, seed: seed, age: 142_000, composition: kind == .comet ? .icyBody : nil)
        }
    }

    static let smallBodies: [NamedObject] = [
        NamedObject(name: "Moon", subtitle: "Natural Satellite", kind: .moon, make: Presets.moon),
        NamedObject(name: "Titan", subtitle: "Moon of Saturn", kind: .moon, make: Presets.titan),
        small("Io", "Volcanic Moon of Jupiter", kind: .moon, r: 1.8216e6, m: 8.932e22, t: 110, color: RGB(0.9, 0.8, 0.35), seed: 501),
        small("Europa", "Icy Ocean Moon of Jupiter", kind: .moon, r: 1.5608e6, m: 4.8e22, t: 102, color: RGB(0.85, 0.8, 0.72), seed: 502),
        small("Ganymede", "Largest Moon", kind: .moon, r: 2.6341e6, m: 1.4819e23, t: 110, color: RGB(0.6, 0.57, 0.52), seed: 503),
        small("Callisto", "Cratered Moon of Jupiter", kind: .moon, r: 2.4103e6, m: 1.0759e23, t: 134, color: RGB(0.45, 0.42, 0.38), seed: 504),
        small("Enceladus", "Geyser Moon of Saturn", kind: .moon, r: 2.521e5, m: 1.08e20, t: 75, color: RGB(0.95, 0.95, 0.97), seed: 505),
        small("Triton", "Retrograde Moon of Neptune", kind: .moon, r: 1.3534e6, m: 2.139e22, t: 38, color: RGB(0.8, 0.72, 0.7), seed: 506),
        small("Phobos", "Moon of Mars", kind: .asteroid, r: 1.11e4, m: 1.0659e16, t: 233, color: RGB(0.4, 0.37, 0.34), seed: 507),
        small("Ceres", "Dwarf Planet · Asteroid Belt", kind: .asteroid, r: 4.73e5, m: 9.38e20, t: 168, color: RGB(0.5, 0.5, 0.5), seed: 508),
        small("Vesta", "Protoplanet Asteroid", kind: .asteroid, r: 2.627e5, m: 2.59e20, t: 180, color: RGB(0.6, 0.58, 0.55), seed: 509),
        NamedObject(name: "Halley's Comet", subtitle: "Periodic Comet 1P/Halley", kind: .comet, make: Presets.halley),
        small("Hale-Bopp", "Great Comet of 1997", kind: .comet, r: 3e4, m: 1.3e16, t: 180, color: RGB(0.3, 0.3, 0.32), tail: true, seed: 510),
        small("ʻOumuamua", "Interstellar Object", kind: .asteroid, r: 1e2, m: 4e9, t: 200, color: RGB(0.55, 0.35, 0.3), seed: 511),
        small("Bennu", "Near-Earth Asteroid", kind: .asteroid, r: 2.45e2, m: 7.329e10, t: 260, color: RGB(0.25, 0.24, 0.23), seed: 512)
    ]
}
