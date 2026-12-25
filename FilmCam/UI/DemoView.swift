import UIKit

/// An animated example. Plays forth and back by itself; drag across it to look at each step, tap to play or pause.
final class DemoView: UIView, UIGestureRecognizerDelegate {

    /// As rendered by art/demos.py: this many frames on top of each other.
    private static let frames = 12
    /// How long the first and the last frame stay, in steps.
    private static let rest = 5

    private let marker = UIView()
    private var timer: Timer?
    private var tick = 0
    private var frameIndex = 0 {
        didSet { showFrame() }
    }

    init(named name: String) {
        super.init(frame: .zero)
        layer.contents = UIImage(named: "demo-\(name).jpg")?.cgImage
        layer.cornerRadius = 8
        clipsToBounds = true
        marker.backgroundColor = Paper.orange
        addSubview(marker)
        widthAnchor.constraint(equalTo: heightAnchor, multiplier: 3.0 / 2).isActive = true

        let drag = UIPanGestureRecognizer(target: self, action: #selector(dragged))
        drag.delegate = self
        addGestureRecognizer(drag)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
        isAccessibilityElement = true
        accessibilityLabel = "Animated example"
        accessibilityTraits = .adjustable
        showFrame()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { pause() } else if !UIAccessibility.isReduceMotionEnabled { play() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        showFrame()
    }

    private func showFrame() {
        let count = CGFloat(DemoView.frames)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contentsRect = CGRect(x: 0, y: CGFloat(frameIndex) / count, width: 1, height: 1 / count)
        CATransaction.commit()
        marker.frame = CGRect(x: 0, y: bounds.height - 4, width: bounds.width * CGFloat(frameIndex + 1) / count, height: 4)
        accessibilityValue = "\(frameIndex + 1) of \(DemoView.frames)"
    }

    // MARK: Playing

    private func play() {
        pause()
        tick = frameIndex
        timer = Timer.scheduledTimer(withTimeInterval: 0.18, repeats: true) { [weak self] _ in self?.step() }
    }

    private func pause() {
        timer?.invalidate()
        timer = nil
    }

    /// Forth, a rest, back, a rest.
    private func step() {
        let last = DemoView.frames - 1
        tick = (tick + 1) % (2 * (last + DemoView.rest))
        let back = last + DemoView.rest
        frameIndex = tick < back ? min(tick, last) : max(last - (tick - back), 0)
    }

    // MARK: Touch

    @objc private func tapped() { timer == nil ? play() : pause() }

    @objc private func dragged(_ drag: UIPanGestureRecognizer) {
        pause()
        let position = drag.location(in: self).x / bounds.width
        frameIndex = min(max(Int(position * CGFloat(DemoView.frames)), 0), DemoView.frames - 1)
    }

    /// Up and down scrolls the page.
    override func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard let drag = gesture as? UIPanGestureRecognizer else { return true }
        let speed = drag.velocity(in: self)
        return abs(speed.x) > abs(speed.y)
    }

    override func accessibilityIncrement() {
        pause()
        frameIndex = min(frameIndex + 1, DemoView.frames - 1)
    }

    override func accessibilityDecrement() {
        pause()
        frameIndex = max(frameIndex - 1, 0)
    }
}
