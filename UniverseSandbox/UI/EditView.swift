import SwiftUI
import UniverseCore

// MARK: - Screen 3: Supervise & edit everything

struct EditView: View {
    @Bindable var model: AppModel
    let id: UUID
    @State private var baseMass: Double = 0
    @State private var confirmTrash = false

    var body: some View {
        // Observe live updates and edits so sliders and values track the body.
        let _ = model.tick
        let _ = model.editTick
        guard let b = model.sim.body(id) else { return AnyView(EmptyView()) }
        let u = model.units
        return AnyView(Form {
            Section("Identity") {
                TextField("Name", text: model.binding(id, \.name, default: ""))
                TextField("Classification / subtitle", text: model.binding(id, \.subtitle, default: ""))
                Picker("Transform into", selection: Binding(get: { b.kind }, set: { transform(to: $0) })) {
                    ForEach(BodyClass.allCases) { Text("\($0.emoji) \($0.title)").tag($0) }
                }
            }

            Section("Appearance") {
                ColorPicker("Surface color", selection: Binding(get: { b.surfaceColor.color },
                                                                 set: { c in model.update(id) { $0.surfaceColor = RGB(c) } }), supportsOpacity: false)
                ColorPicker("Atmosphere / glow color", selection: Binding(get: { b.glowColor.color },
                                                                          set: { c in model.update(id) { $0.glowColor = RGB(c) } }), supportsOpacity: false)
                Toggle("Polar jets", isOn: model.binding(id, \.polarJets, default: false))
                Toggle("Comet tail", isOn: model.binding(id, \.cometTail, default: false))
            }

            Section("Orbit") {
                Picker("Revolve around", selection: Binding<UUID?>(
                    get: { b.orbitParent },
                    set: { p in if let p { model.sim.revolve(id, around: p); model.editTick += 1 } else { model.update(id) { $0.orbitParent = nil } } })) {
                    Text("— Free flight —").tag(UUID?.none)
                    ForEach(model.sim.bodies.filter { $0.id != id }) { o in
                        Text("\(o.kind.emoji) \(o.name)").tag(UUID?.some(o.id))
                    }
                }
                let parentVel = model.parent(of: id)?.velocity ?? .zero
                let rel = simd_length_d(b.velocity - parentVel)
                SliderRow(title: "Orbital / travel speed", valueText: u.speed(rel),
                          value: Binding(get: { rel / 1000 }, set: { v in model.sim.setOrbitalSpeed(id, speed: v * 1000); model.editTick += 1 }),
                          range: 0...max(100, rel / 1000 * 3))
                Button("🌙 Spawn orbiting moon") {
                    if model.sim.spawnMoon(around: id) != nil {
                        model.editTick += 1
                        model.audio.spawn()
                    }
                }
                Toggle("Planetary rings", isOn: Binding(get: { b.rings != nil },
                                                        set: { on in model.update(id) { $0.rings = on ? Rings() : nil } }))
                if let r = b.rings {
                    SliderRow(title: "Ring inner edge", valueText: String(format: "%.2f R", r.inner),
                              value: Binding(get: { r.inner }, set: { v in model.update(id) { b in let outer = b.rings?.outer ?? 3; b.rings?.inner = min(v, outer - 0.05) } }),
                              range: 1.05...6)
                    SliderRow(title: "Ring outer edge (span)", valueText: String(format: "%.2f R", r.outer),
                              value: Binding(get: { r.outer }, set: { v in model.update(id) { b in let inner = b.rings?.inner ?? 1; b.rings?.outer = max(v, inner + 0.05) } }),
                              range: 1.2...10)
                    ColorPicker("Ring tint", selection: Binding(get: { r.tint.color }, set: { c in model.update(id) { $0.rings?.tint = RGB(c) } }),
                                supportsOpacity: false)
                }
            }

            Section("Physical") {
                SliderRow(title: "Diameter / width", valueText: u.diameter(b.diameter),
                          value: Binding(get: { b.diameter / 1000 }, set: { v in model.update(id) { $0.radius = v * 500 } }),
                          range: 0.1...5e9, log: true)
                SliderRow(title: "Mass multiplier", valueText: String(format: "×%@ · %@", UnitFormat.number(b.mass / max(baseMass, 1)), u.mass(b.mass)),
                          value: Binding(get: { b.mass / max(baseMass, 1) }, set: { m in model.update(id) { $0.mass = max(1, baseMass * m) } }),
                          range: 0.001...1000, log: true)
                SliderRow(title: "Age", valueText: String(format: "%@ Gs (%@ Gyr)", UnitFormat.number(b.age), UnitFormat.number(b.age * 1e9 / Phys.year / 1e9)),
                          value: model.binding(id, \.age, default: 0), range: 0...500_000)
                SliderRow(title: "Day length (rotation)", valueText: String(format: "%@ h", UnitFormat.number(abs(b.dayLength))),
                          value: Binding(get: { abs(b.dayLength) }, set: { v in model.update(id) { $0.dayLength = b.dayLength < 0 ? -v : v } }),
                          range: 0.1...10_000, log: true)
                Toggle("Retrograde rotation", isOn: Binding(get: { b.dayLength < 0 }, set: { r in model.update(id) { $0.dayLength = r ? -abs($0.dayLength) : abs($0.dayLength) } }))
            }

            Section("Climate") {
                SliderRow(title: "Average temperature", valueText: u.temperature(b.temperature),
                          value: Binding(get: { b.temperature }, set: { v in model.update(id) { $0.temperature = v; $0.baseTemperature = v; $0.recomputeLifeLikelihood() } }),
                          range: 3...60_000, log: true)
                SliderRow(title: "Min / max temperature spread", valueText: "± " + UnitFormat.number(b.temperatureSpread) + " K",
                          value: model.binding(id, \.temperatureSpread, default: 0), range: 0...500)
                SliderRow(title: "Atmospheric pressure", valueText: u.pressure(b.pressure),
                          value: Binding(get: { max(b.pressure, 1e-5) }, set: { v in model.update(id) { $0.pressure = v <= 1.01e-5 ? 0 : v; $0.recomputeLifeLikelihood() } }),
                          range: 1e-5...10_000, log: true)
                SliderRow(title: "Water depth", valueText: UnitFormat.number(b.waterDepth) + " m",
                          value: Binding(get: { b.waterDepth }, set: { v in model.update(id) { $0.waterDepth = v; $0.baseWaterDepth = v; $0.recomputeLifeLikelihood() } }),
                          range: 0...12_000)
                SliderRow(title: "Ozone layer", valueText: UnitFormat.number(b.ozone) + " DU",
                          value: Binding(get: { b.ozone }, set: { v in model.update(id) { $0.ozone = v; $0.recomputeLifeLikelihood() } }),
                          range: 0...600)
            }

            Section("Atmosphere balance") {
                let m = b.atmosphere.normalized
                gasSlider("O₂", m.o2) { mix, v in mix.o2 = v }
                gasSlider("N₂", m.n2) { mix, v in mix.n2 = v }
                gasSlider("CO₂", m.co2) { mix, v in mix.co2 = v }
            }

            Section("Material composition") {
                ForEach(b.composition.sorted.prefix(5), id: \.0.number) { e, f in
                    LabeledContent("\(e.name) (\(e.symbol))", value: String(format: "%.1f%%", f * 100))
                }
                Text("Edit all 118 elements on Screen 2 · Interior.").font(.caption).foregroundStyle(.secondary)
            }

            Section("Indices") {
                SliderRow(title: "Similarity to original", valueText: String(format: "%.0f%%", b.similarity),
                          value: model.binding(id, \.similarity, default: 100), range: 0...100)
                SliderRow(title: "Life likelihood", valueText: String(format: "%.1f%%", b.lifeLikelihood),
                          value: model.binding(id, \.lifeLikelihood, default: 0), range: 0...100)
                Button("Recalculate life likelihood from climate") { model.update(id) { $0.recomputeLifeLikelihood() } }
            }

            Section {
                Button(role: .destructive) { confirmTrash = true } label: {
                    Label("🗑️ Trash", systemImage: "trash").frame(maxWidth: .infinity)
                }
            } footer: {
                Text("Permanently erases \(b.name) from the universe.")
            }
        }
        .onAppear { baseMass = b.mass }
        .onChange(of: id) { _, _ in baseMass = model.sim.body(id)?.mass ?? 1 }
        .confirmationDialog("Erase \(b.name)?", isPresented: $confirmTrash, titleVisibility: .visible) {
            Button("Proceed", role: .destructive) { model.trash(id) }
            Button("Cancel", role: .cancel) {}
        })
    }

    private func gasSlider(_ name: String, _ value: Double, set: @escaping (inout AtmosphereMix, Double) -> Void) -> some View {
        SliderRow(title: name, valueText: String(format: value < 0.01 && value > 0 ? "%.2f%%" : "%.1f%%", value * 100),
                  value: Binding(get: { value * 100 }, set: { v in
                      model.update(id) { b in
                          var mix = b.atmosphere.normalized
                          set(&mix, v / 100)
                          // Remaining share goes to "other" so the mix stays normalized.
                          mix.other = max(0, 1 - mix.o2 - mix.n2 - mix.co2)
                          b.atmosphere = mix.normalized
                          b.recomputeLifeLikelihood()
                      }
                  }), range: 0...100)
    }

    /// Changes class and nudges properties so the new class looks and behaves plausibly.
    private func transform(to kind: BodyClass) {
        model.update(id) { b in
            b.kind = kind
            b.subtitle = kind.title
            switch kind {
            case .blackHole:
                b.radius = Phys.schwarzschildRadius(mass: b.mass)
                b.rings = Rings(inner: 2.6, outer: 7, tint: RGB(1, 0.6, 0.25))
                b.polarJets = true
                b.glowColor = RGB(1, 0.55, 0.2)
                b.temperature = 0.0001; b.baseTemperature = 0.0001
            case .star:
                if b.temperature < 2_000 { b.temperature = 5_772; b.baseTemperature = 5_772 }
                let c = RGB.blackbody(b.temperature)
                b.surfaceColor = c; b.glowColor = c
                b.rings = nil
            case .brownDwarf:
                if b.temperature < 300 { b.temperature = 1_200; b.baseTemperature = 1_200 }
            case .comet:
                b.cometTail = true
            default:
                if b.radius < 1_000 { b.radius = Phys.earthRadius * 0.5 }
            }
            b.similarity = max(0, b.similarity - 25)
        }
    }
}
