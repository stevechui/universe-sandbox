import Foundation

public typealias Vec3 = SIMD3<Double>

public struct RGB: Codable, Hashable, Sendable {
    public var r: Double, g: Double, b: Double
    public init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }

    public static let white = RGB(1, 1, 1)

    /// Approximate blackbody color for a temperature in Kelvin.
    public static func blackbody(_ t: Double) -> RGB {
        let k = max(1000, min(40000, t)) / 100
        var r: Double, g: Double, b: Double
        if k <= 66 {
            r = 255
            g = 99.4708025861 * log(k) - 161.1195681661
            b = k <= 19 ? 0 : 138.5177312231 * log(k - 10) - 305.0447927307
        } else {
            r = 329.698727446 * pow(k - 60, -0.1332047592)
            g = 288.1221695283 * pow(k - 60, -0.0755148492)
            b = 255
        }
        func c(_ v: Double) -> Double { max(0, min(255, v)) / 255 }
        return RGB(c(r), c(g), c(b))
    }
}

public enum BodyClass: String, Codable, CaseIterable, Identifiable, Sendable {
    case star, blackHole, rockyPlanet, oceanPlanet, gasGiant, iceGiant, brownDwarf, moon, asteroid, comet

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .star: return "Star"
        case .blackHole: return "Black Hole"
        case .rockyPlanet: return "Rocky Planet"
        case .oceanPlanet: return "Ocean World"
        case .gasGiant: return "Gas Giant"
        case .iceGiant: return "Ice Giant"
        case .brownDwarf: return "Brown Dwarf"
        case .moon: return "Moon"
        case .asteroid: return "Asteroid"
        case .comet: return "Comet"
        }
    }

    public var emoji: String {
        switch self {
        case .star: return "☀️"
        case .blackHole: return "🕳️"
        case .rockyPlanet: return "🪨"
        case .oceanPlanet: return "🌍"
        case .gasGiant: return "🪐"
        case .iceGiant: return "🔵"
        case .brownDwarf: return "🟤"
        case .moon: return "🌑"
        case .asteroid: return "☄️"
        case .comet: return "💫"
        }
    }

    /// Whether the body emits its own light (affects terminator shading and habitable zones).
    public var isLuminous: Bool { self == .star || self == .brownDwarf }

    /// Shader index used by the renderer.
    public var shaderIndex: Int32 {
        switch self {
        case .star: return 0
        case .blackHole: return 1
        case .rockyPlanet: return 2
        case .oceanPlanet: return 3
        case .gasGiant: return 4
        case .iceGiant: return 5
        case .brownDwarf: return 6
        case .moon: return 7
        case .asteroid: return 8
        case .comet: return 9
        }
    }
}

public struct Rings: Codable, Hashable, Sendable {
    /// Inner and outer radius as multiples of the body radius.
    public var inner: Double
    public var outer: Double
    public var tint: RGB
    public init(inner: Double = 1.3, outer: Double = 2.3, tint: RGB = RGB(0.86, 0.78, 0.62)) {
        self.inner = inner; self.outer = outer; self.tint = tint
    }
}

/// Atmospheric gas balance as fractions (normalized to sum to 1).
public struct AtmosphereMix: Codable, Hashable, Sendable {
    public var o2: Double, n2: Double, co2: Double, other: Double
    public init(o2: Double = 0.21, n2: Double = 0.78, co2: Double = 0.0004, other: Double = 0.0096) {
        self.o2 = o2; self.n2 = n2; self.co2 = co2; self.other = other
    }
    public static let earth = AtmosphereMix()
    public static let venus = AtmosphereMix(o2: 0, n2: 0.035, co2: 0.965, other: 0)
    public static let mars = AtmosphereMix(o2: 0.0013, n2: 0.027, co2: 0.95, other: 0.0217)
    public static let hydrogen = AtmosphereMix(o2: 0, n2: 0, co2: 0, other: 1)

    public var normalized: AtmosphereMix {
        let s = o2 + n2 + co2 + other
        guard s > 0 else { return AtmosphereMix(o2: 0, n2: 0, co2: 0, other: 1) }
        return AtmosphereMix(o2: o2 / s, n2: n2 / s, co2: co2 / s, other: other / s)
    }
}

/// A single simulated celestial body. All physical quantities are SI unless noted.
public struct Body: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var subtitle: String
    public var kind: BodyClass

    // Dynamics
    public var mass: Double            // kg
    public var radius: Double          // m
    public var position: Vec3          // m
    public var velocity: Vec3          // m/s
    public var orbitParent: UUID?

    // Rotation
    public var dayLength: Double       // hours (rotation period)
    public var rotationPhase: Double   // radians

    // Climate
    public var baseTemperature: Double // K: equilibrium average temperature
    public var temperature: Double     // K: current average (laser heating, cooling)
    public var temperatureSpread: Double // K: (max - min) / 2
    public var pressure: Double        // atm
    public var waterDepth: Double      // m (average ocean depth)
    public var baseWaterDepth: Double  // m (water before heating; recondenses on cooling)
    public var ozone: Double           // Dobson Units
    public var atmosphere: AtmosphereMix

    // Appearance
    public var surfaceColor: RGB
    public var glowColor: RGB
    public var rings: Rings?
    public var polarJets: Bool
    public var cometTail: Bool
    public var seed: UInt32

    // Meta
    public var age: Double             // gigaseconds
    public var composition: Composition
    public var similarity: Double      // 0...100
    public var lifeLikelihood: Double  // 0...100
    public var catalogID: String?

    public init(id: UUID = UUID(), name: String, subtitle: String = "", kind: BodyClass,
                mass: Double, radius: Double, position: Vec3 = .zero, velocity: Vec3 = .zero,
                dayLength: Double = 24, temperature: Double = 288, temperatureSpread: Double = 40,
                pressure: Double = 0, waterDepth: Double = 0, ozone: Double = 0,
                atmosphere: AtmosphereMix = .hydrogen, surfaceColor: RGB = RGB(0.6, 0.6, 0.6),
                glowColor: RGB = RGB(0.5, 0.7, 1.0), rings: Rings? = nil, polarJets: Bool = false,
                cometTail: Bool = false, seed: UInt32 = 0, age: Double = 145,
                composition: Composition? = nil, similarity: Double = 100, lifeLikelihood: Double = 0,
                catalogID: String? = nil) {
        self.id = id
        self.name = name
        self.subtitle = subtitle.isEmpty ? kind.title : subtitle
        self.kind = kind
        self.mass = mass
        self.radius = radius
        self.position = position
        self.velocity = velocity
        self.orbitParent = nil
        self.dayLength = dayLength
        self.rotationPhase = Double(seed % 628) / 100
        self.baseTemperature = temperature
        self.temperature = temperature
        self.temperatureSpread = temperatureSpread
        self.pressure = pressure
        self.waterDepth = waterDepth
        self.baseWaterDepth = waterDepth
        self.ozone = ozone
        self.atmosphere = atmosphere
        self.surfaceColor = surfaceColor
        self.glowColor = glowColor
        self.rings = rings
        self.polarJets = polarJets
        self.cometTail = cometTail
        self.seed = seed
        self.age = age
        self.composition = composition ?? Composition.preset(for: kind)
        self.similarity = similarity
        self.lifeLikelihood = lifeLikelihood
        self.catalogID = catalogID
    }

    // MARK: Derived quantities

    public var diameter: Double { radius * 2 }
    public var volume: Double { 4.0 / 3.0 * .pi * radius * radius * radius }
    /// Bulk density in g/cm³.
    public var density: Double { mass / volume / 1000 }
    /// Column (areal) density in g/cm²: mass per cross-sectional area.
    public var arealDensity: Double { mass * 1000 / (.pi * radius * radius * 1e4) }
    public var surfaceGravity: Double { Phys.G * mass / (radius * radius) }
    public var speed: Double { simd_length_d(velocity) }
    public var minTemperature: Double { max(2.7, temperature - temperatureSpread) }
    public var maxTemperature: Double { temperature + temperatureSpread }
    public var isMolten: Bool { temperature > 750 && !kind.isGaseous }
    public var isFrozen: Bool { temperature < 140 && !kind.isGaseous }
    public var isBoiling: Bool { temperature > 373 && waterDepth > 0 && !kind.isGaseous }

    /// Luminosity in watts (0 for non-luminous bodies).
    public var luminosity: Double {
        kind.isLuminous ? Phys.luminosity(radius: radius, temperature: temperature) : 0
    }

    /// Recomputes the life-likelihood index from climate parameters (0–100).
    public mutating func recomputeLifeLikelihood() {
        lifeLikelihood = Habitability.lifeLikelihood(self)
    }
}

extension BodyClass {
    public var isGaseous: Bool {
        switch self {
        case .star, .gasGiant, .iceGiant, .brownDwarf, .blackHole: return true
        default: return false
        }
    }
}

@inline(__always) public func simd_length_d(_ v: Vec3) -> Double { (v * v).sum().squareRoot() }
@inline(__always) public func simd_length2_d(_ v: Vec3) -> Double { (v * v).sum() }

public enum Habitability {
    /// Simple heuristic life-likelihood index based on liquid water, temperature, pressure, ozone and O₂.
    public static func lifeLikelihood(_ b: Body) -> Double {
        if b.kind.isGaseous || b.kind == .comet { return 0 }
        let t = b.temperature
        // Temperature suitability peaks around 288 K and falls to 0 outside 230–370 K.
        let tScore = max(0, 1 - pow((t - 290) / 75, 2))
        let water = min(1, b.waterDepth / 1500)
        let press = b.pressure <= 0 ? 0 : max(0, 1 - pow(log10(b.pressure) / 1.5, 2))
        let ozone = min(1, b.ozone / 300)
        let mix = b.atmosphere.normalized
        let oxygen = min(1, mix.o2 / 0.21)
        let gravity = b.surfaceGravity / 9.81
        let gScore = max(0, 1 - pow(log2(max(gravity, 0.01)) / 2.5, 2))
        let score = tScore * (0.25 + 0.75 * water) * (0.2 + 0.8 * press) * (0.5 + 0.3 * ozone + 0.2 * oxygen) * (0.4 + 0.6 * gScore)
        return max(0, min(100, score * 100))
    }
}
