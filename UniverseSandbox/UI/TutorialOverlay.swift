import SwiftUI

/// 40-step animated walkthrough. Tap anywhere to advance; Skip to dismiss.
struct TutorialOverlay: View {
    @Bindable var model: AppModel
    @State private var step = 0

    var body: some View {
        let s = TutorialStep.all[step]
        ZStack {
            Color.black.opacity(0.78).ignoresSafeArea()
            VStack(spacing: 16) {
                HStack {
                    Text("Step \(step + 1) of \(TutorialStep.all.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Spacer()
                    Button("Skip") { model.finishTutorial() }.buttonStyle(.bordered)
                }
                TimelineView(.animation) { tl in
                    Canvas { ctx, size in
                        TutorialAnimation.draw(s.animation, ctx: &ctx, size: size,
                                               t: tl.date.timeIntervalSinceReferenceDate)
                    }
                }
                .frame(height: 220)
                .background(Color(red: 0.02, green: 0.03, blue: 0.08), in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.1)))
                Text(s.title).font(.title3.weight(.bold)).multilineTextAlignment(.center)
                Text(s.text).font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                ProgressView(value: Double(step + 1), total: Double(TutorialStep.all.count))
                Text(step == TutorialStep.all.count - 1 ? "Tap to start exploring" : "Tap anywhere to continue")
                    .font(.caption).foregroundStyle(.tertiary)
            }
            .padding(22)
            .frame(maxWidth: 520)
            .foregroundStyle(.white)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            model.audio.click()
            if step < TutorialStep.all.count - 1 { withAnimation(.easeInOut(duration: 0.2)) { step += 1 } }
            else { model.finishTutorial() }
        }
    }
}

struct TutorialStep {
    enum Anim { case orbit, pan, pinch, doubleTap, track, monitor, sizeCompare, units, interior, periodic, edit, jets,
                     moons, rings, trash, inventory, spawnTap, slingshot, timeForward, timeReverse, laser, boil, magma,
                     cool, collision, habitable, trueScale, jazz, settings }
    let title: String
    let text: String
    let animation: Anim

    static let all: [TutorialStep] = [
        .init(title: "Welcome to My Universe Sandbox", text: "A photorealistic astrophysics simulator in your hands.", animation: .orbit),
        .init(title: "A Living Cosmos", text: "Every body attracts every other with Newtonian gravity, in real time.", animation: .orbit),
        .init(title: "Pan Your Vision", text: "Drag empty space with one finger to move the camera.", animation: .pan),
        .init(title: "Pinch to Zoom", text: "Pinch in and out to zoom continuously.", animation: .pinch),
        .init(title: "From 0.00001× to 1000×", text: "Zoom out to see a whole galaxy neighbourhood, or in to a single moon.", animation: .pinch),
        .init(title: "Trackpad & Mouse", text: "On iPad, scroll with a trackpad or mouse to zoom too.", animation: .pinch),
        .init(title: "Recenter", text: "Lost in space? The Recenter button brings you home.", animation: .orbit),
        .init(title: "Double-Tap to Track", text: "Double-tap any body to lock the camera onto its trajectory.", animation: .doubleTap),
        .init(title: "Follow the Trajectory", text: "The camera rides along while the universe moves around you.", animation: .track),
        .init(title: "The Supervising Monitor", text: "Tracking opens a 3-screen monitor for the body.", animation: .monitor),
        .init(title: "Screen 1 · Situation", text: "Read-only telemetry: size, mass, density, gravity, speed, age and climate.", animation: .monitor),
        .init(title: "1:1 Size Comparison", text: "Compare against Everest, the USA, Earth, Jupiter, the Sun, Betelgeuse and more.", animation: .sizeCompare),
        .init(title: "Unit Switcher", text: "Metric SI, Earth-relative, Gas-Giant or Stellar units at a tap.", animation: .units),
        .init(title: "Screen 2 · Interior", text: "A live core-to-crust cutaway with layer radii in km.", animation: .interior),
        .init(title: "118-Element Periodic Table", text: "Tap any element from Hydrogen to Oganesson to change its share.", animation: .periodic),
        .init(title: "Core Presets", text: "One-tap compositions: H/He Star, Si/Fe Core, Au/Pt/U Core and more.", animation: .periodic),
        .init(title: "Screen 3 · Edit Everything", text: "Rename, recolor, transform, resize, re-mass, age, heat or cool any body.", animation: .edit),
        .init(title: "Jets, Tails & Glow", text: "Toggle polar jets, comet tails and atmosphere glow colors.", animation: .jets),
        .init(title: "Change Orbits", text: "Make a body revolve around any other and set its orbital speed.", animation: .orbit),
        .init(title: "Spawn Moons", text: "Add orbiting moons to any body with a single button.", animation: .moons),
        .init(title: "Planetary Rings", text: "Enable rings and tune their span and tint.", animation: .rings),
        .init(title: "The Trash Can", text: "Scroll to the bottom of Screen 3: 🗑️ Trash → Proceed erases a body.", animation: .trash),
        .init(title: "5,250,000+ Objects", text: "The Inventory holds stars, black holes, planets, exoplanets, brown dwarfs and moons.", animation: .inventory),
        .init(title: "Spawn Brush", text: "Pick an object, then tap space repeatedly to place copies in orbit.", animation: .spawnTap),
        .init(title: "Done ✕", text: "The brush stays armed until you tap Done ✕ or switch tools.", animation: .spawnTap),
        .init(title: "Slingshot Launch", text: "Drag backwards from where you want it and release to launch.", animation: .slingshot),
        .init(title: "Gravity-Curved Preview", text: "The dashed path bends with the gravity of nearby massive bodies.", animation: .slingshot),
        .init(title: "Time Warp Forward", text: "Speed time up to +300,000 years every second.", animation: .timeForward),
        .init(title: "Reverse Time", text: "Run time backwards down to −30,000 years per second.", animation: .timeReverse),
        .init(title: "Fine Seconds", text: "−1s, 0s, 1s, +1s, 1m, 1h and 1d buttons give exact control.", animation: .timeForward),
        .init(title: "Extreme Warp Mode", text: "At huge warps orbits switch to exact Kepler motion to stay stable.", animation: .timeForward),
        .init(title: "The Space Laser", text: "Arm the laser and hold over a body to pour energy into it.", animation: .laser),
        .init(title: "Boiling Oceans", text: "Above 373 K oceans boil away into rising steam.", animation: .boil),
        .init(title: "Magma Fissures", text: "Above 750 K the crust cracks and glows with magma.", animation: .magma),
        .init(title: "Cooling & Freezing", text: "Bodies cool with simulated time; below 140 K they freeze over.", animation: .cool),
        .init(title: "Collisions & Accretion", text: "Impacts make shockwaves and debris; the survivor grows by cube-root volume.", animation: .collision),
        .init(title: "Habitable Zones", text: "Green rings show where liquid water can exist, from L ∝ R²T⁴.", animation: .habitable),
        .init(title: "1:1 True Scale", text: "See real sizes and distances: the Sun is 109 × Earth, 1 AU is 149,597,870 km.", animation: .trueScale),
        .init(title: "Space Jazz & SFX", text: "Toggle a synthesized jazz loop and astrophysics sound effects.", animation: .jazz),
        .init(title: "Settings", text: "Reset the universe, pick default units and see the multiplayer room code UNIV-42.", animation: .settings)
    ]
}

enum TutorialAnimation {
    static func planet(_ ctx: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ col: Color, glow: Bool = false) {
        if glow {
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 2, y: c.y - r * 2, width: r * 4, height: r * 4)),
                     with: .radialGradient(Gradient(colors: [col.opacity(0.6), .clear]), center: c, startRadius: r * 0.8, endRadius: r * 2))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(Gradient(colors: [col, col.opacity(0.35)]), center: CGPoint(x: c.x - r * 0.35, y: c.y - r * 0.35),
                                       startRadius: 0, endRadius: r * 1.4))
    }

    static func finger(_ ctx: inout GraphicsContext, _ p: CGPoint, pressed: Bool = true) {
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - 13, y: p.y - 13, width: 26, height: 26)), with: .color(.white.opacity(pressed ? 0.55 : 0.25)))
        ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 13, y: p.y - 13, width: 26, height: 26)), with: .color(.white), lineWidth: 1.5)
    }

    static func ring(_ ctx: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ col: Color, _ w: CGFloat = 1.5) {
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(col), lineWidth: w)
    }

    static func text(_ ctx: inout GraphicsContext, _ s: String, _ p: CGPoint, size: CGFloat = 12, color: Color = .white) {
        ctx.draw(Text(s).font(.system(size: size, weight: .semibold)).foregroundStyle(color), at: p)
    }

    static func draw(_ a: TutorialStep.Anim, ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let ph = t.truncatingRemainder(dividingBy: 4) / 4   // 0…1 loop
        let ang = t * 0.9
        func orbitPt(_ r: CGFloat, _ a: Double) -> CGPoint { CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a)) * 0.9) }

        switch a {
        case .orbit, .track:
            planet(&ctx, c, 18, .yellow, glow: true)
            ring(&ctx, c, 55, .white.opacity(0.15)); ring(&ctx, c, 90, .white.opacity(0.15))
            let e = orbitPt(55, ang); let m = orbitPt(90, ang * 0.6 + 2)
            planet(&ctx, e, 7, .blue); planet(&ctx, m, 9, .orange)
            if a == .track { ring(&ctx, e, 14, .cyan, 2); text(&ctx, "Tracking Earth", CGPoint(x: c.x, y: size.height - 16), color: .cyan) }
        case .pan:
            let off = CGFloat(sin(t * 1.5)) * 60
            planet(&ctx, CGPoint(x: c.x + off, y: c.y), 20, .yellow, glow: true)
            planet(&ctx, CGPoint(x: c.x + off + 70, y: c.y - 30), 8, .blue)
            finger(&ctx, CGPoint(x: c.x + off, y: c.y + 60))
        case .pinch:
            let s = 1 + 0.6 * CGFloat(sin(t * 1.4))
            planet(&ctx, c, 16 * s, .yellow, glow: true)
            planet(&ctx, CGPoint(x: c.x + 60 * s, y: c.y), 6 * s, .blue)
            finger(&ctx, CGPoint(x: c.x - 40 * s, y: c.y + 40 * s)); finger(&ctx, CGPoint(x: c.x + 40 * s, y: c.y - 40 * s))
            text(&ctx, String(format: "%.2fx", Double(s)), CGPoint(x: c.x, y: size.height - 16))
        case .doubleTap:
            planet(&ctx, c, 22, .blue)
            let k = ph < 0.5 ? ph * 2 : (ph - 0.5) * 2
            ring(&ctx, c, 22 + CGFloat(k) * 40, .white.opacity(1 - k), 2)
            finger(&ctx, CGPoint(x: c.x + 6, y: c.y + 6), pressed: (ph * 8).truncatingRemainder(dividingBy: 2) < 1)
            text(&ctx, "×2", CGPoint(x: c.x + 40, y: c.y - 30), size: 16)
        case .monitor, .edit:
            let w = min(size.width - 40, 300)
            let screens = ["Situation", "Interior", "Edit"]
            let active = a == .edit ? 2 : Int(t / 1.5) % 3
            for i in 0..<3 {
                let r = CGRect(x: c.x - w / 2 + CGFloat(i) * w / 3 + 3, y: 20, width: w / 3 - 6, height: 26)
                ctx.fill(Path(roundedRect: r, cornerRadius: 8), with: .color(i == active ? .cyan.opacity(0.5) : .white.opacity(0.1)))
                text(&ctx, screens[i], CGPoint(x: r.midX, y: r.midY), size: 11)
            }
            for j in 0..<5 {
                let y = 64 + CGFloat(j) * 28
                ctx.fill(Path(roundedRect: CGRect(x: c.x - w / 2, y: y, width: w, height: 20), cornerRadius: 5), with: .color(.white.opacity(0.07)))
                let fill = a == .edit ? CGFloat(0.5 + 0.4 * sin(t * 1.3 + Double(j))) : CGFloat(0.3 + 0.1 * Double(j))
                ctx.fill(Path(roundedRect: CGRect(x: c.x - w / 2, y: y, width: w * fill, height: 20), cornerRadius: 5), with: .color(.cyan.opacity(0.35)))
            }
        case .sizeCompare:
            let k = 0.5 + 0.5 * sin(t)
            planet(&ctx, CGPoint(x: c.x - 60, y: c.y + 40 - 8), 8, .blue)
            planet(&ctx, CGPoint(x: c.x + 40, y: c.y + 40 - 90 * CGFloat(k) - 0), 10 + 80 * CGFloat(k), .yellow, glow: false)
            text(&ctx, "Earth", CGPoint(x: c.x - 60, y: c.y + 62)); text(&ctx, k > 0.5 ? "Sun 109×" : "Jupiter 11×", CGPoint(x: c.x + 40, y: c.y + 62))
        case .units:
            let opts = ["km · kg · K", "R⊕ · M⊕ · °C", "R_J · M_J · bar", "R☉ · M☉ · °F"]
            let i = Int(t / 1.2) % 4
            text(&ctx, opts[i], c, size: 22, color: .cyan)
            text(&ctx, "Diameter: " + ["12,742 km", "1.00 D⊕", "0.09 D_J", "0.009 D☉"][i], CGPoint(x: c.x, y: c.y + 36))
        case .interior:
            let layers: [(CGFloat, Color)] = [(80, .brown), (62, .orange), (40, .red), (22, .yellow)]
            for (r, col) in layers { ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(col.opacity(0.85))) }
            let sweep = Angle.degrees(t * 40)
            var cut = Path(); cut.move(to: c); cut.addArc(center: c, radius: 84, startAngle: sweep, endAngle: sweep + .degrees(70), clockwise: false)
            ctx.fill(cut, with: .color(.black.opacity(0.5)))
        case .periodic:
            let cols = 18, rows = 7
            let cell = min((size.width - 20) / CGFloat(cols), 18)
            let hi = Int(t * 3) % (cols * rows)
            for r in 0..<rows { for col in 0..<cols {
                if r == 0 && col > 0 && col < 17 { continue }
                if (r == 1 || r == 2) && col > 1 && col < 12 { continue }
                let rect = CGRect(x: c.x - CGFloat(cols) * cell / 2 + CGFloat(col) * cell, y: 30 + CGFloat(r) * cell * 1.1, width: cell - 2, height: cell - 2)
                let on = r * cols + col == hi
                ctx.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(on ? .cyan : Color(hue: Double(col) / 18, saturation: 0.5, brightness: 0.7).opacity(0.6)))
            } }
            text(&ctx, "118 elements", CGPoint(x: c.x, y: size.height - 16))
        case .jets:
            planet(&ctx, c, 18, .purple, glow: true)
            let l = 60 + 20 * CGFloat(sin(t * 6))
            var p = Path(); p.move(to: CGPoint(x: c.x, y: c.y - 18)); p.addLine(to: CGPoint(x: c.x, y: c.y - 18 - l))
            p.move(to: CGPoint(x: c.x, y: c.y + 18)); p.addLine(to: CGPoint(x: c.x, y: c.y + 18 + l))
            ctx.stroke(p, with: .color(.cyan.opacity(0.8)), lineWidth: 5)
            var tail = Path(); tail.move(to: CGPoint(x: c.x + 110, y: c.y - 50)); tail.addLine(to: CGPoint(x: c.x + 170, y: c.y - 80))
            ctx.stroke(tail, with: .color(.white.opacity(0.5)), lineWidth: 6)
            planet(&ctx, CGPoint(x: c.x + 110, y: c.y - 50), 4, .gray)
        case .moons:
            planet(&ctx, c, 24, .blue)
            let n = 1 + Int(t / 1.3) % 3
            for i in 0..<n { planet(&ctx, orbitPt(40 + CGFloat(i) * 22, ang * (1.4 - Double(i) * 0.3) + Double(i) * 2), 5, .gray) }
        case .rings:
            planet(&ctx, c, 26, Color(red: 0.9, green: 0.8, blue: 0.55))
            let span = 1.6 + 0.5 * sin(t)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 26 * span, y: c.y - 9 * span, width: 52 * span, height: 18 * span)),
                       with: .color(Color(red: 0.9, green: 0.8, blue: 0.6).opacity(0.8)), lineWidth: 6)
        case .trash:
            let k = ph
            planet(&ctx, CGPoint(x: c.x, y: c.y - 20 + CGFloat(k) * 60), 16 * CGFloat(1 - k), .orange)
            text(&ctx, "🗑️", CGPoint(x: c.x, y: c.y + 60), size: 40)
            text(&ctx, "Proceed", CGPoint(x: c.x + 70, y: c.y + 60), color: .red)
        case .inventory:
            let items = ["⭐️ Betelgeuse", "🕳️ TON 618", "🪐 Saturn", "🔭 Kepler-186f", "🟤 Luhman 16A", "🌑 Titan", "⭐️ HD 4521"]
            let off = CGFloat((t * 30).truncatingRemainder(dividingBy: 28))
            for (i, s) in items.enumerated() {
                let y = 26 + CGFloat(i) * 28 - off
                if y > 10 && y < size.height - 10 { text(&ctx, s, CGPoint(x: c.x, y: y), size: 14) }
            }
        case .spawnTap:
            planet(&ctx, c, 14, .yellow, glow: true)
            let n = Int(t / 0.7) % 6
            for i in 0..<n { planet(&ctx, orbitPt(40 + CGFloat(i) * 12, Double(i) * 1.7 + ang * 0.5), 5, .cyan) }
            finger(&ctx, orbitPt(40 + CGFloat(n) * 12, Double(n) * 1.7 + ang * 0.5), pressed: true)
        case .slingshot:
            planet(&ctx, CGPoint(x: c.x + 70, y: c.y), 22, .yellow, glow: true)
            let start = CGPoint(x: c.x - 80, y: c.y + 40)
            let pull = CGFloat(min(1, ph * 2))
            let fp = CGPoint(x: start.x - 50 * pull, y: start.y + 30 * pull)
            var band = Path(); band.move(to: start); band.addLine(to: fp)
            ctx.stroke(band, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
            var path = Path(); path.move(to: start)
            for i in 1...40 {
                let s = CGFloat(i) / 40
                path.addLine(to: CGPoint(x: start.x + 220 * s * pull, y: start.y - 120 * s * pull + 160 * s * s * pull))
            }
            ctx.stroke(path, with: .color(.cyan), style: StrokeStyle(lineWidth: 2, dash: [6, 6], dashPhase: CGFloat(-t * 30)))
            planet(&ctx, start, 8, .blue); finger(&ctx, fp)
        case .timeForward, .timeReverse:
            let dir: Double = a == .timeForward ? 1 : -1
            planet(&ctx, c, 16, .yellow, glow: true)
            for i in 0..<4 { planet(&ctx, orbitPt(32 + CGFloat(i) * 18, dir * t * (3 - Double(i) * 0.6) + Double(i)), 4, [Color.gray, .orange, .blue, .red][i]) }
            text(&ctx, a == .timeForward ? "+300,000 yrs/second" : "−30,000 yrs/second", CGPoint(x: c.x, y: size.height - 16),
                 color: a == .timeForward ? .green : .orange)
        case .laser, .boil, .magma:
            let hot = a == .magma
            planet(&ctx, c, 30, hot ? Color(red: 0.5, green: 0.15, blue: 0.05) : .blue)
            if hot {
                for i in 0..<6 {
                    var crack = Path(); let a0 = Double(i) * 1.05 + t * 0.1
                    crack.move(to: CGPoint(x: c.x + 8 * CGFloat(cos(a0)), y: c.y + 8 * CGFloat(sin(a0))))
                    crack.addLine(to: CGPoint(x: c.x + 27 * CGFloat(cos(a0 + 0.3)), y: c.y + 27 * CGFloat(sin(a0 + 0.3))))
                    ctx.stroke(crack, with: .color(.orange.opacity(0.6 + 0.4 * sin(t * 4 + Double(i)))), lineWidth: 2.5)
                }
            }
            var beam = Path(); beam.move(to: CGPoint(x: c.x, y: size.height + 10)); beam.addLine(to: CGPoint(x: c.x + 6, y: c.y + 8))
            ctx.stroke(beam, with: .color(.red), lineWidth: 4 + CGFloat(sin(t * 30)))
            if a == .boil {
                for i in 0..<10 {
                    let k = (t * 0.6 + Double(i) / 10).truncatingRemainder(dividingBy: 1)
                    let x = c.x - 30 + CGFloat(i) * 6.5
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: c.y - 30 - CGFloat(k) * 60, width: 7, height: 7)), with: .color(.white.opacity(0.5 * (1 - k))))
                }
            }
        case .cool:
            let k = 0.5 + 0.5 * sin(t * 0.8)
            planet(&ctx, c, 30, Color(red: 0.4 + 0.5 * k, green: 0.3 + 0.6 * (1 - k), blue: 0.3 + 0.7 * (1 - k)))
            text(&ctx, "\(Int(100 + 900 * k)) K", CGPoint(x: c.x, y: c.y + 50))
        case .collision:
            let k = ph
            if k < 0.45 {
                planet(&ctx, CGPoint(x: c.x - 90 + 180 * k, y: c.y), 22, .blue)
                planet(&ctx, CGPoint(x: c.x + 100 - 200 * k, y: c.y), 10, .gray)
            } else {
                let e = (k - 0.45) / 0.55
                planet(&ctx, CGPoint(x: c.x - 9, y: c.y), 24, Color(red: 0.6, green: 0.3, blue: 0.3))
                ring(&ctx, CGPoint(x: c.x - 9, y: c.y), 24 + CGFloat(e) * 90, .orange.opacity(1 - e), 3)
                for i in 0..<14 {
                    let a0 = Double(i) / 14 * 2 * .pi
                    let p = CGPoint(x: c.x - 9 + CGFloat(cos(a0)) * CGFloat(e) * 70, y: c.y + CGFloat(sin(a0)) * CGFloat(e) * 70)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4)), with: .color(.yellow.opacity(1 - e)))
                }
                text(&ctx, "R = ∛(R₁³ + R₂³)", CGPoint(x: c.x, y: size.height - 16))
            }
        case .habitable:
            planet(&ctx, c, 14, .yellow, glow: true)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 75, y: c.y - 75, width: 150, height: 150)), with: .color(.green.opacity(0.35)), lineWidth: 34)
            planet(&ctx, orbitPt(75, ang * 0.7), 6, .blue)
        case .trueScale:
            let k = 0.5 + 0.5 * sin(t * 0.7)
            let sunR = 10 + 80 * CGFloat(k)
            planet(&ctx, CGPoint(x: c.x - 20, y: c.y), sunR, .yellow)
            planet(&ctx, CGPoint(x: c.x - 20 + sunR + 20, y: c.y), max(1, sunR / 109), .blue)
            text(&ctx, "Sun 109 × Earth", CGPoint(x: c.x, y: size.height - 16), color: .green)
        case .jazz:
            for i in 0..<6 {
                let x = c.x - 100 + CGFloat(i) * 40
                let y = c.y + CGFloat(sin(t * 3 + Double(i))) * 40
                text(&ctx, i % 2 == 0 ? "♪" : "♫", CGPoint(x: x, y: y), size: 28, color: .cyan)
            }
            text(&ctx, "🎷", c, size: 44)
        case .settings:
            text(&ctx, "⚙️", CGPoint(x: c.x, y: c.y - 30), size: 46)
            text(&ctx, "Room code: UNIV-42", CGPoint(x: c.x, y: c.y + 30), size: 16, color: .cyan)
            text(&ctx, "Reset · Units · Audio", CGPoint(x: c.x, y: c.y + 56))
        }
    }
}
