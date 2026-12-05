import MetalKit
import SwiftUI

/// MTKView hosting the renderer plus all touch / pointer gestures.
final class UniverseMTKView: MTKView, UIGestureRecognizerDelegate {
    weak var model: AppModel?
    private var renderer: Renderer?
    /// Name labels: native UILabels repositioned by the renderer in the same frame as the bodies.
    private let labelLayer = UIView()
    private var labelPool: [UILabel] = []

    private lazy var oneFingerPan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
    private lazy var twoFingerPan = UIPanGestureRecognizer(target: self, action: #selector(handleTwoFingerPan(_:)))
    private lazy var pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
    private lazy var scroll = UIPanGestureRecognizer(target: self, action: #selector(handleScroll(_:)))
    private lazy var doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
    /// Waits for the double-tap to fail (navigate mode).
    private lazy var delayedTap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
    /// Fires immediately (spawn brush / laser modes).
    private lazy var immediateTap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))

    init(model: AppModel) {
        self.model = model
        super.init(frame: .zero, device: MTLCreateSystemDefaultDevice())
        colorPixelFormat = .bgra8Unorm
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        preferredFramesPerSecond = 60
        isMultipleTouchEnabled = true
        framebufferOnly = true
        renderer = Renderer(view: self, model: model)
        delegate = renderer
        labelLayer.isUserInteractionEnabled = false
        addSubview(labelLayer)

        oneFingerPan.maximumNumberOfTouches = 1
        oneFingerPan.delegate = self
        twoFingerPan.minimumNumberOfTouches = 2
        twoFingerPan.delegate = self
        pinch.delegate = self
        scroll.allowedScrollTypesMask = .all
        scroll.maximumNumberOfTouches = 0
        doubleTap.numberOfTapsRequired = 2
        delayedTap.require(toFail: doubleTap)
        for g in [oneFingerPan, twoFingerPan, pinch, scroll, doubleTap, delayedTap, immediateTap] as [UIGestureRecognizer] {
            addGestureRecognizer(g)
        }
        updateForTool(.navigate)
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        labelLayer.frame = bounds
    }

    /// Called by the renderer every frame, right after the simulation step.
    func layoutLabels(_ labels: [LabelInfo]) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        while labelPool.count < labels.count {
            let l = UILabel()
            l.font = .systemFont(ofSize: 11, weight: .medium)
            l.textAlignment = .center
            labelLayer.addSubview(l)
            labelPool.append(l)
        }
        for (i, label) in labelPool.enumerated() {
            guard i < labels.count else { label.isHidden = true; continue }
            let info = labels[i]
            label.isHidden = false
            if label.text != info.text { label.text = info.text }
            label.textColor = info.highlighted ? UIColor(red: 0.55, green: 0.9, blue: 1, alpha: 1) : UIColor(white: 1, alpha: 0.75)
            let size = label.intrinsicContentSize
            label.frame = CGRect(x: info.point.x - size.width / 2, y: info.point.y - size.height / 2,
                                 width: size.width, height: size.height)
        }
        CATransaction.commit()
    }

    func updateForTool(_ tool: Tool) {
        let navigate = tool == .navigate
        doubleTap.isEnabled = navigate
        delayedTap.isEnabled = navigate
        immediateTap.isEnabled = !navigate
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        // Two-finger pan and pinch work together.
        (g === pinch && other === twoFingerPan) || (g === twoFingerPan && other === pinch)
    }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        guard let model else { return }
        let pt = g.location(in: self)
        switch g.state {
        case .began:
            model.panBegan(at: pt)
        case .changed:
            let t = g.translation(in: self)
            g.setTranslation(.zero, in: self)
            model.panChanged(at: pt, translation: CGSize(width: t.x, height: t.y))
        case .ended, .cancelled, .failed:
            model.panEnded(at: pt)
        default: break
        }
    }

    @objc private func handleTwoFingerPan(_ g: UIPanGestureRecognizer) {
        guard let model, g.state == .changed else { return }
        let t = g.translation(in: self)
        g.setTranslation(.zero, in: self)
        model.cameraPan(by: CGSize(width: t.x, height: t.y))
    }

    @objc private func handlePinch(_ g: UIPinchGestureRecognizer) {
        guard let model, g.state == .changed || g.state == .began else { return }
        model.pinch(scale: Double(g.scale), at: g.location(in: self))
        g.scale = 1
    }

    @objc private func handleScroll(_ g: UIPanGestureRecognizer) {
        guard let model, g.state == .changed else { return }
        let t = g.translation(in: self)
        g.setTranslation(.zero, in: self)
        model.pinch(scale: exp(Double(t.y) * 0.006), at: g.location(in: self))
    }

    @objc private func handleTap(_ g: UITapGestureRecognizer) {
        model?.tap(at: g.location(in: self))
    }

    @objc private func handleDoubleTap(_ g: UITapGestureRecognizer) {
        model?.doubleTap(at: g.location(in: self))
    }
}

struct UniverseView: UIViewRepresentable {
    let model: AppModel

    func makeUIView(context: Context) -> UniverseMTKView {
        UniverseMTKView(model: model)
    }

    func updateUIView(_ view: UniverseMTKView, context: Context) {
        view.updateForTool(model.tool)
    }
}
