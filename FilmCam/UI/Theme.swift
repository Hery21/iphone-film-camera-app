import UIKit

enum Theme {
    static let accent = UIColor(red: 1, green: 0.62, blue: 0.18, alpha: 1)
    static let ink = UIColor(red: 0.1, green: 0.13, blue: 0.08, alpha: 1)
    static let lcd = UIColor(red: 0.76, green: 0.8, blue: 0.68, alpha: 1)

    /// The lettering on the camera.
    static func engraved(_ size: CGFloat) -> UIFont {
        return UIFont(name: "AvenirNextCondensed-DemiBold", size: size) ?? .boldSystemFont(ofSize: size)
    }

    static func button(_ title: String, size: CGFloat = 12, target: Any, action: Selector) -> UIButton {
        let button = UIButton(type: .custom)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.setTitleColor(accent, for: .selected)
        button.setTitleColor(UIColor(white: 1, alpha: 0.3), for: .disabled)
        button.titleLabel?.font = engraved(size)
        button.addTarget(target, action: action, for: .touchUpInside)
        return button
    }

    /// White on the picture, readable on any background.
    static func label(_ size: CGFloat) -> UILabel {
        let label = UILabel()
        label.font = engraved(size)
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.layer.shadowOpacity = 0.8
        label.layer.shadowOffset = .zero
        return label
    }
}

extension UIView {
    func add(_ child: UIView, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        child.frame = CGRect(x: x, y: y, width: width, height: height)
        addSubview(child)
    }
}
