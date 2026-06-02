import AppKit
import QuartzCore

/// A continuously scrolling marquee, like trading-floor ticker tape.
///
/// The content is rendered into N identical text layers tiled edge to edge, and
/// the container is animated left by exactly one content-width on an infinite
/// loop. Because each copy slides into the position its left-hand neighbour just
/// vacated, the wrap is invisible — a seamless, never-ending scroll.
///
/// N is chosen so the tiled copies always cover the full view width plus one
/// spare, even when the whole tape is narrower than the Touch Bar; with too few
/// copies a gap would open at the right edge and the tape would appear to stop.
final class TickerView: NSView {
    var pointsPerSecond: CGFloat = 40

    private let scrollLayer = CALayer()
    private var copies: [CATextLayer] = []
    /// Width of one repetition: the text plus the trailing gap before it repeats.
    private var unitWidth: CGFloat = 0

    /// Extra trailing space between the end of one loop and the start of the next.
    /// Kept at 0: the rendered tape already ends with a "    •    " separator, so
    /// the loop boundary spaces exactly like the gap between any two symbols.
    /// Any non-zero value here would make the last→first gap visibly wider.
    private let gap: CGFloat = 0

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.masksToBounds = true

        scrollLayer.anchorPoint = CGPoint(x: 0, y: 0.5)
        layer?.addSublayer(scrollLayer)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(attributed: NSAttributedString) {
        let textSize = attributed.size()
        // Capture how far through the current loop we are *before* changing the
        // geometry, so a data refresh resumes from the same point instead of
        // snapping the tape back to the first symbol.
        let phase = currentScrollPhase()

        let height = bounds.height
        let textWidth = ceil(textSize.width)
        let textHeight = ceil(textSize.height)
        let y = (height - textHeight) / 2
        unitWidth = textWidth + gap

        // Enough copies to cover the viewport at any scroll offset within one unit,
        // with a spare so no black gap can ever reach the right edge.
        let count = unitWidth > 0 ? max(2, Int(ceil(bounds.width / unitWidth)) + 2) : 1

        if copies.count != count {
            copies.forEach { $0.removeFromSuperlayer() }
            let scale = NSScreen.main?.backingScaleFactor ?? 2
            copies = (0..<count).map { _ in
                let textLayer = CATextLayer()
                textLayer.contentsScale = scale
                textLayer.alignmentMode = .left
                textLayer.truncationMode = .none
                textLayer.isWrapped = false
                scrollLayer.addSublayer(textLayer)
                return textLayer
            }
        }

        for (index, textLayer) in copies.enumerated() {
            textLayer.string = attributed
            textLayer.frame = CGRect(x: CGFloat(index) * unitWidth, y: y, width: textWidth, height: textHeight)
        }

        scrollLayer.frame = CGRect(x: 0, y: 0, width: unitWidth * CGFloat(count), height: height)
        scrollLayer.position = CGPoint(x: 0, y: height / 2)

        restartAnimation(resumingAt: phase)
    }

    /// The fraction (0..<1) of the current loop the tape has scrolled through,
    /// read from the live presentation layer. Returns 0 if nothing is animating.
    private func currentScrollPhase() -> CGFloat {
        guard unitWidth > 0, let presentationX = scrollLayer.presentation()?.position.x else { return 0 }
        let fraction = (-presentationX / unitWidth).truncatingRemainder(dividingBy: 1)
        return fraction < 0 ? fraction + 1 : fraction
    }

    private func restartAnimation(resumingAt phase: CGFloat = 0) {
        scrollLayer.removeAnimation(forKey: "scroll")
        guard unitWidth > 0 else { return }

        let duration = CFTimeInterval(unitWidth / max(pointsPerSecond, 1))
        let animation = CABasicAnimation(keyPath: "position.x")
        animation.fromValue = 0
        animation.toValue = -unitWidth
        animation.duration = duration
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        // Resume mid-cycle so the scroll position is preserved across refreshes.
        animation.timeOffset = Double(phase) * duration
        scrollLayer.add(animation, forKey: "scroll")
    }
}
