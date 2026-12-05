import SwiftUI
import UniverseCore

struct RootView: View {
    @Bindable var model: AppModel
    @Environment(\.horizontalSizeClass) private var hSize

    var body: some View {
        ZStack {
            UniverseView(model: model)
                .ignoresSafeArea()

            VStack(spacing: 8) {
                TopBar(model: model)
                ToolChip(model: model)
                Spacer(minLength: 0)
                HStack(alignment: .bottom) {
                    ToolRail(model: model)
                    Spacer()
                    ScaleRuler(model: model)
                }
                TimeWarpBar(model: model)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            if let banner = model.banner {
                VStack {
                    HStack(spacing: 8) {
                        Text(banner.icon)
                        Text(banner.text).font(.footnote.weight(.semibold))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .hudPanel()
                    .padding(.top, 110)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
            }

            if model.flightNotesVisible {
                FlightNotesCard(model: model)
            }
            if model.showTutorial {
                TutorialOverlay(model: model)
                    .transition(.opacity)
            }
        }
        .animation(.spring(duration: 0.35), value: model.banner)
        // Only shown while a body is selected (also overrides macOS window-state restoration at launch).
        .inspector(isPresented: Binding(
            get: { model.monitorOpen && model.selectedID != nil },
            set: { model.monitorOpen = $0 })) {
            MonitorView(model: model)
                .inspectorColumnWidth(min: 340, ideal: 400, max: 520)
                .presentationDetents([.medium, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
        .sheet(isPresented: $model.showInventory) {
            InventoryView(model: model)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $model.showSettings) {
            SettingsView(model: model)
        }
        .statusBarHidden()
    }
}

/// Live status text, isolated so its constant updates don't re-render the buttons around it.
struct StatusLine: View {
    let model: AppModel

    var body: some View {
        Text("v1.55 · \(model.bodyCount) bodies · t = \(model.simTimeLabel) · \(model.zoomLabel)")
            .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            .lineLimit(1)
    }
}

struct TopBar: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("My Universe Sandbox").font(.headline)
                    StatusLine(model: model)
                }
                Spacer()
                Button { model.showSettings = true; model.audio.click() } label: {
                    Image(systemName: "gearshape.fill").font(.title3)
                        .frame(width: 40, height: 40)
                        .background(.black.opacity(0.35), in: Circle())
                }
                .accessibilityLabel("Settings")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ChipToggle(title: "📏 1:1 True Scale", isOn: Binding(
                        get: { model.trueScale },
                        set: { on in
                            model.trueScale = on
                            if !on && model.camera.zoom > Camera.maxZoom { model.setZoom(Camera.maxZoom) }
                        }))
                    ChipToggle(title: "🌱 Habitable Zones", isOn: $model.showHabitableZones)
                    ChipToggle(title: "🎷 Jazz & SFX", isOn: $model.musicOn)
                    ChipToggle(title: "〰️ Trails", isOn: $model.showTrails)
                    ChipToggle(title: "🏷️ Labels", isOn: $model.showLabels)
                }
            }
        }
        .foregroundStyle(.white)
    }
}

/// Persistent spawn-brush / laser status chip with "Done ✕".
struct ToolChip: View {
    @Bindable var model: AppModel

    var body: some View {
        Group {
            if let item = model.tool.spawnItem {
                HStack(spacing: 10) {
                    Text(item.kind.emoji)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Placing \(item.name)").font(.subheadline.weight(.semibold))
                        Text("Tap to place (auto-orbit) · drag back to slingshot").font(.caption2).foregroundStyle(.secondary)
                    }
                    Button("Done ✕") { model.tool = .navigate }
                        .buttonStyle(.borderedProminent).controlSize(.small)
                }
                .padding(10).hudPanel()
            } else if model.tool == .laser {
                HStack(spacing: 10) {
                    Text("🔦")
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Space Laser armed").font(.subheadline.weight(.semibold))
                        Text("Hold & drag over a body to heat it").font(.caption2).foregroundStyle(.secondary)
                    }
                    Button { model.showLaserSettings.toggle() } label: { Image(systemName: "slider.horizontal.3") }
                        .buttonStyle(.bordered).controlSize(.small)
                        .popover(isPresented: $model.showLaserSettings) {
                            LaserControls(model: model).presentationCompactAdaptation(.popover)
                        }
                    Button("Done ✕") { model.tool = .navigate }
                        .buttonStyle(.borderedProminent).controlSize(.small)
                }
                .padding(10).hudPanel()
            }
        }
        .foregroundStyle(.white)
    }
}

struct ToolRail: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 8) {
            RailButton(systemImage: "hand.draw", label: "Navigate", active: model.tool == .navigate) {
                model.tool = .navigate
            }
            RailButton(systemImage: "sparkles", label: "Inventory", active: model.tool.isSpawn) {
                model.showInventory = true
                model.audio.click()
            }
            RailButton(systemImage: "flashlight.on.fill", label: "Laser", active: model.tool == .laser) {
                model.tool = model.tool == .laser ? .navigate : .laser
                model.audio.click()
            }
            RailButton(systemImage: "scope", label: "Recenter") { model.recenter() }
            RailButton(systemImage: "plus.magnifyingglass", label: "Zoom in") { model.setZoom(model.camera.zoom * 2) }
            RailButton(systemImage: "minus.magnifyingglass", label: "Zoom out") { model.setZoom(model.camera.zoom / 2) }
        }
    }
}

/// Live scale ruler; in 1:1 true-scale mode it also shows real-size comparisons.
struct ScaleRuler: View {
    let model: AppModel

    var body: some View {
        let _ = model.tick
        let mpp = model.camera.metersPerPoint
        let (len, label) = ScaleRuler.niceLength(maxMeters: 140 * mpp)
        let width = CGFloat(len / mpp)
        VStack(alignment: .trailing, spacing: 4) {
            if model.trueScale {
                Text("1:1 TRUE SCALE · 1 AU = 149,597,870 km\nSun = 109 × Earth · Jupiter = 11.2 × Earth")
                    .font(.system(size: 9, weight: .semibold)).multilineTextAlignment(.trailing)
                    .foregroundStyle(.green)
            }
            Text(label).font(.caption2.monospacedDigit())
            Rectangle().fill(.white).frame(width: max(10, width), height: 2)
                .overlay(alignment: .leading) { Rectangle().fill(.white).frame(width: 2, height: 8) }
                .overlay(alignment: .trailing) { Rectangle().fill(.white).frame(width: 2, height: 8) }
        }
        .padding(8)
        .hudPanel()
        .foregroundStyle(.white)
        .allowsHitTesting(false)
    }

    static func niceLength(maxMeters: Double) -> (Double, String) {
        let ly = Phys.lightYear
        let unit: (Double, String)
        if maxMeters >= ly * 0.5 { unit = (ly, "ly") }
        else if maxMeters >= Phys.AU * 0.5 { unit = (Phys.AU, "AU") }
        else if maxMeters >= 1_000 { unit = (1_000, "km") }
        else { unit = (1, "m") }
        let v = maxMeters / unit.0
        let e = floor(log10(v))
        let base = pow(10, e)
        let m = v / base
        let nice = m >= 5 ? 5 : m >= 2 ? 2 : 1
        let value = Double(nice) * base
        let text = value >= 1 ? UnitFormat.number(value) : String(format: "%g", value)
        return (value * unit.0, "\(text) \(unit.1)")
    }
}
