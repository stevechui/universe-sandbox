import Foundation

public enum ElementCategory: String, Codable, CaseIterable, Sendable {
    case alkali, alkaline, transition, postTransition, metalloid, nonmetal, halogen, noble, lanthanide, actinide, unknown

    public var title: String {
        switch self {
        case .alkali: return "Alkali metal"
        case .alkaline: return "Alkaline earth"
        case .transition: return "Transition metal"
        case .postTransition: return "Post-transition"
        case .metalloid: return "Metalloid"
        case .nonmetal: return "Nonmetal"
        case .halogen: return "Halogen"
        case .noble: return "Noble gas"
        case .lanthanide: return "Lanthanide"
        case .actinide: return "Actinide"
        case .unknown: return "Unknown"
        }
    }
}

public struct Element: Identifiable, Hashable, Sendable {
    public let number: Int
    public let symbol: String
    public let name: String
    public let category: ElementCategory
    /// Approximate density of the condensed element in g/cm³ (used for interior layering).
    public let density: Double
    /// Position in the standard 18-column table layout. Row 8/9 = lanthanide/actinide rows.
    public let column: Int
    public let row: Int
    public var id: Int { number }
}

public enum PeriodicTable {
    // symbol, name, density (g/cm³)
    private static let raw: [(String, String, Double)] = [
        ("H","Hydrogen",0.07),("He","Helium",0.12),("Li","Lithium",0.53),("Be","Beryllium",1.85),("B","Boron",2.34),
        ("C","Carbon",2.27),("N","Nitrogen",0.81),("O","Oxygen",1.14),("F","Fluorine",1.5),("Ne","Neon",1.2),
        ("Na","Sodium",0.97),("Mg","Magnesium",1.74),("Al","Aluminium",2.70),("Si","Silicon",2.33),("P","Phosphorus",1.82),
        ("S","Sulfur",2.07),("Cl","Chlorine",1.56),("Ar","Argon",1.4),("K","Potassium",0.86),("Ca","Calcium",1.55),
        ("Sc","Scandium",2.99),("Ti","Titanium",4.51),("V","Vanadium",6.0),("Cr","Chromium",7.19),("Mn","Manganese",7.21),
        ("Fe","Iron",7.87),("Co","Cobalt",8.9),("Ni","Nickel",8.91),("Cu","Copper",8.96),("Zn","Zinc",7.14),
        ("Ga","Gallium",5.91),("Ge","Germanium",5.32),("As","Arsenic",5.73),("Se","Selenium",4.81),("Br","Bromine",3.1),
        ("Kr","Krypton",2.16),("Rb","Rubidium",1.53),("Sr","Strontium",2.64),("Y","Yttrium",4.47),("Zr","Zirconium",6.52),
        ("Nb","Niobium",8.57),("Mo","Molybdenum",10.28),("Tc","Technetium",11.5),("Ru","Ruthenium",12.45),("Rh","Rhodium",12.41),
        ("Pd","Palladium",12.02),("Ag","Silver",10.49),("Cd","Cadmium",8.65),("In","Indium",7.31),("Sn","Tin",7.26),
        ("Sb","Antimony",6.68),("Te","Tellurium",6.24),("I","Iodine",4.93),("Xe","Xenon",3.06),("Cs","Caesium",1.93),
        ("Ba","Barium",3.51),("La","Lanthanum",6.15),("Ce","Cerium",6.77),("Pr","Praseodymium",6.77),("Nd","Neodymium",7.01),
        ("Pm","Promethium",7.26),("Sm","Samarium",7.52),("Eu","Europium",5.24),("Gd","Gadolinium",7.9),("Tb","Terbium",8.23),
        ("Dy","Dysprosium",8.55),("Ho","Holmium",8.8),("Er","Erbium",9.07),("Tm","Thulium",9.32),("Yb","Ytterbium",6.9),
        ("Lu","Lutetium",9.84),("Hf","Hafnium",13.31),("Ta","Tantalum",16.69),("W","Tungsten",19.25),("Re","Rhenium",21.02),
        ("Os","Osmium",22.59),("Ir","Iridium",22.56),("Pt","Platinum",21.45),("Au","Gold",19.3),("Hg","Mercury",13.53),
        ("Tl","Thallium",11.85),("Pb","Lead",11.34),("Bi","Bismuth",9.78),("Po","Polonium",9.2),("At","Astatine",6.4),
        ("Rn","Radon",4.4),("Fr","Francium",2.48),("Ra","Radium",5.5),("Ac","Actinium",10.07),("Th","Thorium",11.72),
        ("Pa","Protactinium",15.37),("U","Uranium",19.1),("Np","Neptunium",20.45),("Pu","Plutonium",19.82),("Am","Americium",13.67),
        ("Cm","Curium",13.51),("Bk","Berkelium",14.78),("Cf","Californium",15.1),("Es","Einsteinium",8.84),("Fm","Fermium",9.7),
        ("Md","Mendelevium",10.3),("No","Nobelium",9.9),("Lr","Lawrencium",15.6),("Rf","Rutherfordium",23.2),("Db","Dubnium",29.3),
        ("Sg","Seaborgium",35.0),("Bh","Bohrium",37.1),("Hs","Hassium",40.7),("Mt","Meitnerium",37.4),("Ds","Darmstadtium",34.8),
        ("Rg","Roentgenium",28.7),("Cn","Copernicium",14.0),("Nh","Nihonium",16.0),("Fl","Flerovium",11.4),("Mc","Moscovium",13.5),
        ("Lv","Livermorium",12.9),("Ts","Tennessine",7.2),("Og","Oganesson",7.2)
    ]

    public static let elements: [Element] = (1...118).map { z in
        let (sym, name, dens) = raw[z - 1]
        let (col, row) = layout(z)
        return Element(number: z, symbol: sym, name: name, category: category(z), density: dens, column: col, row: row)
    }

    public static func element(_ z: Int) -> Element { elements[max(1, min(118, z)) - 1] }

    public static func element(symbol: String) -> Element? {
        elements.first { $0.symbol.caseInsensitiveCompare(symbol) == .orderedSame }
    }

    public static func search(_ query: String) -> [Element] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return elements }
        return elements.filter {
            $0.name.lowercased().contains(q) || $0.symbol.lowercased() == q || "\($0.number)" == q
        }
    }

    /// Standard 18-column layout (1-based column, 1-based row; rows 8–9 = f-block).
    static func layout(_ z: Int) -> (Int, Int) {
        switch z {
        case 1: return (1, 1)
        case 2: return (18, 1)
        case 3...4: return (z - 2, 2)
        case 5...10: return (z + 8, 2)
        case 11...12: return (z - 10, 3)
        case 13...18: return (z, 3)
        case 19...36: return (z - 18, 4)
        case 37...54: return (z - 36, 5)
        case 55...56: return (z - 54, 6)
        case 57...71: return (z - 54, 8)      // La–Lu, f-block row (cols 3–17)
        case 72...86: return (z - 68, 6)
        case 87...88: return (z - 86, 7)
        case 89...103: return (z - 86, 9)     // Ac–Lr
        default: return (z - 100, 7)          // 104–118
        }
    }

    static func category(_ z: Int) -> ElementCategory {
        switch z {
        case 1, 6, 7, 8, 15, 16, 34: return .nonmetal
        case 9, 17, 35, 53, 85, 117: return .halogen
        case 2, 10, 18, 36, 54, 86, 118: return .noble
        case 3, 11, 19, 37, 55, 87: return .alkali
        case 4, 12, 20, 38, 56, 88: return .alkaline
        case 5, 14, 32, 33, 51, 52: return .metalloid
        case 57...71: return .lanthanide
        case 89...103: return .actinide
        case 13, 31, 49, 50, 81, 82, 83, 84, 113, 114, 115, 116: return .postTransition
        case 109...112: return .unknown
        default: return .transition
        }
    }
}

/// Material composition as mass fractions per element (atomic number → fraction, sums to 1).
public struct Composition: Codable, Hashable, Sendable {
    public private(set) var fractions: [Int: Double]

    public init(_ fractions: [Int: Double]) {
        self.fractions = fractions.filter { $0.value > 0 }
        normalize()
    }

    public func fraction(of z: Int) -> Double { fractions[z] ?? 0 }

    /// Sorted (element, fraction) pairs, largest first.
    public var sorted: [(Element, Double)] {
        fractions.sorted { $0.value > $1.value }.map { (PeriodicTable.element($0.key), $0.value) }
    }

    /// Sets one element's share and proportionally rebalances all others so the total stays 100%.
    public mutating func set(_ z: Int, to value: Double) {
        let v = max(0, min(1, value))
        let others = fractions.filter { $0.key != z }
        let otherSum = others.values.reduce(0, +)
        var next: [Int: Double] = [:]
        if otherSum > 0 {
            let scale = (1 - v) / otherSum
            for (k, f) in others { next[k] = f * scale }
        } else if v < 1 {
            // Nothing else to rebalance into: give the remainder to hydrogen (or helium if editing H).
            next[z == 1 ? 2 : 1] = 1 - v
        }
        if v > 0 { next[z] = v }
        fractions = next.filter { $0.value > 1e-9 }
        normalize()
    }

    public mutating func remove(_ z: Int) {
        fractions[z] = nil
        if fractions.isEmpty { fractions = [1: 1] }
        normalize()
    }

    private mutating func normalize() {
        let s = fractions.values.reduce(0, +)
        guard s > 0 else { fractions = [1: 1]; return }
        for k in fractions.keys { fractions[k]! /= s }
    }

    /// Mass-weighted mean density of the components (g/cm³).
    public var meanDensity: Double {
        // Harmonic mean by mass fraction: total volume = Σ f/ρ.
        let inv = fractions.reduce(0.0) { $0 + $1.value / PeriodicTable.element($1.key).density }
        return inv > 0 ? 1 / inv : 1
    }

    // MARK: Presets

    public static let hydrogenHeliumStar = Composition([1: 0.735, 2: 0.248, 8: 0.008, 6: 0.004, 26: 0.0016, 10: 0.0016, 7: 0.001, 14: 0.0007, 12: 0.0005])
    public static let carbonOxygenNeonGiant = Composition([6: 0.35, 8: 0.40, 10: 0.15, 12: 0.05, 2: 0.05])
    public static let siliconIronCore = Composition([14: 0.40, 26: 0.40, 16: 0.10, 28: 0.06, 12: 0.04])
    public static let ironSiliconOxygenPlanet = Composition([26: 0.321, 8: 0.301, 14: 0.151, 12: 0.139, 16: 0.029, 28: 0.018, 20: 0.015, 13: 0.014, 24: 0.012])
    public static let goldPlatinumUranium = Composition([79: 0.40, 78: 0.35, 92: 0.25])
    public static let gasGiant = Composition([1: 0.71, 2: 0.24, 6: 0.02, 7: 0.01, 8: 0.01, 14: 0.01])
    public static let iceGiant = Composition([1: 0.15, 2: 0.05, 8: 0.45, 6: 0.15, 7: 0.10, 14: 0.05, 26: 0.05])
    public static let icyBody = Composition([8: 0.55, 1: 0.07, 6: 0.12, 14: 0.12, 26: 0.08, 12: 0.06])

    public static let presets: [(String, Composition)] = [
        ("H/He Star", hydrogenHeliumStar),
        ("C/O/Ne Giant", carbonOxygenNeonGiant),
        ("Si/Fe Core", siliconIronCore),
        ("Fe/Si/O Planet", ironSiliconOxygenPlanet),
        ("Au/Pt/U Core", goldPlatinumUranium)
    ]

    public static func preset(for kind: BodyClass) -> Composition {
        switch kind {
        case .star, .brownDwarf: return hydrogenHeliumStar
        case .blackHole: return Composition([1: 0.75, 2: 0.25])
        case .gasGiant: return gasGiant
        case .iceGiant: return iceGiant
        case .comet: return icyBody
        case .rockyPlanet, .oceanPlanet, .moon, .asteroid: return ironSiliconOxygenPlanet
        }
    }
}
