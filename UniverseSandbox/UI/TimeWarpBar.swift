import SwiftUI
import UniverseCore

/// Bipolar time-warp control: -30,000 yrs/s … paused … real-time … +300,000 yrs/s.
struct TimeWarpBar: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Image(systemName: model.warpRate < 0 ? "backward.fill" : model.warpRate == 0 ? "pause.fill" : "forward.fill")
                    .foregroundStyle(model.warpRate < 0 ? .orange : model.warpRate == 0 ? .gray : .green)
                Text(TimeWarp.format(model.warpRate, unit: model.warpUnit))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Text(model.physicsMode).font(.caption2).foregroundStyle(.secondary)
                Menu {
                    Picker("Unit", selection: $model.warpUnit) {
                        ForEach(TimeWarp.DisplayUnit.allCases) { Text($0.title).tag($0) }
                    }
                } label: {
                    Text(model.warpUnit.title).font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.white.opacity(0.1), in: Capsule())
                }
            }
            HStack(spacing: 6) {
                Text("-30k").font(.caption2).foregroundStyle(.orange)
                Slider(value: Binding(
                    get: { TimeWarp.slider(forRate: model.warpRate) },
                    set: { p in
                        // Snap to pause and real-time near their positions.
                        if abs(p) < 0.01 { model.warpRate = 0 }
                        else if abs(p - TimeWarp.fineZone) < 0.01 { model.warpRate = 1 }
                        else { model.warpRate = TimeWarp.rate(forSlider: p) }
                    }), in: -1...1)
                    .tint(model.warpRate < 0 ? .orange : .green)
                Text("+300k").font(.caption2).foregroundStyle(.green)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(TimeWarp.presets) { p in
                        Button(p.label) { model.applyPreset(p) }
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(isActive(p) ? Color.accentColor.opacity(0.45) : Color.white.opacity(0.08), in: Capsule())
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(10)
        .hudPanel()
        .foregroundStyle(.white)
    }

    private func isActive(_ p: TimeWarp.Preset) -> Bool {
        p.label != "+1s" && abs(model.warpRate - p.rate) < 1e-9 * max(1, abs(p.rate))
    }
}
