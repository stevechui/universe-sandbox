import MetalKit
import UniverseCore

/// Drives the simulation once per display frame and renders the universe with three passes:
/// starfield background, shapes under bodies (zones, trails, ring backs, tails), sphere-impostor bodies,
/// and shapes over bodies (ring fronts, particles, laser, slingshot).
@MainActor
final class Renderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let backgroundPipeline: MTLRenderPipelineState
    private let bodyPipeline: MTLRenderPipelineState
    private let shapePipeline: MTLRenderPipelineState
    private let model: AppModel
    private var lastTime = CACurrentMediaTime()
    private var startTime = CACurrentMediaTime()

    // Triple-buffered instance storage.
    private let maxInflight = 3
    private let semaphore = DispatchSemaphore(value: 3)
    private var frameIndex = 0
    private var bodyBuffers: [MTLBuffer] = []
    private var underBuffers: [MTLBuffer] = []
    private var overBuffers: [MTLBuffer] = []
    private let maxBodies = 2_048
    private let maxShapes = 16_384

    init?(view: MTKView, model: AppModel) {
        guard let device = view.device ?? MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        self.device = device
        self.queue = queue
        self.model = model

        func pipeline(_ v: String, _ f: String) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: v)
            d.fragmentFunction = library.makeFunction(name: f)
            let a = d.colorAttachments[0]!
            a.pixelFormat = view.colorPixelFormat
            a.isBlendingEnabled = true
            a.rgbBlendOperation = .add
            a.alphaBlendOperation = .add
            a.sourceRGBBlendFactor = .one
            a.sourceAlphaBlendFactor = .one
            a.destinationRGBBlendFactor = .oneMinusSourceAlpha
            a.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        guard let bg = pipeline("background_vertex", "background_fragment"),
              let body = pipeline("body_vertex", "body_fragment"),
              let shape = pipeline("shape_vertex", "shape_fragment") else { return nil }
        backgroundPipeline = bg
        bodyPipeline = body
        shapePipeline = shape

        for _ in 0..<maxInflight {
            guard let b = device.makeBuffer(length: MemoryLayout<BodyInstance>.stride * maxBodies, options: .storageModeShared),
                  let u = device.makeBuffer(length: MemoryLayout<ShapeInstance>.stride * maxShapes, options: .storageModeShared),
                  let o = device.makeBuffer(length: MemoryLayout<ShapeInstance>.stride * maxShapes, options: .storageModeShared)
            else { return nil }
            bodyBuffers.append(b); underBuffers.append(u); overBuffers.append(o)
        }
        super.init()
    }

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    nonisolated func draw(in view: MTKView) {
        MainActor.assumeIsolated { self.render(view) }
    }

    private func render(_ view: MTKView) {
        // Never block the main thread waiting for the GPU: skip this frame instead (keeps touches responsive).
        guard semaphore.wait(timeout: .now()) == .success else { return }
        let now = CACurrentMediaTime()
        let dt = now - lastTime
        lastTime = now
        model.camera.viewSize = view.bounds.size
        model.frame(dt: dt)

        let scene = buildScene()
        (view as? UniverseMTKView)?.layoutLabels(model.labels)

        frameIndex = (frameIndex + 1) % maxInflight
        let bodyBuf = bodyBuffers[frameIndex], underBuf = underBuffers[frameIndex], overBuf = overBuffers[frameIndex]
        let nBodies = min(scene.bodies.count, maxBodies)
        let nUnder = min(scene.under.count, maxShapes)
        let nOver = min(scene.over.count, maxShapes)
        scene.bodies.withUnsafeBytes { if nBodies > 0 { bodyBuf.contents().copyMemory(from: $0.baseAddress!, byteCount: nBodies * MemoryLayout<BodyInstance>.stride) } }
        scene.under.withUnsafeBytes { if nUnder > 0 { underBuf.contents().copyMemory(from: $0.baseAddress!, byteCount: nUnder * MemoryLayout<ShapeInstance>.stride) } }
        scene.over.withUnsafeBytes { if nOver > 0 { overBuf.contents().copyMemory(from: $0.baseAddress!, byteCount: nOver * MemoryLayout<ShapeInstance>.stride) } }

        guard let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let cmd = queue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else {
            semaphore.signal()
            return
        }
        var uniforms = Uniforms(viewport: SIMD2(Float(view.bounds.width), Float(view.bounds.height)),
                                time: Float(now - startTime),
                                pixelScale: Float(view.contentScaleFactor),
                                parallax: SIMD4(model.camera.parallax.x, model.camera.parallax.y, Float(log10(model.camera.zoom)), 0))

        enc.setRenderPipelineState(backgroundPipeline)
        enc.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
        enc.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        if nUnder > 0 {
            enc.setRenderPipelineState(shapePipeline)
            enc.setVertexBuffer(underBuf, offset: 0, index: 0)
            enc.setFragmentBuffer(underBuf, offset: 0, index: 0)
            enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: nUnder)
        }
        if nBodies > 0 {
            enc.setRenderPipelineState(bodyPipeline)
            enc.setVertexBuffer(bodyBuf, offset: 0, index: 0)
            enc.setFragmentBuffer(bodyBuf, offset: 0, index: 0)
            enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: nBodies)
        }
        if nOver > 0 {
            enc.setRenderPipelineState(shapePipeline)
            enc.setVertexBuffer(overBuf, offset: 0, index: 0)
            enc.setFragmentBuffer(overBuf, offset: 0, index: 0)
            enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: nOver)
        }
        enc.endEncoding()
        let sem = semaphore
        cmd.addCompletedHandler { _ in sem.signal() }
        cmd.present(drawable)
        cmd.commit()
    }

    // MARK: - Scene building

    private struct Scene {
        var bodies: [BodyInstance] = []
        var under: [ShapeInstance] = []
        var over: [ShapeInstance] = []
    }

    private func buildScene() -> Scene {
        var scene = Scene()
        let cam = model.camera
        let bodies = model.sim.bodies
        let view = CGRect(origin: .zero, size: cam.viewSize)
        let luminous = bodies.filter { Orbits.effectiveLuminosity($0) > 0 }

        // Habitable zones.
        if model.showHabitableZones {
            for s in luminous {
                guard let hz = Orbits.habitableZone(for: s) else { continue }
                let inner = Float(cam.points(hz.inner)), outer = Float(cam.points(hz.outer))
                guard outer > 2, inner < 40_000 else { continue }
                scene.under.append(.band(center: cam.toScreen(s.position), inner: inner, outer: outer,
                                         color: SIMD4(0.25, 0.95, 0.45, 0.9), fill: 0.12, edge: 1))
            }
        }

        // Orbit trails.
        if model.showTrails {
            for b in bodies {
                guard let t = model.trails[b.id], t.count > 1 else { continue }
                let n = t.count
                let c = SIMD3(Float(b.glowColor.r), Float(b.glowColor.g), Float(b.glowColor.b)) * 0.6 + 0.25
                var prev = cam.toScreen(t[0])
                for i in 1..<n {
                    let p = (i == n - 1) ? cam.toScreen(b.position) : cam.toScreen(t[i])
                    let a0 = Float(i - 1) / Float(n), a1 = Float(i) / Float(n)
                    if simd_distance(prev, p) > 0.5 {
                        scene.under.append(.segment(prev, p, width: 1.2, color: SIMD4(c, 0.55), fadeFrom: a0, fadeTo: a1))
                    }
                    prev = p
                }
            }
        }

        // Bodies (largest first so smaller bodies draw on top).
        let order = bodies.indices.sorted { bodies[$0].radius > bodies[$1].radius }
        for i in order {
            let b = bodies[i]
            let center = cam.toScreen(b.position)
            let r = Float(model.displayRadius(b))
            let halo: Float
            switch b.kind {
            case .star: halo = 2.4
            case .blackHole: halo = 2.2
            case .comet: halo = 3.5
            case .brownDwarf: halo = 1.8
            default: halo = 1.35
            }
            // Cull off-screen (keep rings/tails margin).
            let ext = CGFloat(r * max(halo, b.rings.map { Float($0.outer) } ?? 1) * 1.2 + 4)
            if !view.insetBy(dx: -ext, dy: -ext).contains(CGPoint(x: CGFloat(center.x), y: CGFloat(center.y))) { continue }

            // Lighting from the brightest source by flux.
            var lightDir = SIMD3<Float>(0.35, 0.45, 0.82)
            var lightAmt: Float = luminous.isEmpty ? 0.7 : 0.0
            if !b.kind.isLuminous {
                var bestFlux = 0.0
                for s in luminous where s.id != b.id {
                    let d = s.position - b.position
                    let r2 = max(1, simd_length2_d(d))
                    let flux = Orbits.effectiveLuminosity(s) / r2
                    if flux > bestFlux {
                        bestFlux = flux
                        let dl = d / r2.squareRoot()
                        lightDir = simd_normalize(SIMD3(Float(dl.x), Float(dl.y), 0.28))
                        lightAmt = 1.0
                    }
                }
            }
            let water = Float(min(1, b.waterDepth / 4_000))
            let cap = Float(max(-0.25, min(1, (250 - b.temperature) / 150)))
            let atmo = Float(max(0, min(1, log10(b.pressure * 10 + 1) / 2)))
            let storm: Float = (b.seed == 5 || (b.kind == .gasGiant && b.seed % 4 == 0)) ? 1 : 0
            var inst = BodyInstance()
            inst.center = center
            inst.radius = r
            inst.kind = Float(b.kind.shaderIndex)
            inst.color = SIMD4(Float(b.surfaceColor.r), Float(b.surfaceColor.g), Float(b.surfaceColor.b), Float(b.rotationPhase))
            inst.glow = SIMD4(Float(b.glowColor.r), Float(b.glowColor.g), Float(b.glowColor.b), atmo)
            inst.light = SIMD4(lightDir, lightAmt)
            inst.params = SIMD4(Float(b.seed % 997), Float(b.temperature), water, cap)
            inst.params2 = SIMD4(halo, (b.id == model.selectedID) ? 1 : 0, storm, b.lifeLikelihood > 60 ? 1 : 0)
            scene.bodies.append(inst)

            // Rings & accretion disks.
            if let rings = b.rings {
                let glowing = b.kind == .blackHole
                let tilt: Float = glowing ? 0.28 : 0.36
                let tint = SIMD4(Float(rings.tint.r), Float(rings.tint.g), Float(rings.tint.b), glowing ? 1 : 0.85)
                let inner = r * Float(rings.inner), outer = r * Float(rings.outer)
                scene.under.append(.ring(center: center, inner: inner, outer: outer, tilt: tilt, bodyRadius: r, front: false,
                                         color: tint, seed: Float(b.seed % 100), glowing: glowing))
                scene.over.append(.ring(center: center, inner: inner, outer: outer, tilt: tilt, bodyRadius: r, front: true,
                                        color: tint, seed: Float(b.seed % 100), glowing: glowing))
            }

            // Polar jets (aligned with the shader's 0.41 rad axial tilt).
            if b.polarJets {
                let axis = SIMD2<Float>(sin(0.41), -cos(0.41))
                let len = r * 9
                let jc = SIMD4<Float>(0.55, 0.75, 1.0, 0.9)
                scene.under.append(.beam(center + axis * r * 0.6, center + axis * len, startWidth: r * 0.5, endWidth: r * 1.4,
                                         color: jc, fadeFrom: 1, fadeTo: 0, flicker: 0.5))
                scene.under.append(.beam(center - axis * r * 0.6, center - axis * len, startWidth: r * 0.5, endWidth: r * 1.4,
                                         color: jc, fadeFrom: 1, fadeTo: 0, flicker: 0.5))
            }

            // Comet tails point away from the brightest star; longer near perihelion.
            if b.cometTail, let star = luminous.max(by: { Orbits.effectiveLuminosity($0) / max(1, simd_length2_d($0.position - b.position)) < Orbits.effectiveLuminosity($1) / max(1, simd_length2_d($1.position - b.position)) }) {
                let away = b.position - star.position
                let dist = simd_length_d(away)
                let dir2 = simd_normalize(SIMD2<Float>(Float(away.x), Float(-away.y)))
                let strength = Float(min(1, pow(Phys.AU / max(dist, 1), 1.5)))
                let len = r * (6 + 30 * strength)
                scene.under.append(.beam(center, center + dir2 * len, startWidth: r * 1.2, endWidth: r * (3 + 6 * strength),
                                         color: SIMD4(0.55, 0.8, 1.0, 0.35 + 0.5 * strength), fadeFrom: 1, fadeTo: 0))
                let dustDir = simd_normalize(dir2 + SIMD2(-dir2.y, dir2.x) * 0.25)
                scene.under.append(.beam(center, center + dustDir * len * 0.7, startWidth: r, endWidth: r * (4 + 8 * strength),
                                         color: SIMD4(1.0, 0.9, 0.7, 0.25 + 0.35 * strength), fadeFrom: 1, fadeTo: 0))
            }
        }

        // Particles.
        let byID = Dictionary(uniqueKeysWithValues: bodies.map { ($0.id, $0.position) })
        for p in model.particles.particles {
            let anchor = p.bodyID.flatMap { byID[$0] } ?? p.anchor
            let c = cam.toScreen(anchor) + p.offset
            let fade = max(0, min(1, p.life / (p.maxLife * 0.6)))
            switch p.kind {
            case .dot:
                scene.over.append(.particle(center: c, radius: max(0.6, p.size), color: SIMD4(p.color.x, p.color.y, p.color.z, p.color.w * fade), additive: p.additive))
            case .shock:
                scene.over.append(.shockwave(center: c, radius: p.size, thickness: 3 + p.size * 0.06, color: SIMD4(p.color.x, p.color.y, p.color.z, p.color.w * fade)))
            }
        }

        // Laser beam from the bottom-centre "orbital cannon" to the touch point.
        if model.tool == .laser, let lp = model.laserPoint {
            let origin = SIMD2<Float>(Float(cam.viewSize.width / 2), Float(cam.viewSize.height + 20))
            let target = SIMD2<Float>(Float(lp.x), Float(lp.y))
            let w = Float(model.laserWidth)
            let col = SIMD4(model.laserRGB, Float(0.5 + 0.5 * model.laserIntensity))
            scene.over.append(.beam(origin, target, startWidth: w * 1.6, endWidth: w, color: col, flicker: 1))
            scene.over.append(.particle(center: target, radius: w * 1.8, color: col, additive: true))
        }

        // Slingshot: ghost body, rubber band and gravity-curved dashed trajectory.
        if let s = model.slingshot {
            let start = SIMD2<Float>(Float(s.start.x), Float(s.start.y))
            let cur = SIMD2<Float>(Float(s.current.x), Float(s.current.y))
            if simd_distance(start, cur) > 8 {
                scene.over.append(.segment(start, cur, width: 2, color: SIMD4(1, 1, 1, 0.35), dash: 4))
                let arrow = start + (start - cur)
                scene.over.append(.segment(start, arrow, width: 2.5, color: SIMD4(0.4, 1, 0.6, 0.9)))
            }
            if s.preview.count > 1 {
                var prev = cam.toScreen(s.preview[0])
                var along: Float = 0
                let n = s.preview.count
                for (i, w) in s.preview.enumerated().dropFirst() {
                    let p = cam.toScreen(w)
                    let fade = 1 - Float(i) / Float(n)
                    scene.over.append(.segment(prev, p, width: 2, color: SIMD4(0.45, 0.9, 1, 0.9), dash: 6, phase: along,
                                               fadeFrom: fade, fadeTo: fade))
                    along += simd_distance(prev, p)
                    prev = p
                }
            }
            var g = BodyInstance()
            g.center = start
            g.radius = Float(model.displayRadius(s.ghost))
            g.kind = Float(s.ghost.kind.shaderIndex)
            g.color = SIMD4(Float(s.ghost.surfaceColor.r), Float(s.ghost.surfaceColor.g), Float(s.ghost.surfaceColor.b), 0)
            g.glow = SIMD4(Float(s.ghost.glowColor.r), Float(s.ghost.glowColor.g), Float(s.ghost.glowColor.b), 0.4)
            g.light = SIMD4(0.35, 0.45, 0.82, 0.8)
            g.params = SIMD4(Float(s.ghost.seed % 997), Float(s.ghost.temperature), Float(min(1, s.ghost.waterDepth / 4000)), 0)
            g.params2 = SIMD4(s.ghost.kind == .star ? 3 : 1.35, 1, 0, 0)
            scene.bodies.append(g)
        }
        return scene
    }
}
