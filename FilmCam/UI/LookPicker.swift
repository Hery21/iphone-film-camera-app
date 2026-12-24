import FilmCamCore
import UIKit

/// The film drawer: a canister for each look, and a strength slider. Hold a canister to make it a favourite.
final class LookPicker: UIView {

    static let height: CGFloat = 116

    var onChange: (_ name: String, _ strength: Double) -> Void = { _, _ in }
    var onToggleFavorite: (_ name: String) -> Void = { _ in }

    private var selected = FilmLookParams.original.name
    private var looks: [FilmLookParams] = []
    private var favorites: Set<String> = []

    private let list: UICollectionView
    private let slider = UISlider()

    /// - Parameter button: what stands to the right of the slider.
    init(button: UIButton) {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 43, height: 53)
        layout.minimumLineSpacing = 7
        layout.sectionInset = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        list = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: .zero)
        layer.contents = UIImage(named: "door")?.cgImage

        list.backgroundColor = .clear
        list.showsHorizontalScrollIndicator = false
        list.dataSource = self
        list.delegate = self
        list.register(CanisterCell.self, forCellWithReuseIdentifier: "canister")
        list.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held)))
        add(list, x: 0, y: 8, width: 320, height: 57)

        let label = Theme.label(11)
        label.text = "STRENGTH"
        add(label, x: 12, y: 70, width: 56, height: 40)
        slider.minimumTrackTintColor = Theme.accent
        slider.maximumTrackTintColor = .black
        slider.setThumbImage(UIImage(named: "fader"), for: .normal)
        slider.accessibilityLabel = "Look strength"
        slider.addTarget(self, action: #selector(strengthChanged), for: .valueChanged)
        add(slider, x: 76, y: 70, width: 160, height: 40)
        add(button, x: 242, y: 68, width: 72, height: 44)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(settings: CameraSettings) {
        looks = settings.orderedLooks
        favorites = settings.favorites
        list.reloadData()
    }

    func select(_ name: String, strength: Double) {
        selected = name
        slider.value = Float(strength)
        slider.isEnabled = name != FilmLookParams.original.name
        list.reloadData()
    }

    @objc private func strengthChanged() { onChange(selected, Double(slider.value)) }

    @objc private func held(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let index = list.indexPathForItem(at: gesture.location(in: list)),
              looks[index.item] != .original else { return }
        onToggleFavorite(looks[index.item].name)
    }
}

extension LookPicker: UICollectionViewDataSource, UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return looks.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "canister", for: indexPath)
        let name = looks[indexPath.item].name
        (cell as? CanisterCell)?.show(name: name, isFavorite: favorites.contains(name), isSelected: name == selected)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        // A newly chosen look starts at full strength.
        select(looks[indexPath.item].name, strength: 1)
        onChange(selected, 1)
    }
}

private final class CanisterCell: UICollectionViewCell {

    private let canister = UIImageView()
    private let star = Theme.label(11)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundView = UIImageView(image: UIImage(named: "slot"))
        contentView.add(canister, x: 5, y: 5, width: 33, height: 43)
        star.text = "★"
        star.textColor = Theme.accent
        contentView.add(star, x: 28, y: 1, width: 14, height: 14)
        layer.cornerRadius = 5
        layer.borderColor = Theme.accent.cgColor
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(name: String, isFavorite: Bool, isSelected: Bool) {
        canister.image = UIImage(named: name)
        star.isHidden = !isFavorite
        layer.borderWidth = isSelected ? 2 : 0
        accessibilityLabel = name
        accessibilityTraits = isSelected ? [.button, .selected] : .button
    }
}
