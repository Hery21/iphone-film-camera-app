import FilmCamCore
import UIKit

/// The drawn camera. Everything on it is placed in the coordinates of the iPhone 5s screen, 320 x 568, like the
/// artwork (`art/camera.html`); on other phones the whole body is scaled.
final class CameraBody: UIImageView {

    static let size = CGSize(width: 320, height: 568)

    init(artwork: String) {
        super.init(image: UIImage(named: artwork))
        bounds.size = CameraBody.size
        isUserInteractionEnabled = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func fit(in area: CGRect) {
        let target = Framing.fit(CameraBody.size, in: area)
        let scale = target.width / CameraBody.size.width
        transform = CGAffineTransform(scaleX: scale, y: scale)
        center = CGPoint(x: target.midX, y: target.midY)
    }
}

/// AUTO, S, ISO and M side by side: each is one tap away.
final class ModeSwitch: UIView {

    var onSelect: (CameraControls.Mode) -> Void = { _ in }

    private static let titles = ["AUTO", "S", "ISO", "M"]
    private static let names = ["AUTO mode", "Shutter mode", "ISO mode", "Manual mode"]
    /// The width of one position, as drawn in the artwork.
    private static let step: CGFloat = 286.0 / 4

    private let chip = UIImageView(image: UIImage(named: "chip"))
    private lazy var buttons = CameraControls.Mode.allCases.map { _ in UIButton(type: .custom) }

    init() {
        super.init(frame: .zero)
        add(chip, x: 2, y: 3, width: 68, height: 34)
        for (index, button) in buttons.enumerated() {
            button.setTitle(ModeSwitch.titles[index], for: .normal)
            button.titleLabel?.font = Theme.engraved(17)
            button.accessibilityLabel = ModeSwitch.names[index]
            button.addTarget(self, action: #selector(tapped), for: .touchUpInside)
            add(button, x: CGFloat(index) * ModeSwitch.step, y: 0, width: ModeSwitch.step, height: 40)
        }
        show(.auto)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ mode: CameraControls.Mode) {
        for (index, button) in buttons.enumerated() {
            let isSelected = index == mode.rawValue
            button.setTitleColor(isSelected ? Theme.ink : .white, for: .normal)
            button.isSelected = isSelected
        }
        let x = 2 + CGFloat(mode.rawValue) * ModeSwitch.step
        guard chip.frame.minX != x else { return }
        UIView.animate(withDuration: 0.2) { self.chip.frame.origin.x = x }
    }

    @objc private func tapped(_ button: UIButton) {
        if let mode = buttons.firstIndex(of: button).flatMap(CameraControls.Mode.init(rawValue:)) { onSelect(mode) }
    }
}

/// The scale that changes the selected setting: drag along it. It lies over the foot of the picture while in use.
final class Ruler: UIView {

    /// How far the finger moved, as a fraction of the setting's range.
    var onDrag: (Double) -> Void = { _ in }
    var onAutomatic: () -> Void = {}
    var onDone: () -> Void = {}

    private let scale = UIControl()
    private let needle = UIView()

    init() {
        super.init(frame: .zero)
        backgroundColor = UIColor(white: 0, alpha: 0.7)
        layer.cornerRadius = 8

        let automatic = Theme.button("AUTO", size: 14, target: self, action: #selector(automaticTapped))
        automatic.setTitleColor(Theme.accent, for: .normal)
        add(automatic, x: 0, y: 0, width: 58, height: 56)
        let done = Theme.button("✓", size: 22, target: self, action: #selector(doneTapped))
        done.accessibilityLabel = "Done"
        add(done, x: 228, y: 0, width: 48, height: 56)

        let ticks = CAShapeLayer()
        let path = UIBezierPath()
        for index in 0...40 {
            let x = CGFloat(index) * 4 + 4
            path.move(to: CGPoint(x: x, y: index % 5 == 0 ? 14 : 22))
            path.addLine(to: CGPoint(x: x, y: 40))
        }
        ticks.path = path.cgPath
        ticks.strokeColor = UIColor(white: 1, alpha: 0.7).cgColor
        ticks.lineWidth = 1
        scale.layer.addSublayer(ticks)
        needle.backgroundColor = Theme.accent
        needle.isUserInteractionEnabled = false
        scale.add(needle, x: 82, y: 6, width: 4, height: 44)
        scale.addTarget(self, action: #selector(dragged), for: [.touchDragInside, .touchDragOutside])
        scale.isAccessibilityElement = true
        scale.accessibilityTraits = .adjustable
        scale.accessibilityLabel = "Ruler"
        add(scale, x: 58, y: 0, width: 168, height: 56)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// `position` 0...1, `value` for VoiceOver.
    func show(position: Double, value: String) {
        needle.frame.origin.x = 2 + CGFloat(position) * 160
        scale.accessibilityValue = value
    }

    @objc private func dragged(_ control: UIControl, event: UIEvent) {
        guard let touch = event.touches(for: control)?.first else { return }
        let distance = touch.location(in: control).x - touch.previousLocation(in: control).x
        onDrag(Double(distance) / 160)
    }

    @objc private func automaticTapped() { onAutomatic() }
    @objc private func doneTapped() { onDone() }
}

/// The display on the camera's top. Tap a value to change it with the ruler.
final class StatusDisplay: UIView {

    var onTap: (CameraControls.Setting) -> Void = { _ in }

    private let settings: [CameraControls.Setting] = [.shutter, .iso, .brightness, .whiteBalance, .focus]
    private lazy var buttons = settings.map { _ in UIButton(type: .custom) }

    init() {
        super.init(frame: .zero)
        clipsToBounds = true
        layer.cornerRadius = 4
        for (index, button) in buttons.enumerated() {
            button.titleLabel?.font = UIFont(name: "Menlo-Bold", size: 12)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.titleLabel?.minimumScaleFactor = 0.7
            button.addTarget(self, action: #selector(tapped), for: .touchUpInside)
            add(button, x: CGFloat(index) * 60, y: 0, width: 60, height: 36)
        }
        for (button, name) in zip(buttons, ["Shutter", "ISO", "Brightness", "White balance", "Focus"]) {
            button.accessibilityLabel = name
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// - Parameter isAdjusting: whether the ruler is open, for the selected value.
    /// - Returns: the text of the selected value.
    @discardableResult
    func show(_ controls: CameraControls, metered: Exposure, error: Float, isAdjusting: Bool) -> String {
        let manual = controls.manual
        let values = [
            ExposureMath.shutterLabel(manual.shutter ?? metered.seconds),
            "ISO\(Int((manual.iso ?? metered.iso).rounded()))",
            controls.mode == .manual ? ExposureControl.meter(error) : ExposureControl.biasLabel(controls.bias),
            manual.kelvin.map { "\(Int($0 / 50) * 50)K" } ?? "WB AUTO",
            manual.focus.map { String(format: "MF %.2f", $0) } ?? "AF"
        ]
        var chosen = ""
        for (index, button) in buttons.enumerated() {
            let isSelected = settings[index] == controls.selected
            if isSelected { chosen = values[index] }
            button.setTitle(values[index], for: .normal)
            button.setTitleColor(isSelected && isAdjusting ? Theme.lcd : Theme.ink, for: .normal)
            button.backgroundColor = isSelected && isAdjusting ? Theme.ink : .clear
            button.accessibilityValue = values[index]
        }
        return chosen
    }

    @objc private func tapped(_ button: UIButton) {
        if let index = buttons.firstIndex(of: button) { onTap(settings[index]) }
    }
}
