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

/// AUTO, S, ISO and M. A tap turns it a quarter.
final class ModeDial: UIControl {

    private static let names = ["Automatic", "Shutter", "ISO", "Manual"]

    private let disc = UIImageView(image: UIImage(named: "disc"))

    init() {
        super.init(frame: .zero)
        add(disc, x: 6, y: 6, width: 64, height: 64)
        add(UIImageView(image: UIImage(named: "cap")), x: 25, y: 25, width: 26, height: 26)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = "Mode dial"
        show(.auto)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ mode: CameraControls.Mode) {
        accessibilityValue = ModeDial.names[mode.rawValue]
        let turn = CGAffineTransform(rotationAngle: -.pi / 2 * CGFloat(mode.rawValue))
        guard disc.transform != turn else { return }
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0,
                       options: .allowUserInteraction, animations: { self.disc.transform = turn })
    }
}

/// The ridged wheel. Reports how far it was turned, as a fraction of a setting's range.
final class ControlWheel: UIControl {

    var onTurn: (Double) -> Void = { _ in }

    /// Finger travel, in points, for a whole range.
    private static let travel = 420.0
    /// The artwork repeats after 7 points.
    private static let ridge: CGFloat = 7

    private let ridges = UIView()
    private var turned: CGFloat = 0

    init() {
        super.init(frame: .zero)
        let strip = UIView()
        strip.clipsToBounds = true
        strip.layer.cornerRadius = 4
        strip.isUserInteractionEnabled = false
        ridges.backgroundColor = UIImage(named: "ridges").map(UIColor.init(patternImage:))
        strip.add(ridges, x: -ControlWheel.ridge, y: 0, width: 286 + 2 * ControlWheel.ridge, height: 18)
        add(strip, x: 0, y: 0, width: 286, height: 18)
        add(UIImageView(image: UIImage(named: "wheel")), x: 0, y: 0, width: 286, height: 18)
        isAccessibilityElement = true
        accessibilityTraits = .adjustable
        accessibilityLabel = "Control wheel"
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// The wheel is thin; its touch area is not.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        return bounds.insetBy(dx: 0, dy: -13).contains(point)
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        let distance = touch.location(in: self).x - touch.previousLocation(in: self).x
        turned = (turned + distance).truncatingRemainder(dividingBy: ControlWheel.ridge)
        ridges.transform = CGAffineTransform(translationX: turned, y: 0)
        onTurn(Double(distance) / ControlWheel.travel)
        return true
    }

    override func accessibilityIncrement() { onTurn(0.05) }
    override func accessibilityDecrement() { onTurn(-0.05) }
}

/// The display on the top plate. Tap a value to hand it to the wheel.
final class StatusDisplay: UIView {

    var onTap: (CameraControls.Setting) -> Void = { _ in }

    private let settings: [CameraControls.Setting] = [.shutter, .iso, .brightness, .whiteBalance, .focus]
    private lazy var buttons = settings.map { _ in UIButton(type: .custom) }
    private let options = UILabel()

    init() {
        super.init(frame: .zero)
        clipsToBounds = true
        layer.cornerRadius = 4
        for (index, button) in buttons.enumerated() {
            button.titleLabel?.font = UIFont(name: "Menlo-Bold", size: index == 0 ? 15 : 11)
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.titleLabel?.minimumScaleFactor = 0.7
            button.addTarget(self, action: #selector(tapped), for: .touchUpInside)
            place(button, at: index)
        }
        for (button, name) in zip(buttons, ["Shutter", "ISO", "Brightness", "White balance", "Focus"]) {
            button.accessibilityLabel = name
        }
        options.font = UIFont(name: "Menlo-Bold", size: 9)
        options.textColor = Theme.ink
        options.textAlignment = .center
        options.adjustsFontSizeToFitWidth = true
        place(options, at: 5)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Three columns, two rows.
    private func place(_ view: UIView, at index: Int) {
        let isTop = index < 3
        add(view, x: CGFloat(index % 3) * 212 / 3, y: isTop ? 0 : 26, width: 212 / 3, height: isTop ? 26 : 22)
    }

    func show(_ controls: CameraControls, metered: Exposure, error: Float, options text: String) {
        let manual = controls.manual
        let values = [
            ExposureMath.shutterLabel(manual.shutter ?? metered.seconds),
            "ISO\(Int((manual.iso ?? metered.iso).rounded()))",
            ExposureControl.meter(controls.mode == .manual ? error : controls.bias),
            manual.kelvin.map { "\(Int($0 / 50) * 50)K" } ?? "WB AUTO",
            manual.focus.map { String(format: "MF %.2f", $0) } ?? "AF"
        ]
        for (index, button) in buttons.enumerated() {
            let isSelected = settings[index] == controls.selected
            button.setTitle(values[index], for: .normal)
            button.setTitleColor(isSelected ? Theme.lcd : Theme.ink, for: .normal)
            button.backgroundColor = isSelected ? Theme.ink : .clear
            button.accessibilityValue = values[index]
        }
        options.text = text
    }

    @objc private func tapped(_ button: UIButton) {
        if let index = buttons.firstIndex(of: button) { onTap(settings[index]) }
    }
}
