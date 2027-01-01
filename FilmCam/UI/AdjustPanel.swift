import FilmCamCore
import UIKit

/// The values of the exposure, and a ruler that changes the chosen one.
final class AdjustPanel: UIView {

    static let size = CGSize(width: 370, height: 80)

    var onSetting: (CameraControls.Setting) -> Void = { _ in }
    /// How far the value should move, as a fraction of its range, see `Ruler`.
    var onDrag: (Double) -> Void = { _ in }
    var onAutomatic: () -> Void = {}
    var isGlass = false {
        didSet {
            guard isGlass != oldValue else { return }
            for button in values {
                Theme.style(button, dark: false, glass: isGlass)
                // Has it written again, in the other colour.
                button.accessibilityValue = nil
            }
            Theme.style(automatic, dark: true, glass: isGlass)
            scale.backgroundColor = isGlass ? Theme.glass : AdjustPanel.grey
            marks.strokeColor = (isGlass ? UIColor.white : Theme.ink).withAlphaComponent(0.55).cgColor
        }
    }

    private static let settings: [CameraControls.Setting] = [.shutter, .iso, .brightness, .whiteBalance, .focus]
    private static let titles = ["SHUTTER", "ISO", "LIGHT", "WHITE", "FOCUS"]
    /// The length of the ruler's scale.
    private static let travel: CGFloat = 260

    private lazy var values = AdjustPanel.settings.map { _ in
        Theme.key("", dark: false, target: self, action: #selector(valueTapped))
    }
    private lazy var automatic = Theme.key("Auto", dark: true, size: 14, target: self, action: #selector(automaticTapped))
    private static let grey = UIColor(white: 0.78, alpha: 1)
    private let marks = CAShapeLayer()
    private let scale = UIControl()
    private let needle = UIView()
    private var lastDrag: TimeInterval?

    init() {
        super.init(frame: CGRect(origin: .zero, size: AdjustPanel.size))
        for (index, button) in values.enumerated() {
            button.accessibilityLabel = ["Shutter", "ISO", "Brightness", "White balance", "Focus"][index]
            button.titleLabel?.numberOfLines = 2
            button.titleLabel?.textAlignment = .center
            button.layer.cornerRadius = 8
            add(button, x: CGFloat(index) * 75, y: 0, width: 70, height: 38)
        }

        automatic.accessibilityLabel = "AUTO"
        add(automatic, x: 0, y: 42, width: 62, height: 38)

        let ticks = UIBezierPath()
        for index in 0...52 {
            let x = CGFloat(index) * AdjustPanel.travel / 52 + 20
            ticks.move(to: CGPoint(x: x, y: index % 4 == 0 ? 7 : 13))
            ticks.addLine(to: CGPoint(x: x, y: 31))
        }
        marks.path = ticks.cgPath
        marks.strokeColor = Theme.ink.withAlphaComponent(0.55).cgColor
        marks.lineWidth = 1.5
        scale.backgroundColor = AdjustPanel.grey
        scale.layer.cornerRadius = 10
        scale.layer.addSublayer(marks)
        needle.backgroundColor = .white
        needle.layer.cornerRadius = 9
        needle.layer.borderWidth = 2
        needle.layer.borderColor = Theme.ink.cgColor
        needle.isUserInteractionEnabled = false
        scale.add(needle, x: 0, y: 2, width: 18, height: 34)
        scale.addTarget(self, action: #selector(dragged), for: [.touchDragInside, .touchDragOutside])
        scale.addTarget(self, action: #selector(dragStarted), for: .touchDown)
        scale.isAccessibilityElement = true
        scale.accessibilityTraits = .adjustable
        scale.accessibilityLabel = "Ruler"
        add(scale, x: 70, y: 42, width: AdjustPanel.travel + 40, height: 38)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ controls: CameraControls, metered: Reading, error: Float, limits: ExposureLimits?) {
        let manual = controls.manual
        let texts = [
            ExposureMath.shutterLabel(manual.shutter ?? metered.exposure.seconds),
            "\(Int((manual.iso ?? metered.exposure.iso).rounded()))",
            controls.mode == .manual ? ExposureControl.meter(error) : ExposureControl.biasLabel(controls.bias),
            manual.kelvin.map { "\(Int($0 / 50) * 50)K" } ?? "Auto",
            manual.focus.map { String(format: "%.2f", $0) } ?? "Auto"
        ]
        for (index, button) in values.enumerated() {
            // Called with every movement of the ruler: setting a title is slow, so only a new one.
            let isSelected = AdjustPanel.settings[index] == controls.selected
            guard button.accessibilityValue != texts[index] || button.isSelected != isSelected else { continue }
            button.isSelected = isSelected
            let color = isGlass ? (isSelected ? Theme.glow : .white) : (isSelected ? Theme.accent : Theme.ink)
            let text = NSMutableAttributedString(string: AdjustPanel.titles[index] + "\n", attributes: [
                .font: Paper.text(9, bold: true), .foregroundColor: color.withAlphaComponent(0.7)
            ])
            text.append(NSAttributedString(string: texts[index], attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .bold), .foregroundColor: color
            ]))
            button.setAttributedTitle(text, for: .normal)
            button.accessibilityValue = texts[index]
        }

        guard let limits = limits else { return }
        let position = controls.position(metered: metered, limits: limits)
        needle.frame.origin.x = 11 + CGFloat(position) * AdjustPanel.travel
        scale.accessibilityValue = texts[AdjustPanel.settings.firstIndex(of: controls.selected) ?? 0]
    }

    @objc private func valueTapped(_ button: UIButton) {
        if let index = values.firstIndex(of: button) { onSetting(AdjustPanel.settings[index]) }
    }

    @objc private func dragged(_ control: UIControl, event: UIEvent) {
        guard let touch = event.touches(for: control)?.first else { return }
        let distance = touch.location(in: control).x - touch.previousLocation(in: control).x
        // The first movement of a touch has no time to measure from: it counts as slow.
        let seconds = touch.timestamp - (lastDrag ?? touch.timestamp)
        lastDrag = touch.timestamp
        onDrag(Ruler.amount(moved: Double(distance / AdjustPanel.travel), seconds: seconds))
    }

    @objc private func dragStarted() { lastDrag = nil }

    @objc private func automaticTapped() { onAutomatic() }
}
