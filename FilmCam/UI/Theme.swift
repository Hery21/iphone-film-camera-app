import UIKit

/// The instant camera: black leatherette above, cream plastic below, red buttons.
enum Theme {
    static let cream = UIColor(red: 0.937, green: 0.910, blue: 0.851, alpha: 1)
    static let plastic = UIColor(red: 0.98, green: 0.96, blue: 0.91, alpha: 1)
    static let ink = UIColor(red: 0.11, green: 0.10, blue: 0.09, alpha: 1)
    static let accent = UIColor(red: 0.85, green: 0.17, blue: 0.13, alpha: 1)
    /// FilmCam's three stripes.
    static let stripes = [UIColor(red: 0.85, green: 0.25, blue: 0.18, alpha: 1),
                          UIColor(red: 0.91, green: 0.65, blue: 0.18, alpha: 1),
                          UIColor(red: 0.14, green: 0.50, blue: 0.54, alpha: 1)]

    static var leather: UIColor { return pattern("leather", or: ink) }
    static var wood: UIColor { return pattern("wood", or: .brown) }

    private static func pattern(_ name: String, or fallback: UIColor) -> UIColor {
        return UIImage(named: name).map(UIColor.init(patternImage:)) ?? fallback
    }

    static func button(_ title: String, size: CGFloat = 16, color: UIColor = ink,
                       target: Any, action: Selector) -> UIButton {
        let button = UIButton(type: .custom)
        button.setTitle(title, for: .normal)
        button.setTitleColor(color, for: .normal)
        button.setTitleColor(color.withAlphaComponent(0.35), for: .disabled)
        button.titleLabel?.font = Paper.text(size, bold: true)
        button.addTarget(target, action: action, for: .touchUpInside)
        return button
    }

    /// A raised plastic key: black with white lettering, or light with dark lettering.
    static func key(_ title: String, dark: Bool, size: CGFloat = 16, target: Any, action: Selector) -> UIButton {
        let button = self.button(title, size: size, color: dark ? .white : ink, target: target, action: action)
        button.layer.cornerRadius = 14
        button.layer.shadowRadius = 2
        button.layer.shadowOffset = CGSize(width: 0, height: 2)
        style(button, dark: dark, glass: false)
        return button
    }

    /// What controls are made of in full view: the picture shows through. Plain, as a blur of every frame is too much
    /// for the 5s.
    static let glass = UIColor(white: 0, alpha: 0.45)
    /// On glass, for what is switched on or chosen.
    static let glow = stripes[1]

    /// Makes a key of plastic, or of glass for full view.
    static func style(_ key: UIButton, dark: Bool, glass isGlass: Bool, isOn: Bool = false) {
        key.backgroundColor = isGlass ? glass : dark ? ink : plastic
        key.layer.shadowOpacity = isGlass ? 0 : 0.3
        let color = isGlass ? (isOn ? glow : .white) : (isOn ? accent : dark ? .white : ink)
        key.setTitleColor(color, for: .normal)
    }

    /// White on the picture, readable on any background.
    static func label(_ size: CGFloat) -> UILabel {
        let label = UILabel()
        label.font = Paper.text(size, bold: true)
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.layer.shadowOpacity = 0.8
        label.layer.shadowOffset = .zero
        return label
    }

    static func slider(target: Any, action: Selector) -> UISlider {
        let slider = UISlider()
        slider.minimumTrackTintColor = ink
        slider.maximumTrackTintColor = ink.withAlphaComponent(0.25)
        slider.accessibilityLabel = "Look strength"
        slider.addTarget(target, action: action, for: .valueChanged)
        return slider
    }
}

extension UIView {
    func add(_ child: UIView, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        child.frame = CGRect(x: x, y: y, width: width, height: height)
        addSubview(child)
    }
}
