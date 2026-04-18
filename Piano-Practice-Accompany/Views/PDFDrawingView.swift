import UIKit
import QuartzCore

/// Pure-render preview view shown while the user is drawing a rectangle.
/// Non-interactive — pan gestures live on the container above so that
/// multi-touch can pass through to the PDFView's internal scroll.
///
/// Renders via CAShapeLayer (not `draw(_:)`) so the preview always shows
/// up regardless of whether `setNeedsDisplay` happens to invoke the draw
/// cycle at the right moment.
final class PDFDrawingView: UIView {

    private let shapeLayer = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false  // container owns the pan gesture

        shapeLayer.fillColor = UIColor.systemBlue.withAlphaComponent(0.22).cgColor
        shapeLayer.strokeColor = UIColor.systemBlue.cgColor
        shapeLayer.lineWidth = 2
        shapeLayer.lineDashPattern = [6, 4]
        shapeLayer.path = nil
        layer.addSublayer(shapeLayer)
    }

    func showPreview(rect: CGRect) {
        // Disable the implicit animation — we want the preview to snap with
        // the finger, not tween.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shapeLayer.path = UIBezierPath(rect: rect).cgPath
        CATransaction.commit()
    }

    func clearPreview() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shapeLayer.path = nil
        CATransaction.commit()
    }
}
