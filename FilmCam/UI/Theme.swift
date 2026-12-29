import UIKit

/// The darkroom: ink on warm paper, one red for what is chosen. The manual uses the same, see `Paper`.
enum Theme {
    static let paper = Paper.sheet
    static let ink = Paper.ink
    static let accent = UIColor(red: 0.89, green: 0.34, blue: 0.18, alpha: 1)

    static func button(_ title: String, size: CGFloat = 16, target: Any, action: Selector) -> UIButton {
        let button = UIButton(type: .custom)
        button.setTitle(title, for: .normal)
        button.setTitleColor(ink, for: .normal)
        button.setTitleColor(accent, for: .selected)
        button.setTitleColor(ink.withAlphaComponent(0.3), for: .disabled)
        button.titleLabel?.font = Paper.text(size, bold: true)
        button.addTarget(target, action: action, for: .touchUpInside)
        return button
    }

    /// A button with a thin outline, round at the ends.
    static func pill(_ title: String, size: CGFloat = 15, target: Any, action: Selector) -> UIButton {
        let button = self.button(title, size: size, target: target, action: action)
        button.backgroundColor = paper
        button.layer.borderColor = ink.cgColor
        button.layer.borderWidth = 1.5
        button.layer.cornerRadius = 20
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
        slider.minimumTrackTintColor = accent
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
