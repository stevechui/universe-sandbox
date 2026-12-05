import Foundation

public enum CatalogCategory: String, CaseIterable, Identifiable, Sendable {
    case stars, blackHoles, planets, gasGiants, exoplanets, brownDwarfs, smallBodies

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .stars: return "Stars"
        case .blackHoles: return "Black Holes"
        case .planets: return "Planets"
        case .gasGiants: return "Gas Giants"
        case .exoplanets: return "Exoplanets"
        case .brownDwarfs: return "Brown Dwarfs"
        case .smallBodies: return "Moons & Small Bodies"
        }
    }

    public var emoji: String {
        switch self {
        case .stars: return "⭐️"
        case .blackHoles: return "🕳️"
        case .planets: return "🌍"
        case .gasGiants: return "🪐"
        case .exoplanets: return "🔭"
        case .brownDwarfs: return "🟤"
        case .smallBodies: return "🌑"
        }
    }

    /// Number of entries in this category (named + procedural). Totals 5,250,000.
    public var count: Int {
        switch self {
        case .stars: return 1_500_000
        case .blackHoles: return 250_000
        case .planets: return 1_000_000
        case .gasGiants: return 750_000
        case .exoplanets: return 1_000_000
        case .brownDwarfs: return 250_000
        case .smallBodies: return 500_000
        }
    }

    var seedSalt: UInt64 { UInt64(CatalogCategory.allCases.firstIndex(of: self)! + 1) &* 0x1000_0000_0000 }
}

public struct CatalogItem: Identifiable, Hashable, Sendable {
    public let category: CatalogCategory
    public let index: Int
    public let name: String
    public let subtitle: String
    public let kind: BodyClass
    public var id: String { "\(category.rawValue)#\(index)" }
}

/// A virtual catalog of 5,250,000+ deterministic celestial objects. Nothing is stored: each entry is
/// generated on demand from (category, index), with real named objects occupying the first indices.
public enum Catalog {
    public static var totalCount: Int { CatalogCategory.allCases.reduce(0) { $0 + $1.count } }

    public static func item(_ category: CatalogCategory, _ index: Int) -> CatalogItem {
        let named = NamedObjects.list(category)
        if index < named.count {
            let n = named[index]
            return CatalogItem(category: category, index: index, name: n.name, subtitle: n.subtitle, kind: n.kind)
        }
        let j = index - named.count
        let (name, kind, subtitle) = proceduralName(category, j)
        return CatalogItem(category: category, index: index, name: name, subtitle: subtitle, kind: kind)
    }

    /// Builds the full body for a catalog item.
    public static func makeBody(_ item: CatalogItem) -> Body {
        let named = NamedObjects.list(item.category)
        var b: Body
        if item.index < named.count {
            b = named[item.index].make()
        } else {
            b = proceduralBody(item)
        }
        b.id = UUID()
        b.catalogID = item.id
        return b
    }

    // MARK: Procedural naming (invertible so search can jump to any serial number)

    static let starPrefixes = ["HD", "HIP", "Gaia DR3", "GJ", "TYC", "Kepler"]
    static let bhPrefixes = ["XTE J", "MAXI J", "GRS", "Swift J", "Gaia BH"]
    static let planetPrefixes = ["Terra", "KOI", "Rocky"]
    static let giantPrefixes = ["Jovian", "Saturnian", "Neptunian"]
    static let exoPrefixes = ["Kepler-", "TOI-", "WASP-", "HD ", "GJ ", "Gaia DR3 ", "K2-", "HAT-P-"]
    static let dwarfPrefixes = ["WISE J", "2MASS J", "Luhman", "Teide"]
    static let smallPrefixes = ["Asteroid", "Comet C/", "Moonlet"]
    static let planetLetters = ["b", "c", "d", "e", "f", "g"]

    static func prefixes(_ c: CatalogCategory) -> [String] {
        switch c {
        case .stars: return starPrefixes
        case .blackHoles: return bhPrefixes
        case .planets: return planetPrefixes
        case .gasGiants: return giantPrefixes
        case .exoplanets: return exoPrefixes
        case .brownDwarfs: return dwarfPrefixes
        case .smallBodies: return smallPrefixes
        }
    }

    static let serialBase = 100

    static func proceduralName(_ c: CatalogCategory, _ j: Int) -> (String, BodyClass, String) {
        let pre = prefixes(c)
        let p = j % pre.count
        let prefix = pre[p]
        switch c {
        case .stars:
            let serial = j / pre.count + serialBase
            var rng = rng(c, j)
            let spectral = ["O", "B", "A", "F", "G", "K", "M"][weightedSpectral(&rng)]
            let sep = prefix == "Kepler" ? "-" : " "
            return ("\(prefix)\(sep)\(serial)", .star, "\(spectral)-type Star")
        case .blackHoles:
            let serial = j / pre.count + serialBase
            return ("\(prefix)\(serial)", .blackHole, "Stellar-Mass Black Hole")
        case .planets:
            let serial = j / pre.count + serialBase
            var rng = rng(c, j)
            let ocean = rng.unit() < 0.25
            return ("\(prefix)-\(serial)", ocean ? .oceanPlanet : .rockyPlanet, ocean ? "Ocean World" : "Terrestrial Planet")
        case .gasGiants:
            let serial = j / pre.count + serialBase
            let ice = prefix == "Neptunian"
            return ("\(prefix) \(serial)", ice ? .iceGiant : .gasGiant, ice ? "Ice Giant" : "Gas Giant")
        case .exoplanets:
            let k = j / pre.count
            let letter = planetLetters[k % planetLetters.count]
            let serial = k / planetLetters.count + serialBase
            var rng = rng(c, j)
            let roll = rng.unit()
            let kind: BodyClass = roll < 0.35 ? .rockyPlanet : roll < 0.5 ? .oceanPlanet : roll < 0.85 ? .gasGiant : .iceGiant
            let sub = kind == .gasGiant ? "Hot/Cold Jupiter Exoplanet" : kind == .iceGiant ? "Mini-Neptune Exoplanet" : "Super-Earth Exoplanet"
            return ("\(prefix)\(serial) \(letter)", kind, sub)
        case .brownDwarfs:
            let serial = j / pre.count + serialBase
            return ("\(prefix) \(serial)", .brownDwarf, "Substellar Brown Dwarf")
        case .smallBodies:
            let serial = j / pre.count + serialBase
            switch p {
            case 0: return ("(\(serial)) \(prefix)", .asteroid, "Main-Belt Asteroid")
            case 1: return ("\(prefix)\(1900 + serial % 126) \(serial)", .comet, "Long-Period Comet")
            default: return ("\(prefix) \(serial)", .moon, "Irregular Moon")
            }
        }
    }

    /// Search: matches named objects, then decodes "<prefix> <number>" patterns into procedural entries.
    public static func search(_ query: String, in category: CatalogCategory? = nil, limit: Int = 60) -> [CatalogItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        let lower = q.lowercased()
        let cats = category.map { [$0] } ?? CatalogCategory.allCases
        var out: [CatalogItem] = []

        for c in cats {
            for (i, n) in NamedObjects.list(c).enumerated() where n.name.lowercased().contains(lower) {
                out.append(item(c, i))
            }
        }

        // Extract the trailing serial number and the textual prefix.
        let digits = q.reversed().drop { !$0.isNumber }.prefix { $0.isNumber }
        if let serial = Int(String(digits.reversed())), serial >= serialBase {
            let text = q.prefix { !$0.isNumber }.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " -(/"))
            for c in cats {
                let pre = prefixes(c)
                let named = NamedObjects.list(c).count
                for (p, prefix) in pre.enumerated() {
                    let pl = prefix.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " -/"))
                    guard text.isEmpty || pl.hasPrefix(text) || text.hasPrefix(pl) else { continue }
                    if c == .exoplanets {
                        for (li, _) in planetLetters.enumerated() {
                            let j = ((serial - serialBase) * planetLetters.count + li) * pre.count + p
                            if j + named < c.count { out.append(item(c, j + named)) }
                        }
                    } else {
                        let j = (serial - serialBase) * pre.count + p
                        if j + named < c.count { out.append(item(c, j + named)) }
                    }
                }
            }
        }
        // Raw catalog index: "#12345"
        if q.hasPrefix("#"), let idx = Int(q.dropFirst()) {
            for c in cats where idx < c.count { out.append(item(c, idx)) }
        }
        var seen = Set<String>()
        return Array(out.filter { seen.insert($0.id).inserted }.prefix(limit))
    }

    // MARK: Procedural bodies

    static func rng(_ c: CatalogCategory, _ j: Int) -> SplitMix64 {
        SplitMix64(seed: c.seedSalt ^ UInt64(j) &* 0x2545_F491_4F6C_DD1D)
    }

    static func weightedSpectral(_ rng: inout SplitMix64) -> Int {
        let r = rng.unit()
        // Skewed towards common K/M dwarfs but keeps bright classes visible.
        let cdf = [0.02, 0.08, 0.18, 0.32, 0.52, 0.74, 1.0]
        return cdf.firstIndex { r < $0 } ?? 6
    }

    static func proceduralBody(_ item: CatalogItem) -> Body {
        let j = item.index - NamedObjects.list(item.category).count
        var rng = rng(item.category, j)
        let seed = UInt32(truncatingIfNeeded: rng.next())
        _ = rng.next()
        let age = rng.range(1_000, 400_000)
        switch item.kind {
        case .star:
            var nameRng = self.rng(item.category, j)   // same stream as proceduralName → matching subtitle
            let cls = weightedSpectral(&nameRng)
            let temps: [(Double, Double)] = [(30_000, 45_000), (10_000, 30_000), (7_500, 10_000), (6_000, 7_500), (5_200, 6_000), (3_700, 5_200), (2_400, 3_700)]
            let t = rng.range(temps[cls].0, temps[cls].1)
            let giant = rng.unit() < 0.06
            let rSun = giant ? rng.logRange(10, 800) : pow(t / 5_772, 1.6) * rng.range(0.8, 1.2)
            let mSun = giant ? rng.range(0.8, 25) : pow(rSun, 1.25)
            let col = RGB.blackbody(t)
            return Body(name: item.name, subtitle: giant ? "Giant \(item.subtitle)" : item.subtitle, kind: .star,
                        mass: mSun * Phys.sunMass, radius: max(0.08, rSun) * Phys.sunRadius, dayLength: rng.range(20, 900),
                        temperature: t, temperatureSpread: 0, surfaceColor: col, glowColor: col, polarJets: false, seed: seed, age: age)
        case .blackHole:
            let m = rng.logRange(3, 80) * Phys.sunMass
            return blackHole(name: item.name, subtitle: item.subtitle, mass: m, seed: seed, age: age)
        case .rockyPlanet, .oceanPlanet:
            let rE = rng.logRange(0.3, 2.2)
            let ocean = item.kind == .oceanPlanet
            let t = ocean ? rng.range(240, 330) : rng.range(80, 900)
            var b = Body(name: item.name, subtitle: item.subtitle, kind: item.kind, mass: Phys.earthMass * pow(rE, 3.7) * rng.range(0.7, 1.2),
                         radius: rE * Phys.earthRadius, dayLength: rng.logRange(8, 2_000), temperature: t,
                         temperatureSpread: rng.range(10, 150), pressure: rng.logRange(0.001, 90),
                         waterDepth: ocean ? rng.range(500, 12_000) : (rng.unit() < 0.2 ? rng.range(0, 800) : 0),
                         ozone: ocean ? rng.range(0, 400) : rng.range(0, 30),
                         atmosphere: ocean ? AtmosphereMix(o2: rng.range(0, 0.3), n2: rng.range(0.5, 0.9), co2: rng.range(0, 0.05), other: 0.01) : .venus,
                         surfaceColor: ocean ? RGB(rng.range(0.15, 0.4), rng.range(0.35, 0.55), rng.range(0.2, 0.35))
                                             : RGB(rng.range(0.45, 0.85), rng.range(0.35, 0.6), rng.range(0.25, 0.5)),
                         glowColor: RGB(rng.range(0.4, 0.8), rng.range(0.6, 0.9), 1), seed: seed, age: age)
            b.recomputeLifeLikelihood()
            return b
        case .gasGiant, .iceGiant:
            let ice = item.kind == .iceGiant
            let rJ = ice ? rng.range(0.3, 0.5) : rng.range(0.7, 1.9)
            let base = ice ? RGB(rng.range(0.3, 0.6), rng.range(0.6, 0.85), rng.range(0.8, 1.0))
                           : RGB(rng.range(0.7, 0.95), rng.range(0.55, 0.8), rng.range(0.35, 0.6))
            return Body(name: item.name, subtitle: item.subtitle, kind: item.kind,
                        mass: (ice ? rng.range(0.04, 0.08) : rng.range(0.3, 10)) * Phys.jupiterMass, radius: rJ * Phys.jupiterRadius,
                        dayLength: rng.range(9, 20), temperature: rng.range(60, 1_500), temperatureSpread: 10, pressure: 1_000,
                        atmosphere: .hydrogen, surfaceColor: base, glowColor: base,
                        rings: rng.unit() < 0.35 ? Rings(inner: rng.range(1.2, 1.5), outer: rng.range(1.8, 2.6), tint: base) : nil,
                        seed: seed, age: age)
        case .brownDwarf:
            let t = rng.range(400, 2_500)
            let col = RGB.blackbody(max(1_000, t))
            return Body(name: item.name, subtitle: item.subtitle, kind: .brownDwarf, mass: rng.range(13, 80) * Phys.jupiterMass,
                        radius: rng.range(0.8, 1.1) * Phys.jupiterRadius, dayLength: rng.range(2, 10), temperature: t,
                        temperatureSpread: 50, pressure: 1_000, surfaceColor: RGB(col.r * 0.8, col.g * 0.45, col.b * 0.4),
                        glowColor: col, seed: seed, age: age)
        case .moon, .asteroid, .comet:
            let comet = item.kind == .comet
            let r = item.kind == .moon ? rng.logRange(1e4, 1.5e6) : rng.logRange(5e2, 4.5e5)
            return Body(name: item.name, subtitle: item.subtitle, kind: item.kind, mass: (comet ? 600 : 2_500) * 4 / 3 * .pi * r * r * r,
                        radius: r, dayLength: rng.range(3, 300), temperature: rng.range(40, 250), temperatureSpread: 60,
                        surfaceColor: .gray(rng.range(0.3, 0.75)), glowColor: RGB(0.6, 0.85, 1.0), cometTail: comet,
                        seed: seed, age: age, composition: comet ? .icyBody : nil)
        }
    }

    public static func blackHole(name: String, subtitle: String, mass: Double, seed: UInt32, age: Double) -> Body {
        Body(name: name, subtitle: subtitle, kind: .blackHole, mass: mass, radius: Phys.schwarzschildRadius(mass: mass),
             dayLength: 0.001, temperature: 0.0001, temperatureSpread: 0, surfaceColor: RGB(0, 0, 0),
             glowColor: RGB(1.0, 0.55, 0.2), rings: Rings(inner: 2.6, outer: 7, tint: RGB(1.0, 0.6, 0.25)),
             polarJets: true, seed: seed, age: age, composition: Composition([1: 0.75, 2: 0.25]))
    }
}
