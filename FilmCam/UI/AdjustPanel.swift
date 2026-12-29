import FilmCamCore
import UIKit

/// The manual controls, in place of the film strip: the mode, the values, and a ruler for the chosen value.
final class AdjustPanel: UIView {

    static let height: CGFloat = 134

    var onMode: (CameraControls.Mode) -> Void = { _ in }
    var onSetting: (CameraControls.Setting) -> Void = { _ in }
    /// How far the finger moved, as a fraction of the setting's range.
    var onDrag: (Double) -> Void = { _ in }
    var onAutomatic: () -> Void = {}

    private static let modeNames = ["AUTO mode", "Shutter mode", "ISO mode", "Manual mode"]
    private static let settings: [CameraControls.Setting] = [.shutter, .iso, .brightness, .whiteBalance, .focus]
    private static let titles = ["SHUTTER", "ISO", "LIGHT", "WHITE", "FOCUS"]
    /// The length of the ruler's scale.
    private static let travel: CGFloat = 300

    private lazy var modes = ["AUTO", "S", "ISO", "M"].map {
        Theme.button($0, size: 16, target: self, action: #selector(modeTapped))
    }
    private lazy var values = AdjustPanel.settings.map { _ in
        Theme.button("", size: 14, target: self, action: #selector(valueTapped))
    }
    private let scale = UIControl()
    private let needle = UIView()

    init() {
        super.init(frame: .zero)
        for (index, button) in modes.enumerated() {
            button.accessibilityLabel = AdjustPanel.modeNames[index]
            button.layer.cornerRadius = 19
            add(button, x: CGFloat(index) * 95.5, y: 0, width: 95.5, height: 38)
        }
        for (index, button) in values.enumerated() {
            button.accessibilityLabel = ["Shutter", "ISO", "Brightness", "White balance", "Focus"][index]
            button.titleLabel?.numberOfLines = 2
            button.titleLabel?.textAlignment = .center
            button.layer.cornerRadius = 8
            add(button, x: CGFloat(index) * 76.4, y: 40, width: 76.4, height: 42)
        }

        let automatic = Theme.button("Auto", size: 15, target: self, action: #selector(automaticTapped))
        automatic.setTitleColor(Theme.accent, for: .normal)
        automatic.accessibilityLabel = "AUTO"
        add(automatic, x: 0, y: 86, width: 62, height: 48)

        let ticks = UIBezierPath()
        for index in 0...50 {
            let x = CGFloat(index) * AdjustPanel.travel / 50 + 20
            ticks.move(to: CGPoint(x: x, y: index % 5 == 0 ? 10 : 18))
            ticks.addLine(to: CGPoint(x: x, y: 36))
        }
        let marks = CAShapeLayer()
        marks.path = ticks.cgPath
        marks.strokeColor = Theme.ink.withAlphaComponent(0.6).cgColor
        marks.lineWidth = 1
        scale.layer.addSublayer(marks)
        needle.backgroundColor = Theme.accent
        needle.isUserInteractionEnabled = false
        scale.add(needle, x: 0, y: 4, width: 4, height: 40)
        scale.addTarget(self, action: #selector(dragged), for: [.touchDragInside, .touchDragOutside])
        scale.isAccessibilityElement = true
        scale.accessibilityTraits = .adjustable
        scale.accessibilityLabel = "Ruler"
        add(scale, x: 42 + 0, y: 86, width: AdjustPanel.travel + 40, height: 48)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ controls: CameraControls, metered: Exposure, error: Float, limits: ExposureLimits?) {
        for (index, button) in modes.enumerated() {
            let isSelected = index == controls.mode.rawValue
            button.backgroundColor = isSelected ? Theme.ink : .clear
            button.setTitleColor(isSelected ? Theme.paper : Theme.ink, for: .normal)
            button.setTitleColor(isSelected ? Theme.paper : Theme.ink, for: .selected)
            button.isSelected = isSelected
        }

        let manual = controls.manual
        let texts = [
            ExposureMath.shutterLabel(manual.shutter ?? metered.seconds),
            "\(Int((manual.iso ?? metered.iso).rounded()))",
            controls.mode == .manual ? ExposureControl.meter(error) : ExposureControl.biasLabel(controls.bias),
            manual.kelvin.map { "\(Int($0 / 50) * 50)K" } ?? "Auto",
            manual.focus.map { String(format: "%.2f", $0) } ?? "Auto"
        ]
        for (index, button) in values.enumerated() {
            let isSelected = AdjustPanel.settings[index] == controls.selected
            let color = isSelected ? Theme.accent : Theme.ink
            let text = NSMutableAttributedString(string: AdjustPanel.titles[index] + "\n", attributes: [
                .font: Paper.text(9, bold: true), .foregroundColor: color.withAlphaComponent(0.65)
            ])
            text.append(NSAttributedString(string: texts[index], attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .semibold), .foregroundColor: color
            ]))
            button.setAttributedTitle(text, for: .normal)
            button.backgroundColor = isSelected ? Theme.accent.withAlphaComponent(0.12) : .clear
            button.accessibilityValue = texts[index]
        }

        guard let limits = limits else { return }
        let position = controls.position(metered: metered, limits: limits)
        needle.frame.origin.x = 18 + CGFloat(position) * AdjustPanel.travel
        scale.accessibilityValue = texts[AdjustPanel.settings.firstIndex(of: controls.selected) ?? 0]
    }

    @objc private func modeTapped(_ button: UIButton) {
        if let mode = modes.firstIndex(of: button).flatMap(CameraControls.Mode.init(rawValue:)) { onMode(mode) }
    }

    @objc private func valueTapped(_ button: UIButton) {
        if let index = values.firstIndex(of: button) { onSetting(AdjustPanel.settings[index]) }
    }

    @objc private func dragged(_ control: UIControl, event: UIEvent) {
        guard let touch = event.touches(for: control)?.first else { return }
        let distance = touch.location(in: control).x - touch.previousLocation(in: control).x
        onDrag(Double(distance / AdjustPanel.travel))
    }

    @objc private func automaticTapped() { onAutomatic() }
}
