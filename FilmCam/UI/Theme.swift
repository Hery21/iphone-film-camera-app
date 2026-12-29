import UIKit

/// The instant camera: black leatherette above, cream plastic below, red buttons.
enum Theme {
    static let cream = UIColor(red: 0.937, green: 0.910, blue: 0.851, alpha: 1)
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
        button.backgroundColor = dark ? ink : UIColor(red: 0.98, green: 0.96, blue: 0.91, alpha: 1)
        button.layer.cornerRadius = 14
        button.layer.shadowOpacity = 0.3
        button.layer.shadowRadius = 2
        button.layer.shadowOffset = CGSize(width: 0, height: 2)
        return button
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
