import SwiftUI
import UniverseCore

extension AppModel {
    /// Two-way binding to a property of a live body.
    func binding<T>(_ id: UUID, _ kp: WritableKeyPath<Body, T>, default d: T) -> Binding<T> {
        Binding(
            get: { self.sim.body(id)?[keyPath: kp] ?? d },
            set: { v in self.update(id) { $0[keyPath: kp] = v } }
        )
    }

    /// The body this one orbits: explicit orbit parent if alive, otherwise the Hill-sphere primary.
    func parent(of id: UUID) -> Body? {
        guard let i = sim.index(of: id) else { return nil }
        if let p = sim.bodies[i].orbitParent, let pb = sim.body(p) { return pb }
        return Orbits.dominantAttractor(of: i, in: sim.bodies).map { sim.bodies[$0] }
    }
}

/// The 3-screen supervising monitor (opens on double-tap).
struct MonitorView: View {
    @Bindable var model: AppModel

    // Deliberately does NOT observe `tick`/`editTick`: re-creating the toolbar 10×/s swallows taps.
    // Each screen observes those itself.
    var body: some View {
        NavigationStack {
            Group {
                if let id = model.selectedID {
                    VStack(spacing: 0) {
                        Picker("Screen", selection: $model.monitorScreen) {
                            Text("1 · Situation").tag(0)
                            Text("2 · Interior").tag(1)
                            Text("3 · Edit").tag(2)
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal).padding(.bottom, 8)
                        switch model.monitorScreen {
                        case 0: SituationView(model: model, id: id)
                        case 1: InteriorView(model: model, id: id)
                        default: EditView(model: model, id: id)
                        }
                    }
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .principal) { MonitorTitle(model: model, id: id) }
                        ToolbarItem(placement: .topBarLeading) {
                            Button {
                                if model.trackedID == id { model.trackedID = nil } else { model.track(id) }
                            } label: {
                                Label(model.trackedID == id ? "Tracking" : "Track",
                                      systemImage: model.trackedID == id ? "scope" : "location")
                            }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button { model.monitorOpen = false } label: { Image(systemName: "xmark.circle.fill") }
                                .accessibilityLabel("Close monitor")
                        }
                    }
                } else {
                    ContentUnavailableView("No body selected", systemImage: "scope",
                                           description: Text("Double-tap a celestial body to supervise it."))
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

/// Title that refreshes on edits (renames) without re-creating the toolbar buttons.
struct MonitorTitle: View {
    let model: AppModel
    let id: UUID

    var body: some View {
        let _ = model.editTick
        if let b = model.sim.body(id) {
            Text("\(b.kind.emoji) \(b.name)").font(.headline).lineLimit(1)
        }
    }
}

// MARK: - Screen 1: Situation (read-only telemetry)

struct SituationView: View {
    @Bindable var model: AppModel
    let id: UUID

    var body: some View {
        let _ = model.tick
        let _ = model.editTick
        if let b = model.sim.body(id) {
            content(b)
        }
    }

    @ViewBuilder private func content(_ b: CelestialBody) -> some View {
        let u = model.units
        let parent = model.parent(of: b.id)
        let relSpeed = parent.map { simd_length_d(b.velocity - $0.velocity) } ?? b.speed
        let year = parent.flatMap { Orbits.period(of: b, around: $0) }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(b.subtitle).font(.subheadline).foregroundStyle(.secondary)
                SizeComparisonView(subject: b)
                Picker("Units", selection: $model.units) {
                    ForEach(UnitSystem.allCases) { Text($0.shortTitle).tag($0) }
                }
                .pickerStyle(.segmented)

                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                    row("Diameter / width", u.diameter(b.diameter))
                    row("Mass", u.mass(b.mass))
                    row("Density", String(format: "%.3f g/cm³ · %@ g/cm²", b.density, UnitFormat.scientific(b.arealDensity)))
                    row("Surface gravity", u.gravity(b.surfaceGravity))
                    row(parent.map { "Speed (vs \($0.name))" } ?? "Travel speed", u.speed(relSpeed))
                    row("Age", String(format: "%@ Gs · %@ Gyr", UnitFormat.number(b.age), UnitFormat.number(b.age * 1e9 / Phys.year / 1e9)))
                    row("Length of year", year.map { UnitFormat.duration($0) } ?? "— (unbound)")
                    row("Length of day", UnitFormat.duration(abs(b.dayLength) * Phys.hour) + (b.dayLength < 0 ? " (retrograde)" : ""))
                    row("Temperature min / avg / max", "\(u.temperature(b.minTemperature)) / \(u.temperature(b.temperature)) / \(u.temperature(b.maxTemperature))")
                    row("Atmospheric pressure", u.pressure(b.pressure))
                    row("Water depth", UnitFormat.number(b.waterDepth) + " m")
                    row("Ozone layer", UnitFormat.number(b.ozone) + " DU")
                    row("Similarity to original", String(format: "%.0f%%", b.similarity))
                    row("Life likelihood index", String(format: "%.1f%%", b.lifeLikelihood))
                    row("State", stateText(b))
                }

                AtmosphereChart(mix: b.atmosphere, pressure: b.pressure)
            }
            .padding()
        }
    }

    private func stateText(_ b: CelestialBody) -> String {
        if b.isMolten { return "🌋 Molten crust (> 750 K)" }
        if b.isBoiling { return "♨️ Oceans boiling" }
        if b.isFrozen { return "🧊 Frozen (< 140 K)" }
        if b.temperature > b.baseTemperature + 5 { return "🔥 Cooling down" }
        return "Stable"
    }

    @ViewBuilder private func row(_ title: String, _ value: String) -> some View {
        GridRow {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.callout.monospacedDigit()).textSelection(.enabled)
        }
    }
}

struct AtmosphereChart: View {
    let mix: AtmosphereMix
    let pressure: Double

    var body: some View {
        let m = mix.normalized
        let parts: [(String, Double, Color)] = [("O₂", m.o2, .cyan), ("N₂", m.n2, .blue), ("CO₂", m.co2, .orange), ("Other (H₂/He/Ar…)", m.other, .purple)]
        VStack(alignment: .leading, spacing: 6) {
            Text("Atmospheric gas composition").font(.caption.weight(.semibold))
            if pressure <= 0 {
                Text("No atmosphere").font(.caption).foregroundStyle(.secondary)
            } else {
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        ForEach(parts, id: \.0) { p in
                            Rectangle().fill(p.2).frame(width: geo.size.width * p.1)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .frame(height: 16)
                HStack(spacing: 10) {
                    ForEach(parts, id: \.0) { p in
                        HStack(spacing: 4) {
                            Circle().fill(p.2).frame(width: 8, height: 8)
                            Text("\(p.0) \(String(format: p.1 < 0.01 && p.1 > 0 ? "%.2f" : "%.0f", p.1 * 100))%").font(.caption2)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 1:1 real-life size comparison

struct SizeComparisonView: View {
    let subject: CelestialBody
    @State private var reference: Reference = .earth
    @State private var zoom: Double = 1
    @GestureState private var pinch: Double = 1

    enum Reference: String, CaseIterable, Identifiable {
        case solarSystem = "Solar System Lineup", everest = "Mt. Everest", usa = "Continental USA", moon = "Moon",
             mars = "Mars", earth = "Earth", jupiter = "Jupiter", sun = "Sun", betelgeuse = "Betelgeuse", stephenson = "Stephenson 2-18"
        var id: String { rawValue }

        /// Characteristic size in meters (diameter, height for Everest, width for USA, total width for the lineup).
        var size: Double {
            switch self {
            case .solarSystem: return SizeComparisonView.lineup.reduce(0) { $0 + $1.1 } * 1.15
            case .everest: return 8_849
            case .usa: return 4_500_000
            case .moon: return 3_474_800
            case .mars: return 6_779_000
            case .earth: return 12_742_000
            case .jupiter: return 139_820_000
            case .sun: return 1_391_400_000
            case .betelgeuse: return 764 * 2 * Phys.sunRadius
            case .stephenson: return 2_150 * 2 * Phys.sunRadius
            }
        }
        var color: Color {
            switch self {
            case .everest: return .white
            case .usa: return .green
            case .moon: return .gray
            case .mars: return .orange
            case .earth: return .blue
            case .jupiter: return Color(red: 0.85, green: 0.7, blue: 0.5)
            case .sun: return .yellow
            case .betelgeuse, .stephenson: return .red
            case .solarSystem: return .white
            }
        }
    }

    static let lineup: [(String, Double, Color)] = [
        ("Mercury", 4_879_400, .gray), ("Venus", 12_103_600, .yellow), ("Earth", 12_742_000, .blue), ("Mars", 6_779_000, .orange),
        ("Jupiter", 139_820_000, Color(red: 0.85, green: 0.7, blue: 0.5)), ("Saturn", 116_460_000, Color(red: 0.9, green: 0.8, blue: 0.55)),
        ("Uranus", 50_724_000, .cyan), ("Neptune", 49_244_000, .blue)
    ]

    var body: some View {
        let z = zoom * pinch
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("1:1 Real-Life Size").font(.caption.weight(.semibold))
                Spacer()
                Menu {
                    Picker("Compare with", selection: $reference) {
                        ForEach(Reference.allCases) { Text($0.rawValue).tag($0) }
                    }
                } label: {
                    Text("vs \(reference.rawValue)").font(.caption.weight(.semibold))
                }
            }
            Canvas { ctx, size in draw(&ctx, size: size, zoom: z) }
                .frame(height: 170)
                .background(Color.black, in: RoundedRectangle(cornerRadius: 12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .gesture(MagnifyGesture().updating($pinch) { v, s, _ in s = v.magnification }
                    .onEnded { v in zoom = max(0.25, min(250, zoom * v.magnification)) })
            HStack {
                Text(String(format: "%.2fx", z)).font(.caption2.monospacedDigit()).frame(width: 52, alignment: .leading)
                LogSlider(value: $zoom, range: 0.25...250)
            }
            Text(volumeText).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var volumeText: String {
        let d = subject.diameter
        switch reference {
        case .everest, .usa, .solarSystem:
            return String(format: "%@ is %@ × the %@ of %@.", subject.name, UnitFormat.number(d / reference.size),
                          reference == .everest ? "height" : "width", reference.rawValue)
        default:
            let ratio = pow(d / reference.size, 3)
            return ratio >= 1
                ? "Volume: \(UnitFormat.number(ratio)) × \(reference.rawValue) (≈ \(UnitFormat.number(ratio)) \(reference.rawValue)s fit inside)."
                : "Volume: \(UnitFormat.number(ratio)) × \(reference.rawValue) (≈ \(UnitFormat.number(1 / ratio)) would fit inside \(reference.rawValue))."
        }
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, zoom: Double) {
        let d = subject.diameter
        let largest = max(d, reference.size)
        let scale = size.width * 0.42 / largest * zoom   // points per meter
        let baseline = size.height - 22
        // Body (left).
        let rb = d / 2 * scale
        let bc = CGPoint(x: size.width * 0.27, y: baseline - rb)
        let bodyColor = subject.surfaceColor.color
        circle(&ctx, bc, rb, bodyColor, glow: subject.kind.isLuminous)
        label(&ctx, subject.name, CGPoint(x: bc.x, y: baseline + 11))

        // Reference (right).
        let rx = size.width * 0.72
        switch reference {
        case .everest:
            let h = reference.size * scale
            var p = Path()
            p.move(to: CGPoint(x: rx - h * 1.2, y: baseline)); p.addLine(to: CGPoint(x: rx, y: baseline - h)); p.addLine(to: CGPoint(x: rx + h * 1.2, y: baseline))
            ctx.fill(p, with: .color(.white.opacity(0.85)))
        case .usa:
            let w = reference.size * scale, h = w * 0.55
            ctx.fill(Path(roundedRect: CGRect(x: rx - w / 2, y: baseline - h, width: w, height: h), cornerRadius: min(w, h) * 0.2),
                     with: .color(.green.opacity(0.75)))
        case .solarSystem:
            var x = rx - reference.size * scale / 2
            for (_, dia, col) in SizeComparisonView.lineup {
                let r = dia / 2 * scale
                circle(&ctx, CGPoint(x: x + r, y: baseline - r), r, col, glow: false)
                x += dia * scale * 1.15
            }
        default:
            let r = reference.size / 2 * scale
            circle(&ctx, CGPoint(x: rx, y: baseline - r), r, reference.color, glow: reference == .sun || reference == .betelgeuse || reference == .stephenson)
        }
        label(&ctx, reference.rawValue, CGPoint(x: rx, y: baseline + 11))
        var line = Path(); line.move(to: CGPoint(x: 0, y: baseline)); line.addLine(to: CGPoint(x: size.width, y: baseline))
        ctx.stroke(line, with: .color(.white.opacity(0.2)), lineWidth: 1)
    }

    private func circle(_ ctx: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ col: Color, glow: Bool) {
        let r = max(r, 0.6)
        if glow {
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.5, y: c.y - r * 1.5, width: r * 3, height: r * 3)),
                     with: .radialGradient(Gradient(colors: [col.opacity(0.5), .clear]), center: c, startRadius: r, endRadius: r * 1.5))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(Gradient(colors: [col, col.opacity(0.45)]), center: CGPoint(x: c.x - r * 0.3, y: c.y - r * 0.3), startRadius: 0, endRadius: r * 1.3))
    }

    private func label(_ ctx: inout GraphicsContext, _ s: String, _ p: CGPoint) {
        ctx.draw(Text(s).font(.system(size: 10, weight: .semibold)).foregroundStyle(.white.opacity(0.8)), at: p)
    }
}

