import XCTest
@testable import UniverseCore

final class PhysicsTests: XCTestCase {
    func twoBody() -> [Body] {
        var sun = Presets.sun()
        var earth = Presets.earth()
        sun.position = .zero
        Orbits.place(&earth, around: sun, distance: Phys.AU)
        // Put the system in the barycentric frame.
        let p = earth.velocity * earth.mass
        sun.velocity = -p / sun.mass
        return [sun, earth]
    }

    func testEnergyDriftOverManyOrbits() {
        let sim = Simulation(bodies: twoBody())
        sim.pairBudgetPerFrame = Int.max // force N-body mode
        let e0 = NBodyIntegrator.totalEnergy(sim.bodies)
        // 1,000 orbits in 1,000 frames of one year each.
        for _ in 0..<1_000 { sim.step(realDt: 1, warp: Phys.year) }
        let e1 = NBodyIntegrator.totalEnergy(sim.bodies)
        XCTAssertLessThan(abs((e1 - e0) / e0), 1e-6)
    }

    func testForwardThenReverseReturnsToStart() {
        let sim = Simulation(bodies: twoBody())
        sim.pairBudgetPerFrame = Int.max
        let start = sim.bodies[1].position
        for _ in 0..<100 { sim.step(realDt: 1 / 60, warp: Phys.day * 60) }
        for _ in 0..<100 { sim.step(realDt: 1 / 60, warp: -Phys.day * 60) }
        XCTAssertLessThan(simd_length_d(sim.bodies[1].position - start) / Phys.AU, 1e-6)
    }

    func testKeplerPropagationMatchesPeriod() {
        let bodies = twoBody()
        let rel = bodies[1].position - bodies[0].position
        let vrel = bodies[1].velocity - bodies[0].velocity
        let mu = Phys.G * (bodies[0].mass + bodies[1].mass)
        let period = Orbits.period(of: bodies[1], around: bodies[0])!
        let (r, _) = Kepler.propagate(r0: rel, v0: vrel, mu: mu, dt: period * 1000.25)!
        // A quarter orbit later the position is rotated 90°.
        XCTAssertEqual((r * rel).sum() / (simd_length_d(r) * simd_length_d(rel)), 0, accuracy: 1e-4)
        let (rb, _) = Kepler.propagate(r0: rel, v0: vrel, mu: mu, dt: -period * 0.25)!
        XCTAssertLessThan(simd_length_d(rb + r) / Phys.AU, 1e-4)
    }

    func testExtremeWarpUsesKeplerAndStaysBound() {
        let sim = Simulation(bodies: Presets.solarSystem())
        let result = sim.step(realDt: 1 / 60, warp: TimeWarp.maxForward)
        XCTAssertEqual(result.mode, .kepler)
        let earth = sim.bodies.first { $0.name == "Earth" }!
        let d = simd_length_d(earth.position) / Phys.AU
        XCTAssertEqual(d, 1, accuracy: 0.05)
        let moon = sim.bodies.first { $0.name == "Moon" }!
        XCTAssertLessThan(simd_length_d(moon.position - earth.position), 5e8)
    }

    func testCollisionConservesMassMomentumAndVolume() {
        var a = Presets.earth(); a.position = .zero; a.velocity = Vec3(1000, 0, 0)
        var b = Presets.moon(); b.position = Vec3(a.radius, 0, 0); b.velocity = Vec3(-3000, 0, 0)
        var bodies = [a, b]
        let events = Collisions.resolve(&bodies)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(bodies.count, 1)
        XCTAssertEqual(bodies[0].id, a.id)
        XCTAssertEqual(bodies[0].mass, a.mass + b.mass, accuracy: 1e10)
        let p = a.velocity * a.mass + b.velocity * b.mass
        XCTAssertEqual(bodies[0].velocity.x * bodies[0].mass, p.x, accuracy: abs(p.x) * 1e-12)
        XCTAssertEqual(pow(bodies[0].radius, 3), pow(a.radius, 3) + pow(b.radius, 3), accuracy: pow(a.radius, 3) * 1e-12)
        XCTAssertGreaterThan(bodies[0].temperature, a.temperature)
    }

    func testThermalCoolsBackAndBoilsOceans() {
        var e = Presets.earth()
        Thermal.heat(&e, intensity: 1, realDt: 2)
        XCTAssertGreaterThan(e.temperature, 373)
        for _ in 0..<60 { Thermal.step(&e, simDt: 0, realDt: 1 / 60) }
        XCTAssertLessThan(e.waterDepth, e.baseWaterDepth)
        for _ in 0..<1000 { Thermal.step(&e, simDt: Phys.day, realDt: 1 / 60) }
        XCTAssertEqual(e.temperature, e.baseTemperature, accuracy: 1)
        XCTAssertEqual(e.waterDepth, e.baseWaterDepth, accuracy: 1)
    }
}

final class CatalogTests: XCTestCase {
    func testTotalCount() { XCTAssertEqual(Catalog.totalCount, 5_250_000) }

    func testDeterminism() {
        for c in CatalogCategory.allCases {
            for idx in [0, 50, 12_345, c.count - 1] {
                let a = Catalog.makeBody(Catalog.item(c, idx))
                let b = Catalog.makeBody(Catalog.item(c, idx))
                XCTAssertEqual(a.name, b.name)
                XCTAssertEqual(a.mass, b.mass)
                XCTAssertEqual(a.radius, b.radius)
                XCTAssertEqual(a.seed, b.seed)
                XCTAssertTrue(a.mass > 0 && a.radius > 0)
            }
        }
    }

    func testNamedLookup() {
        XCTAssertTrue(Catalog.search("Sagittarius").contains { $0.name == "Sagittarius A*" })
        XCTAssertTrue(Catalog.search("ton 618").contains { $0.name == "TON 618" })
        XCTAssertTrue(Catalog.search("Kepler-186f").contains { $0.name == "Kepler-186f" })
    }

    func testProceduralSearchRoundTrip() {
        for c in CatalogCategory.allCases {
            let item = Catalog.item(c, NamedObjects.list(c).count + 777)
            let hits = Catalog.search(item.name, in: c)
            XCTAssertTrue(hits.contains(item), "\(item.name) not found in \(c)")
        }
    }
}

final class MiscTests: XCTestCase {
    func testPeriodicTable() {
        XCTAssertEqual(PeriodicTable.elements.count, 118)
        XCTAssertEqual(PeriodicTable.element(1).name, "Hydrogen")
        XCTAssertEqual(PeriodicTable.element(118).name, "Oganesson")
        XCTAssertEqual(PeriodicTable.element(26).symbol, "Fe")
        XCTAssertEqual(Set(PeriodicTable.elements.map { "\($0.row),\($0.column)" }).count, 118)
    }

    func testCompositionRebalanceSumsToOne() {
        var c = Composition.ironSiliconOxygenPlanet
        c.set(79, to: 0.3)
        XCTAssertEqual(c.fraction(of: 79), 0.3, accuracy: 1e-9)
        XCTAssertEqual(c.fractions.values.reduce(0, +), 1, accuracy: 1e-9)
        c.set(26, to: 1)
        XCTAssertEqual(c.fraction(of: 26), 1, accuracy: 1e-9)
        c.set(26, to: 0.5)
        XCTAssertEqual(c.fractions.values.reduce(0, +), 1, accuracy: 1e-9)
    }

    func testTimeWarpMapping() {
        XCTAssertEqual(TimeWarp.rate(forSlider: 0), 0)
        XCTAssertEqual(TimeWarp.rate(forSlider: TimeWarp.fineZone), 1, accuracy: 1e-12)
        XCTAssertEqual(TimeWarp.rate(forSlider: 1), TimeWarp.maxForward, accuracy: TimeWarp.maxForward * 1e-9)
        XCTAssertEqual(TimeWarp.rate(forSlider: -1), TimeWarp.maxReverse, accuracy: -TimeWarp.maxReverse * 1e-9)
        for r in [-1e9, -5.0, -0.5, 0.25, 3600, 1e12] {
            XCTAssertEqual(TimeWarp.rate(forSlider: TimeWarp.slider(forRate: r)), r, accuracy: abs(r) * 1e-9)
        }
        XCTAssertEqual(TimeWarp.format(1), "1.00 sec/second (Real-Time)")
        XCTAssertEqual(TimeWarp.format(TimeWarp.maxReverse), "-30,000 yrs/second")
    }

    func testUnits() {
        XCTAssertEqual(UnitSystem.earth.mass(Phys.earthMass), "1.00 M⊕")
        XCTAssertEqual(UnitSystem.earth.temperature(273.15), "0 °C")
        XCTAssertEqual(UnitSystem.solar.temperature(273.15), "32.00 °F")
        XCTAssertEqual(UnitSystem.metric.diameter(12_742_000), "12,742 km")
    }

    func testSnapshotRoundTrip() throws {
        let sim = Simulation(bodies: Presets.solarSystem(), time: 42)
        let data = try UniverseSnapshot(sim).encoded()
        let back = try UniverseSnapshot.decode(data)
        XCTAssertEqual(back.bodies.count, sim.bodies.count)
        XCTAssertEqual(back.bodies[3], sim.bodies[3])
    }

    func testHabitableZoneOfSun() {
        let hz = Orbits.habitableZone(for: Presets.sun())!
        XCTAssertEqual(hz.inner / Phys.AU, 0.95, accuracy: 0.02)
        XCTAssertEqual(hz.outer / Phys.AU, 1.67, accuracy: 0.03)
    }
}
