import FilmCamCore
import UIKit

/// A row of looks with samples, and a strength slider. Hold a look to make it a favourite.
final class LookPicker: UIView {

    var onChange: (_ name: String, _ strength: Double) -> Void = { _, _ in }
    var onToggleFavorite: (_ name: String) -> Void = { _ in }

    private(set) var selected = FilmLookParams.original.name
    private var looks: [FilmLookParams] = []
    private var favorites: Set<String> = []
    private var samples: [String: UIImage] = [:]

    private let list: UICollectionView
    private lazy var slider = Theme.slider(target: self, action: #selector(strengthChanged))

    init() {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 64, height: 84)
        layout.minimumLineSpacing = 8
        layout.sectionInset = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        list = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: .zero)
        backgroundColor = Theme.panel

        list.backgroundColor = .clear
        list.showsHorizontalScrollIndicator = false
        list.dataSource = self
        list.delegate = self
        list.register(LookCell.self, forCellWithReuseIdentifier: "look")
        list.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held)))
        slider.accessibilityLabel = "Look strength"

        add(list, [
            list.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            list.leadingAnchor.constraint(equalTo: leadingAnchor),
            list.trailingAnchor.constraint(equalTo: trailingAnchor),
            list.heightAnchor.constraint(equalToConstant: 84)
        ])
        add(slider, [
            slider.topAnchor.constraint(equalTo: list.bottomAnchor, constant: 4),
            slider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            slider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),
            slider.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4)
        ])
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

    func show(samples: [String: UIImage]) {
        self.samples = samples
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
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "look", for: indexPath)
        let name = looks[indexPath.item].name
        (cell as? LookCell)?.show(name: name, sample: samples[name], isFavorite: favorites.contains(name),
                                  isSelected: name == selected)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        // A newly chosen look starts at full strength.
        select(looks[indexPath.item].name, strength: 1)
        onChange(selected, 1)
    }
}

private final class LookCell: UICollectionViewCell {

    private let picture = UIImageView()
    private let name = Theme.label(10)

    override init(frame: CGRect) {
        super.init(frame: frame)
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.backgroundColor = .darkGray
        picture.layer.borderColor = Theme.accent.cgColor
        name.numberOfLines = 1
        name.adjustsFontSizeToFitWidth = true
        name.minimumScaleFactor = 0.7
        contentView.add(picture, [
            picture.topAnchor.constraint(equalTo: contentView.topAnchor),
            picture.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            picture.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            picture.heightAnchor.constraint(equalTo: picture.widthAnchor)
        ])
        contentView.add(name, [
            name.topAnchor.constraint(equalTo: picture.bottomAnchor, constant: 2),
            name.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            name.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            name.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(name: String, sample: UIImage?, isFavorite: Bool, isSelected: Bool) {
        self.name.text = isFavorite ? "★ " + name : name
        self.name.textColor = isSelected ? Theme.accent : .white
        picture.image = sample
        picture.layer.borderWidth = isSelected ? 2 : 0
        accessibilityLabel = name
        accessibilityTraits = isSelected ? [.button, .selected] : .button
    }
}
