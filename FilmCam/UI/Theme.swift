import UIKit

enum Theme {
    static let accent = UIColor(red: 1, green: 0.7, blue: 0.2, alpha: 1)
    static let panel = UIColor(white: 0, alpha: 0.55)

    static func font(_ size: CGFloat) -> UIFont {
        return .monospacedDigitSystemFont(ofSize: size, weight: .semibold)
    }

    /// A text button, like the engraving on a camera. (SF Symbols need iOS 13.)
    static func button(_ title: String, target: Any, action: Selector) -> UIButton {
        let button = UIButton(type: .custom)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.setTitleColor(accent, for: .selected)
        button.setTitleColor(UIColor(white: 1, alpha: 0.3), for: .disabled)
        button.titleLabel?.font = font(13)
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.7
        button.addTarget(target, action: action, for: .touchUpInside)
        return button
    }

    static func slider(target: Any, action: Selector) -> UISlider {
        let slider = UISlider()
        slider.minimumTrackTintColor = accent
        slider.addTarget(target, action: action, for: .valueChanged)
        return slider
    }

    static func label(_ size: CGFloat, color: UIColor = .white) -> UILabel {
        let label = UILabel()
        label.font = font(size)
        label.textColor = color
        label.textAlignment = .center
        return label
    }
}

extension UIView {
    /// Adds `child` and pins it with the given constraints.
    func add(_ child: UIView, _ constraints: [NSLayoutConstraint]) {
        child.translatesAutoresizingMaskIntoConstraints = false
        addSubview(child)
        NSLayoutConstraint.activate(constraints)
    }
}
