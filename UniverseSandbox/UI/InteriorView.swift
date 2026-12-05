import SwiftUI
import UniverseCore

// MARK: - Screen 2: Interior cross-section + 118-element periodic table editor

struct InteriorView: View {
    @Bindable var model: AppModel
    let id: UUID
    @State private var search = ""
    @State private var selectedZ: Int? = nil

    var body: some View {
        let _ = model.tick
        let _ = model.editTick
        let b = model.sim.body(id)
        let comp = b?.composition ?? Composition([1: 1])
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let b {
                    CrossSectionView(subject: b)
                        .frame(height: 240)
                }

                Text("Core presets").font(.caption.weight(.semibold))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(Composition.presets, id: \.0) { name, preset in
                            Button(name) { model.update(id) { $0.composition = preset } }
                                .buttonStyle(.bordered).controlSize(.small)
                        }
                    }
                }

                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search elements (name, symbol or number)", text: $search)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                .padding(8).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))

                PeriodicTableView(composition: comp, search: search, selected: $selectedZ)

                if let z = selectedZ {
                    let e = PeriodicTable.element(z)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("#\(e.number) \(e.name) (\(e.symbol))").font(.headline)
                            Spacer()
                            Text(e.category.title).font(.caption).foregroundStyle(e.category.color)
                        }
                        SliderRow(title: "Share of total mass", valueText: String(format: "%.2f%%", comp.fraction(of: z) * 100),
                                  value: Binding(get: { comp.fraction(of: z) * 100 },
                                                 set: { v in model.update(id) { $0.composition.set(z, to: v / 100) } }),
                                  range: 0...100)
                        Text("Other elements rebalance automatically so the total stays 100%.").font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(12).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                }

                Text("Material composition").font(.caption.weight(.semibold))
                ForEach(comp.sorted.prefix(12), id: \.0.number) { e, f in
                    HStack {
                        Text(e.symbol).font(.body.monospaced().weight(.bold)).frame(width: 32)
                            .foregroundStyle(e.category.color)
                        Slider(value: Binding(get: { f * 100 }, set: { v in model.update(id) { $0.composition.set(e.number, to: v / 100) } }),
                               in: 0...100)
                        Text(String(format: "%5.1f%%", f * 100)).font(.caption.monospacedDigit()).frame(width: 52, alignment: .trailing)
                        Button { model.update(id) { $0.composition.remove(e.number) } } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                }
            }
            .padding()
        }
    }
}

/// Radial core-to-crust cutaway. Elements are layered by density (heaviest at the centre);
/// each layer's radius comes from its cumulative volume share.
struct CrossSectionView: View {
    let subject: CelestialBody

    struct Layer { var name: String; var outer: Double; var color: Color }

    static func layers(for b: CelestialBody) -> [Layer] {
        let parts = b.composition.fractions.map { (PeriodicTable.element($0.key), $0.value) }
            .sorted { $0.0.density > $1.0.density }
        let totalVol = parts.reduce(0.0) { $0 + $1.1 / $1.0.density }
        guard totalVol > 0 else { return [] }
        var layers: [Layer] = []
        var cum = 0.0
        var pendingName: [String] = []
        for (i, (e, f)) in parts.enumerated() {
            cum += f / e.density / totalVol
            pendingName.append(e.symbol)
            // Merge trace elements into the next layer so the picture stays readable.
            if f < 0.03 && i < parts.count - 1 { continue }
            let r = b.radius * cbrt(min(1, cum))
            layers.append(Layer(name: pendingName.joined(separator: "/"), outer: r, color: e.category.color))
            pendingName = []
        }
        if let last = layers.last, last.outer < b.radius { layers[layers.count - 1].outer = b.radius }
        return layers
    }

    var body: some View {
        let ls = CrossSectionView.layers(for: subject)
        let bodyRadius = subject.radius
        return Canvas { ctx, size in
            let c = CGPoint(x: size.width * 0.36, y: size.height / 2)
            let R = min(size.width * 0.34, size.height * 0.46)
            // Outer surface.
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - R, y: c.y - R, width: R * 2, height: R * 2)), with: .color(subject.surfaceColor.color.opacity(0.9)))
            // Layers drawn from outside in, as a 270° cutaway wedge.
            for (i, l) in ls.enumerated().reversed() {
                let r = R * CGFloat(l.outer / bodyRadius)
                var wedge = Path()
                wedge.move(to: c)
                wedge.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(180), clockwise: false)
                wedge.closeSubpath()
                let shade = 0.55 + 0.45 * Double(i) / Double(max(1, ls.count - 1))
                ctx.fill(wedge, with: .color(l.color.opacity(shade)))
                ctx.stroke(wedge, with: .color(.black.opacity(0.35)), lineWidth: 0.5)
            }
            // Labels with boundary radii.
            for (i, l) in ls.enumerated() {
                let r = R * CGFloat(l.outer / bodyRadius)
                let y = c.y - r
                var tick = Path(); tick.move(to: CGPoint(x: c.x, y: y)); tick.addLine(to: CGPoint(x: size.width * 0.74, y: y))
                ctx.stroke(tick, with: .color(.white.opacity(0.25)), style: StrokeStyle(lineWidth: 0.5, dash: [2, 2]))
                let text = Text("\(l.name) · \(UnitFormat.number(l.outer / 1000)) km").font(.system(size: 9, weight: .semibold)).foregroundStyle(l.color)
                let labelY = min(size.height - 8, max(8, y + CGFloat(i) * 0))
                ctx.draw(text, at: CGPoint(x: size.width * 0.75, y: labelY), anchor: .leading)
            }
        }
    }
}

struct PeriodicTableView: View {
    let composition: Composition
    let search: String
    @Binding var selected: Int?

    var body: some View {
        let matches = Set(PeriodicTable.search(search).map(\.number))
        let cell: CGFloat = 34
        ScrollView(.horizontal, showsIndicators: true) {
            ZStack(alignment: .topLeading) {
                ForEach(PeriodicTable.elements) { e in
                    let share = composition.fraction(of: e.number)
                    let rowOffset: CGFloat = e.row >= 8 ? 10 : 0
                    Button { selected = e.number } label: {
                        VStack(spacing: 0) {
                            Text("\(e.number)").font(.system(size: 7)).opacity(0.8)
                            Text(e.symbol).font(.system(size: 12, weight: .bold))
                        }
                        .frame(width: cell - 2, height: cell - 2)
                        .background(e.category.color.opacity(share > 0 ? 0.55 + 0.45 * min(1, share * 3) : 0.22), in: RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(selected == e.number ? Color.white : (share > 0 ? Color.white.opacity(0.6) : .clear), lineWidth: selected == e.number ? 2 : 1))
                        .opacity(matches.contains(e.number) ? 1 : 0.18)
                    }
                    .buttonStyle(.plain)
                    .offset(x: CGFloat(e.column - 1) * cell, y: CGFloat(e.row - 1) * cell + rowOffset)
                    .accessibilityLabel("\(e.name), \(String(format: "%.1f", share * 100)) percent")
                }
            }
            .frame(width: cell * 18, height: cell * 9 + 10, alignment: .topLeading)
            .foregroundStyle(.white)
        }
    }
}
