import SwiftUI

struct LaserControls: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("🔦 High-Energy Space Laser").font(.headline)
            ColorPicker("Beam color", selection: $model.laserColor, supportsOpacity: false)
            HStack(spacing: 8) {
                ForEach([Color.red, .orange, .green, .cyan, .purple, .white], id: \.self) { c in
                    Circle().fill(c).frame(width: 24, height: 24)
                        .overlay(Circle().stroke(.white.opacity(0.4)))
                        .onTapGesture { model.laserColor = c }
                }
            }
            SliderRow(title: "Intensity", valueText: "\(Int(model.laserIntensity * 100))%", value: $model.laserIntensity, range: 0.05...1)
            SliderRow(title: "Aperture width", valueText: String(format: "%.0f pt", model.laserWidth), value: $model.laserWidth, range: 1...30)
            Text("Heats bodies in real time: oceans boil above 373 K, magma fissures glow above 750 K. Bodies cool back toward equilibrium at a rate tied to the time warp.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding()
        .frame(width: 320)
    }
}
