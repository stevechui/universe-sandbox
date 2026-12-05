import SwiftUI
import UniverseCore

/// Inside SwiftUI views `Body` means `View.Body`, so views use this alias.
typealias CelestialBody = UniverseCore.Body

/// Slider over a logarithmic range.
struct LogSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>

    var body: some View {
        Slider(value: Binding(
            get: { log10(max(range.lowerBound, min(range.upperBound, value))) },
            set: { value = pow(10, $0) }
        ), in: log10(range.lowerBound)...log10(range.upperBound))
    }
}

/// Labeled slider row used throughout the editor.
struct SliderRow: View {
    var title: String
    var valueText: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var log = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text(valueText).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            if log { LogSlider(value: $value, range: range) } else { Slider(value: $value, in: range) }
        }
    }
}

struct ChipToggle: View {
    var title: String
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(isOn ? Color.accentColor.opacity(0.35) : Color.white.opacity(0.08), in: Capsule())
                .overlay(Capsule().stroke(isOn ? Color.accentColor : Color.white.opacity(0.15), lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }
}

struct RailButton: View {
    var systemImage: String
    var label: String
    var active = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: systemImage).font(.system(size: 18, weight: .semibold))
                Text(label).font(.system(size: 9, weight: .semibold))
            }
            .frame(width: 54, height: 50)
            .background(active ? Color.accentColor.opacity(0.4) : Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(active ? Color.accentColor : .white.opacity(0.12)))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .accessibilityLabel(label)
    }
}

extension RGB {
    var color: Color { Color(red: r, green: g, blue: b) }
    init(_ color: Color) {
        let c = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(Double(max(0, min(1, r))), Double(max(0, min(1, g))), Double(max(0, min(1, b))))
    }
}

extension ElementCategory {
    var color: Color {
        switch self {
        case .alkali: return Color(red: 0.95, green: 0.45, blue: 0.4)
        case .alkaline: return Color(red: 0.98, green: 0.7, blue: 0.35)
        case .transition: return Color(red: 0.55, green: 0.65, blue: 0.95)
        case .postTransition: return Color(red: 0.5, green: 0.8, blue: 0.75)
        case .metalloid: return Color(red: 0.6, green: 0.8, blue: 0.45)
        case .nonmetal: return Color(red: 0.4, green: 0.85, blue: 0.55)
        case .halogen: return Color(red: 0.95, green: 0.85, blue: 0.35)
        case .noble: return Color(red: 0.75, green: 0.55, blue: 0.95)
        case .lanthanide: return Color(red: 0.95, green: 0.55, blue: 0.75)
        case .actinide: return Color(red: 0.85, green: 0.45, blue: 0.6)
        case .unknown: return Color(white: 0.55)
        }
    }
}

/// Glass panel background used by HUD elements.
struct HUDPanel: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial.opacity(0.85), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.1)))
            .environment(\.colorScheme, .dark)
    }
}

extension View {
    func hudPanel() -> some View { modifier(HUDPanel()) }
}
