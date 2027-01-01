import FilmCamCore
import UIKit

/// The film in use, between arrows: a cartridge lying on its side. A tap on it opens the drawer of films.
final class FilmBar: UIView {

    static let size = CGSize(width: 250, height: 36)

    var onStep: (Int) -> Void = { _ in }
    var onOpen: () -> Void = {}
    var isGlass = false {
        didSet {
            backgroundColor = isGlass ? Theme.glass : Theme.ink
            cartridge.alpha = isGlass ? 0.8 : 1
        }
    }

    private let art = FilmArtView()
    private let name = UILabel()
    private let speed = UILabel()
    private let cartridge = UIControl()

    init() {
        super.init(frame: CGRect(origin: .zero, size: FilmBar.size))
        backgroundColor = Theme.ink
        layer.cornerRadius = 10
        let previous = Theme.button("‹", size: 24, color: .white, target: self, action: #selector(previousTapped))
        previous.accessibilityLabel = "Previous film"
        add(previous, x: 0, y: 0, width: 44, height: 36)
        let next = Theme.button("›", size: 24, color: .white, target: self, action: #selector(nextTapped))
        next.accessibilityLabel = "Next film"
        add(next, x: 206, y: 0, width: 44, height: 36)

        // The label, between two metal ends.
        for x in [CGFloat(0), 154] {
            let end = CAGradientLayer()
            end.colors = [UIColor(white: 0.55, alpha: 1), UIColor(white: 0.15, alpha: 1),
                          UIColor(white: 0.35, alpha: 1)].map { $0.cgColor }
            end.frame = CGRect(x: x, y: 2, width: 8, height: 28)
            end.cornerRadius = 3
            cartridge.layer.addSublayer(end)
        }
        art.layer.cornerRadius = 2
        cartridge.add(art, x: 8, y: 4, width: 146, height: 24)
        // Name on the left, then the pattern, then the speed on the plain colour.
        art.patternStart = 0.83
        art.plainEnd = 34
        name.font = Paper.text(13, bold: true)
        name.adjustsFontSizeToFitWidth = true
        cartridge.add(name, x: 14, y: 6, width: 86, height: 20)
        speed.font = UIFont(name: "AvenirNextCondensed-Heavy", size: 17) ?? .boldSystemFont(ofSize: 17)
        speed.textAlignment = .right
        cartridge.add(speed, x: 118, y: 6, width: 32, height: 20)
        cartridge.addTarget(self, action: #selector(openTapped), for: .touchUpInside)
        cartridge.isAccessibilityElement = true
        cartridge.accessibilityTraits = .button
        cartridge.accessibilityLabel = "Film"
        add(cartridge, x: 44, y: 2, width: 162, height: 32)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ film: String) {
        let label = FilmLookParams.named(film).label
        art.label = label
        name.text = film
        speed.text = label.speed
        name.textColor = UIColor(rgb: label.ink)
        speed.textColor = UIColor(rgb: label.ink)
        cartridge.accessibilityValue = film
    }

    @objc private func previousTapped() { onStep(-1) }
    @objc private func nextTapped() { onStep(1) }
    @objc private func openTapped() { onOpen() }
}

/// AUTO apart, then S, ISO and M on one switch, and a key that opens the manual controls.
final class ModeSwitch: UIView {

    static let size = CGSize(width: 370, height: 42)

    var onSelect: (CameraControls.Mode) -> Void = { _ in }
    var onAdjust: () -> Void = {}
    var isGlass = false {
        didSet {
            track.backgroundColor = isGlass ? Theme.glass : ModeSwitch.grey
            Theme.style(adjust, dark: false, glass: isGlass)
        }
    }

    private static let grey = UIColor(white: 0.3, alpha: 1)
    private let track = UIView()
    private static let names = ["AUTO mode", "Shutter mode", "ISO mode", "Manual mode"]

    private lazy var modes = ["AUTO", "S", "ISO", "M"].map {
        Theme.button($0, size: 16, color: .white, target: self, action: #selector(modeTapped))
    }
    private lazy var adjust = Theme.key("", dark: false, size: 18, target: self, action: #selector(adjustTapped))

    init() {
        super.init(frame: CGRect(origin: .zero, size: ModeSwitch.size))
        track.backgroundColor = ModeSwitch.grey
        track.layer.cornerRadius = 16
        add(track, x: 92, y: 0, width: 222, height: 42)
        let frames = [(0, 84), (92, 74), (166, 74), (240, 74)]
        for (index, button) in modes.enumerated() {
            button.accessibilityLabel = ModeSwitch.names[index]
            button.layer.cornerRadius = 16
            add(button, x: CGFloat(frames[index].0), y: 0, width: CGFloat(frames[index].1), height: 42)
        }
        add(adjust, x: 322, y: 0, width: 48, height: 42)
        show(.auto, isAdjusting: false)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ mode: CameraControls.Mode, isAdjusting: Bool) {
        for (index, button) in modes.enumerated() {
            let isSelected = index == mode.rawValue
            // AUTO stands apart from the others' track.
            let resting = index > 0 ? UIColor.clear : isGlass ? Theme.glass : ModeSwitch.grey
            button.backgroundColor = !isSelected ? resting : isGlass ? UIColor(white: 1, alpha: 0.85) : Theme.ink
            button.isSelected = isSelected
            button.setTitleColor(isGlass ? Theme.ink : .white, for: .selected)
        }
        adjust.setTitle(isAdjusting ? "✓" : "☰", for: .normal)
        adjust.accessibilityLabel = isAdjusting ? "Done" : "Adjust"
    }

    @objc private func modeTapped(_ button: UIButton) {
        if let mode = modes.firstIndex(of: button).flatMap(CameraControls.Mode.init(rawValue:)) { onSelect(mode) }
    }

    @objc private func adjustTapped() { onAdjust() }
}
