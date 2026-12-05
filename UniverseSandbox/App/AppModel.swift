import SwiftUI
import UIKit
import UniverseCore

enum Tool: Equatable {
    case navigate
    case spawn(CatalogItem)
    case laser

    var isSpawn: Bool { if case .spawn = self { return true } else { return false } }
    var spawnItem: CatalogItem? { if case .spawn(let i) = self { return i } else { return nil } }
}

struct Banner: Identifiable, Equatable {
    let id = UUID()
    var icon: String
    var text: String
}

struct LabelInfo {
    var text: String
    var point: CGPoint
    var highlighted: Bool
}

/// Live state of an in-progress slingshot drag.
struct Slingshot {
    var item: CatalogItem
    var ghost: Body
    var start: CGPoint
    var current: CGPoint
    var preview: [Vec3] = []
}

@Observable
@MainActor
final class AppModel {
    // MARK: Engine (not observed: changes every frame)
    @ObservationIgnored let sim: Simulation
    @ObservationIgnored var camera = Camera()
    @ObservationIgnored let particles = ParticleSystem()
    @ObservationIgnored var trails: [UUID: [Vec3]] = [:]
    @ObservationIgnored var labels: [LabelInfo] = []
    @ObservationIgnored var slingshot: Slingshot?
    @ObservationIgnored var laserPoint: CGPoint?
    @ObservationIgnored let audio = AudioEngine()
    @ObservationIgnored private var tickAccumulator: Double = 0
    @ObservationIgnored private var trailAccumulator: Double = 0
    @ObservationIgnored private var trackBlend: Double = 1
    @ObservationIgnored private var slowFrames = 0
    @ObservationIgnored private var lastCollisionSound: Double = 0
    @ObservationIgnored private var clock: Double = 0
    @ObservationIgnored private var frozenIDs = Set<UUID>()
    @ObservationIgnored private let impact = UIImpactFeedbackGenerator(style: .medium)
    @ObservationIgnored private let lightImpact = UIImpactFeedbackGenerator(style: .light)

    // MARK: Observed UI state
    var warpRate: Double = Phys.day
    var warpUnit: TimeWarp.DisplayUnit = .auto
    var tool: Tool = .navigate { didSet { if oldValue != tool { slingshot = nil; laserPoint = nil } } }
    var trackedID: UUID?
    var selectedID: UUID?
    var monitorOpen = false
    var monitorScreen = 0
    var showInventory = false
    var showSettings = false
    var showLaserSettings = false
    var trueScale = false
    var showHabitableZones = false
    var showLabels = true
    var showTrails = true
    var units: UnitSystem = .metric
    var laserColor = Color(red: 1, green: 0.2, blue: 0.25)
    var laserIntensity: Double = 0.7
    var laserWidth: Double = 6
    var musicOn = false { didSet { audio.musicEnabled = musicOn } }
    var sfxOn = true { didSet { audio.sfxEnabled = sfxOn } }
    var banner: Banner?
    var showTutorial = false
    var flightNotesVisible = false

    /// Incremented ~10×/s so telemetry views refresh without re-rendering every frame.
    var tick = 0
    /// Incremented on every edit so editor views refresh immediately.
    var editTick = 0
    var zoomLabel = ""
    var simTimeLabel = ""
    var bodyCount = 0
    var physicsMode = "N-body"

    init() {
        if let data = try? Data(contentsOf: AppModel.saveURL), let snap = try? UniverseSnapshot.decode(data), !snap.bodies.isEmpty {
            sim = Simulation(bodies: snap.bodies, time: snap.time)
        } else {
            sim = Simulation(bodies: Presets.solarSystem())
        }
        let d = UserDefaults.standard
        showTutorial = !d.bool(forKey: "tutorialSeen")
        if let u = d.string(forKey: "units"), let us = UnitSystem(rawValue: u) { units = us }
        musicOn = d.bool(forKey: "musicOn")
        sfxOn = d.object(forKey: "sfxOn") as? Bool ?? true
        audio.musicEnabled = musicOn
        audio.sfxEnabled = sfxOn
        audio.prewarm()
        refreshLabels()
        #if DEBUG
        applyDebugLaunchArguments()
        #endif
    }

    #if DEBUG
    /// Launch-argument hooks for automated screenshots, e.g. `-demoSelect Earth -demoScreen 1 -demoHeat 900`.
    private func applyDebugLaunchArguments() {
        let d = UserDefaults.standard
        if let name = d.string(forKey: "demoSelect"), let b = sim.bodies.first(where: { $0.name == name }) {
            selectedID = b.id
            track(b.id)
            monitorOpen = true
            monitorScreen = d.integer(forKey: "demoScreen")
            if d.object(forKey: "demoHeat") != nil {
                let t = d.double(forKey: "demoHeat")
                sim.update(b.id) { $0.temperature = t }
            }
        }
        if d.object(forKey: "demoZoom") != nil { camera.zoom = d.double(forKey: "demoZoom") }
        if d.object(forKey: "demoWarp") != nil { warpRate = d.double(forKey: "demoWarp") }
        if d.bool(forKey: "demoHZ") { showHabitableZones = true }
        if d.bool(forKey: "demoGrow"), let id = selectedID {
            // Simulates a slider edit (same code path as the Edit screen) to verify the UI refreshes.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                self.update(id) { $0.radius *= 3; $0.name += " (edited)" }
                self.banner = Banner(icon: "🧪", text: "DEMO edit applied → \(self.sim.body(id)?.name ?? "nil"), editTick \(self.editTick)")
                if UserDefaults.standard.bool(forKey: "demoGrowSettings") { self.showSettings = true }
            }
        }
        if d.bool(forKey: "demoInventory") { showInventory = true }
        if d.bool(forKey: "demoSettings") { showSettings = true }
        if let item = d.string(forKey: "demoSpawn"), let hit = Catalog.search(item).first {
            spawn(hit, at: Vec3(Phys.AU * 0.6, Phys.AU * 0.6, 0), launch: nil)
        }
    }
    #endif

    // MARK: - Frame loop

    func frame(dt rawDt: Double) {
        let dt = min(rawDt, 1.0 / 20)
        clock += dt
        let start = CACurrentMediaTime()

        // Laser heating.
        if tool == .laser, let pt = laserPoint {
            if let id = hitTest(pt) {
                sim.update(id) { Thermal.heat(&$0, intensity: laserIntensity, realDt: dt) }
                if let b = sim.body(id) {
                    let c = laserRGB
                    particles.sparks(at: b.position, bodyID: id,
                                     offset: SIMD2(Float(pt.x), Float(pt.y)) - camera.toScreen(b.position), color: c)
                }
            }
            audio.laser(on: true, intensity: laserIntensity)
        } else {
            audio.laser(on: false, intensity: 0)
        }

        let result = sim.step(realDt: dt, warp: warpRate)

        for e in result.collisions {
            let r = Float(displayRadius(radius: e.radius, kind: .rockyPlanet, mass: 0))
            particles.explosion(at: e.position, radiusPts: r, energy: e.energy, color: SIMD3(1, 0.6, 0.3))
            if clock - lastCollisionSound > 0.15 {
                audio.collision(energy: e.energy)
                impact.impactOccurred()
                lastCollisionSound = clock
            }
            if trackedID == e.destroyedID { trackedID = e.survivorID }
            if selectedID == e.destroyedID { selectedID = e.survivorID }
            trails[e.destroyedID] = nil
        }
        if !result.watchdogRemoved.isEmpty {
            show(Banner(icon: "🛡️", text: "Watchdog stabilized the universe: removed \(result.watchdogRemoved.joined(separator: ", "))"))
        }

        // Thermal visual effects.
        var anyBoiling = false
        var nowFrozen = Set<UUID>()
        for b in sim.bodies where !b.kind.isGaseous {
            if b.isFrozen {
                nowFrozen.insert(b.id)
                if !frozenIDs.contains(b.id) && clock > 1 { audio.freeze() }
            }
            let r = Float(displayRadius(b))
            if b.isBoiling {
                anyBoiling = true
                particles.steam(body: b, radiusPts: r, intensity: Float(min(3, (b.temperature - 373) / 150 + 0.4)))
            } else if b.isFrozen, Double.random(in: 0...1) < 0.15 {
                particles.frost(body: b, radiusPts: r)
            }
        }
        frozenIDs = nowFrozen
        audio.steam(on: anyBoiling)

        updateCamera(dt: dt)
        updateTrails(dt: dt)
        particles.update(dt: Float(dt))

        // Watchdog: adapt physics load when frames get slow.
        let elapsed = CACurrentMediaTime() - start
        if elapsed > 0.03 { slowFrames += 1 } else { slowFrames = max(0, slowFrames - 1) }
        if slowFrames > 30 {
            slowFrames = 0
            sim.pairBudgetPerFrame = max(50_000, sim.pairBudgetPerFrame / 2)
            show(Banner(icon: "🛡️", text: "Watchdog reduced physics load to keep the simulation smooth"))
        }

        tickAccumulator += dt
        if tickAccumulator >= 0.1 {
            tickAccumulator = 0
            tick &+= 1
            // Only assign on change: @Observable notifies on every set, which would re-render the HUD needlessly.
            let z = camera.zoomLabel
            if z != zoomLabel { zoomLabel = z }
            let t = UnitFormat.duration(sim.time)
            if t != simTimeLabel { simTimeLabel = t }
            if bodyCount != sim.bodies.count { bodyCount = sim.bodies.count }
            let mode = result.mode == .kepler ? "Kepler (extreme warp)" : result.mode == .nbody ? "N-body" : "Paused"
            if mode != physicsMode { physicsMode = mode }
            if let t = trackedID, sim.body(t) == nil { trackedID = nil }
            if let s = selectedID, sim.body(s) == nil { selectedID = nil; monitorOpen = false }
        }
        refreshLabels()
    }

    private func updateCamera(dt: Double) {
        guard let id = trackedID, let b = sim.body(id) else { return }
        var target = SIMD2(b.position.x, b.position.y)
        // On narrow screens the monitor is a bottom sheet: keep the tracked body in the visible top area.
        if monitorOpen && camera.viewSize.width < 600 {
            target.y -= camera.viewSize.height * 0.22 * camera.metersPerPoint
        } else if monitorOpen {
            // iPad: the inspector covers the right side; centre the body in the remaining space.
            target.x += 200 * camera.metersPerPoint
        }
        if trackBlend < 1 {
            trackBlend = min(1, trackBlend + dt / 0.45)
            let k = trackBlend * trackBlend * (3 - 2 * trackBlend)
            camera.center = camera.center + (target - camera.center) * k
        } else {
            camera.center = target
        }
    }

    private func updateTrails(dt: Double) {
        guard showTrails else { if !trails.isEmpty { trails.removeAll() }; return }
        trailAccumulator += dt
        guard trailAccumulator >= 1.0 / 20 else { return }
        trailAccumulator = 0
        if warpRate == 0 { return }
        let alive = Set(sim.bodies.map(\.id))
        for k in trails.keys where !alive.contains(k) { trails[k] = nil }
        for b in sim.bodies where b.kind != .star || sim.bodies.count > 1 {
            var t = trails[b.id, default: []]
            if let last = t.last, simd_length_d(last - b.position) < camera.metersPerPoint * 1.5 { continue }
            t.append(b.position)
            if t.count > 160 { t.removeFirst(t.count - 160) }
            trails[b.id] = t
        }
    }

    private func refreshLabels() {
        guard showLabels else { labels = []; return }
        var out: [LabelInfo] = []
        var taken: [CGRect] = []
        let sorted = sim.bodies.sorted { $0.mass > $1.mass }
        let bounds = CGRect(origin: .zero, size: camera.viewSize).insetBy(dx: -40, dy: -40)
        for b in sorted {
            let p = camera.toScreenPoint(b.position)
            guard bounds.contains(p) else { continue }
            let r = displayRadius(b)
            let pt = CGPoint(x: p.x, y: p.y + r + 11)
            let rect = CGRect(x: pt.x - 40, y: pt.y - 8, width: 80, height: 16)
            if taken.contains(where: { $0.intersects(rect) }) { continue }
            taken.append(rect)
            let isSel = b.id == selectedID || b.id == trackedID
            out.append(LabelInfo(text: b.name, point: pt, highlighted: isSel))
            if out.count > 60 { break }
        }
        labels = out
    }

    // MARK: - Display helpers

    var maxZoom: Double { trueScale ? Camera.maxZoomTrueScale : Camera.maxZoom }

    func displayRadius(_ b: Body) -> Double { displayRadius(radius: b.radius, kind: b.kind, mass: b.mass) }

    func displayRadius(radius: Double, kind: BodyClass, mass: Double) -> Double {
        let truePts = camera.points(radius)
        if trueScale { return max(truePts, 0.8) }
        var base = 2.5 + 3.5 * log10(radius / 1e6 + 1)
        if kind == .star { base = 7 + 4 * log10(radius / 1e8 + 1) }
        if kind == .blackHole { base = 6 + 1.6 * log10(mass / Phys.sunMass + 1) }
        if kind == .comet || kind == .asteroid { base = max(base, 3) }
        let zoomFactor = max(0.45, min(1.6, pow(camera.zoom / 0.45, 0.12)))
        return max(truePts, base * zoomFactor)
    }

    var laserRGB: SIMD3<Float> {
        let c = UIColor(laserColor)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return SIMD3(Float(r), Float(g), Float(b))
    }

    /// The body under a screen point (closest center within its display radius + slop).
    func hitTest(_ pt: CGPoint) -> UUID? {
        var best: (UUID, Double)? = nil
        for b in sim.bodies {
            let p = camera.toScreenPoint(b.position)
            let d = hypot(p.x - pt.x, p.y - pt.y)
            let r = displayRadius(b) + 14
            if d <= r {
                let score = d / r
                if best == nil || score < best!.1 { best = (b.id, score) }
            }
        }
        return best?.0
    }

    // MARK: - Gestures

    func tap(at pt: CGPoint) {
        switch tool {
        case .spawn(let item):
            spawn(item, at: camera.toWorld(pt), launch: nil)
        case .laser:
            break
        case .navigate:
            if let id = hitTest(pt) {
                selectedID = id
                audio.click()
                lightImpact.impactOccurred()
                if !UserDefaults.standard.bool(forKey: "flightNotesSeen") {
                    flightNotesVisible = true
                    UserDefaults.standard.set(true, forKey: "flightNotesSeen")
                }
            } else {
                selectedID = nil
                monitorOpen = false
            }
        }
    }

    func doubleTap(at pt: CGPoint) {
        guard tool == .navigate else { return }
        if let id = hitTest(pt) {
            track(id)
            selectedID = id
            monitorOpen = true
            audio.click()
            impact.impactOccurred()
        } else {
            trackedID = nil
        }
    }

    func track(_ id: UUID) {
        trackedID = id
        trackBlend = 0
    }

    func panBegan(at pt: CGPoint) {
        switch tool {
        case .spawn(let item):
            var ghost = Catalog.makeBody(item)
            ghost.position = camera.toWorld(pt)
            slingshot = Slingshot(item: item, ghost: ghost, start: pt, current: pt)
        case .laser:
            laserPoint = pt
        case .navigate:
            trackedID = nil
        }
    }

    func panChanged(at pt: CGPoint, translation: CGSize) {
        switch tool {
        case .spawn:
            guard var s = slingshot else { return }
            s.current = pt
            let launch = launchVelocity(for: s)
            if hypot(s.current.x - s.start.x, s.current.y - s.start.y) > 8 {
                s.preview = Orbits.previewTrajectory(start: s.ghost.position, velocity: launch.velocity, bodies: sim.bodies, steps: 300)
            } else {
                s.preview = []
            }
            slingshot = s
        case .laser:
            laserPoint = pt
        case .navigate:
            camera.pan(by: translation)
        }
    }

    func panEnded(at pt: CGPoint) {
        switch tool {
        case .spawn:
            guard let s = slingshot else { return }
            slingshot = nil
            if hypot(s.current.x - s.start.x, s.current.y - s.start.y) > 8 {
                let launch = launchVelocity(for: s)
                spawn(s.item, at: s.ghost.position, launch: launch.relative, parent: launch.parent)
            } else {
                spawn(s.item, at: s.ghost.position, launch: nil)
            }
        case .laser:
            laserPoint = nil
        case .navigate:
            break
        }
    }

    func cameraPan(by translation: CGSize) {
        trackedID = nil
        camera.pan(by: translation)
    }

    func pinch(scale: Double, at pt: CGPoint) {
        let anchor = trackedID != nil ? CGPoint(x: camera.viewSize.width / 2, y: camera.viewSize.height / 2) : pt
        camera.zoom(by: scale, around: anchor, maxZoom: maxZoom)
    }

    func setZoom(_ z: Double) {
        let c = CGPoint(x: camera.viewSize.width / 2, y: camera.viewSize.height / 2)
        camera.zoom(by: z / camera.zoom, around: c, maxZoom: maxZoom)
    }

    /// Slingshot: dragging away launches in the opposite direction. 100 pt ≈ local circular-orbit speed.
    func launchVelocity(for s: Slingshot) -> (velocity: Vec3, relative: Vec3, parent: Body?) {
        let dx = Double(s.start.x - s.current.x)
        let dy = Double(s.current.y - s.start.y)   // screen y is down; world y is up
        var parent: Body? = nil
        var vRef = 30_000.0
        if let idx = Orbits.dominantAttractor(at: s.ghost.position, mass: s.ghost.mass, in: sim.bodies) {
            let p = sim.bodies[idx]
            parent = p
            let r = max(p.radius, simd_length_d(s.ghost.position - p.position))
            vRef = (Phys.G * p.mass / r).squareRoot()
        }
        let rel = Vec3(dx, dy, 0) / 100 * vRef
        return ((parent?.velocity ?? .zero) + rel, rel, parent)
    }

    // MARK: - Actions

    func beginSpawn(_ item: CatalogItem) {
        tool = .spawn(item)
        showInventory = false
        audio.click()
    }

    func spawn(_ item: CatalogItem, at world: Vec3, launch: Vec3?, parent knownParent: Body? = nil) {
        var b = Catalog.makeBody(item)
        b.position = world
        let parent: Body? = knownParent ?? Orbits.dominantAttractor(at: world, mass: b.mass, in: sim.bodies).map { sim.bodies[$0] }
        if let p = parent {
            b.velocity = launch.map { p.velocity + $0 } ?? Orbits.circularVelocity(position: world, mass: b.mass, around: p)
            b.orbitParent = p.id
        } else {
            b.velocity = launch ?? .zero
        }
        let same = sim.bodies.filter { $0.name == b.name || $0.name.hasPrefix(b.name + " #") }.count
        if same > 0 { b.name += " #\(same + 1)" }
        sim.add(b)
        particles.sparkle(at: world, radiusPts: Float(displayRadius(b)))
        audio.spawn()
        lightImpact.impactOccurred()
        editTick += 1
    }

    func trash(_ id: UUID) {
        if let b = sim.body(id) {
            particles.explosion(at: b.position, radiusPts: Float(displayRadius(b)), energy: 1e20, color: SIMD3(0.6, 0.6, 0.7))
        }
        sim.remove(id)
        trails[id] = nil
        if trackedID == id { trackedID = nil }
        if selectedID == id { selectedID = nil }
        monitorOpen = false
        audio.collision(energy: 1e28)
        editTick += 1
    }

    func resetUniverse(solarSystem: Bool) {
        sim.bodies = solarSystem ? Presets.solarSystem() : []
        sim.time = 0
        sim.pairBudgetPerFrame = 600_000
        trails.removeAll()
        particles.clear()
        trackedID = nil
        selectedID = nil
        monitorOpen = false
        camera.center = .zero
        camera.zoom = 0.45
        warpRate = Phys.day
        editTick += 1
        show(Banner(icon: "🌌", text: solarSystem ? "Universe reset to the Solar System" : "Universe reset to empty deep space"))
    }

    func recenter() {
        trackedID = nil
        withAnimation { camera.center = .zero; camera.zoom = 0.45 }
    }

    func update(_ id: UUID, _ change: (inout Body) -> Void) {
        sim.update(id, change)
        editTick += 1
    }

    func show(_ b: Banner) {
        banner = b
        let id = b.id
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.5))
            if self.banner?.id == id { self.banner = nil }
        }
    }

    func setWarp(_ rate: Double) {
        warpRate = max(TimeWarp.maxReverse, min(TimeWarp.maxForward, rate))
        audio.click()
    }

    func applyPreset(_ p: TimeWarp.Preset) {
        if p.label == "+1s" { setWarp(warpRate + 1) } else { setWarp(p.rate) }
    }

    // MARK: - Persistence

    static var saveURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("universe.json")
    }

    func save() {
        guard let data = try? UniverseSnapshot(sim).encoded() else { return }
        try? data.write(to: AppModel.saveURL, options: .atomic)
        let d = UserDefaults.standard
        d.set(units.rawValue, forKey: "units")
        d.set(musicOn, forKey: "musicOn")
        d.set(sfxOn, forKey: "sfxOn")
    }

    func finishTutorial() {
        showTutorial = false
        UserDefaults.standard.set(true, forKey: "tutorialSeen")
    }
}
