import FilmCamCore
import UIKit

/// A wooden drawer of film cartridges, each showing the scene in its film. Hold one to make it a favourite.
final class FilmDrawer: UIView {

    static let size = CGSize(width: 414, height: 534)

    var onSelect: (_ name: String) -> Void = { _ in }
    var onStrength: (Double) -> Void = { _ in }
    var onToggleFavorite: (_ name: String) -> Void = { _ in }

    private var selected = FilmLookParams.original.name
    private var looks: [FilmLookParams] = []
    private var favorites: Set<String> = []
    private var samples: [String: UIImage] = [:]
    private let list: UICollectionView
    private lazy var strength = Theme.slider(target: self, action: #selector(strengthChanged))

    init() {
        let layout = UICollectionViewFlowLayout()
        layout.itemSize = CGSize(width: 88, height: 128)
        layout.minimumLineSpacing = 12
        layout.minimumInteritemSpacing = 10
        layout.sectionInset = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        list = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: CGRect(origin: .zero, size: FilmDrawer.size))
        backgroundColor = Theme.wood
        list.backgroundColor = .clear
        list.dataSource = self
        list.delegate = self
        list.register(CanisterCell.self, forCellWithReuseIdentifier: "canister")
        list.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held)))
        add(list, x: 0, y: 0, width: FilmDrawer.size.width, height: FilmDrawer.size.height - 52)

        let bar = UIView()
        bar.backgroundColor = Theme.cream
        add(bar, x: 0, y: FilmDrawer.size.height - 52, width: FilmDrawer.size.width, height: 52)
        let label = UILabel()
        label.text = "Strength"
        label.font = Paper.text(13, bold: true)
        label.textColor = Theme.ink
        bar.add(label, x: 22, y: 8, width: 70, height: 36)
        bar.add(strength, x: 100, y: 10, width: 292, height: 32)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(settings: CameraSettings) {
        looks = settings.orderedLooks
        favorites = settings.favorites
        list.reloadData()
    }

    func select(_ name: String, strength value: Double) {
        selected = name
        strength.value = Float(value)
        strength.isEnabled = name != FilmLookParams.original.name
        list.reloadData()
        guard let index = looks.firstIndex(where: { $0.name == name }) else { return }
        list.layoutIfNeeded()
        list.scrollToItem(at: IndexPath(item: index, section: 0), at: .centeredVertically, animated: false)
    }

    /// Forgets the previews, before those of another picture arrive.
    func clearSamples() {
        samples = [:]
        list.reloadData()
    }

    /// Each preview is shown as soon as it is ready.
    func show(sample: UIImage, of name: String) {
        samples[name] = sample
        guard let index = looks.firstIndex(where: { $0.name == name }),
              let cell = list.cellForItem(at: IndexPath(item: index, section: 0)) as? CanisterCell else { return }
        configure(cell, at: index)
    }

    private func configure(_ cell: CanisterCell, at index: Int) {
        let look = looks[index]
        cell.show(look, sample: samples[look.name], isFavorite: favorites.contains(look.name),
                  isSelected: look.name == selected)
    }

    @objc private func strengthChanged() { onStrength(Double(strength.value)) }

    @objc private func held(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let index = list.indexPathForItem(at: gesture.location(in: list)),
              looks[index.item] != .original else { return }
        onToggleFavorite(looks[index.item].name)
    }
}

extension FilmDrawer: UICollectionViewDataSource, UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return looks.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "canister", for: indexPath)
        if let canister = cell as? CanisterCell { configure(canister, at: indexPath.item) }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        onSelect(looks[indexPath.item].name)
    }
}

private final class CanisterCell: UICollectionViewCell {

    private let paper = UIView()
    private let picture = UIImageView()
    private let name = UILabel()
    private let blurb = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        for y in [CGFloat(0), 110] {
            let cap = CAGradientLayer()
            cap.colors = [UIColor(white: 0.1, alpha: 1), UIColor(white: 0.42, alpha: 1),
                          UIColor(white: 0.05, alpha: 1)].map { $0.cgColor }
            cap.startPoint = CGPoint(x: 0, y: 0.5)
            cap.endPoint = CGPoint(x: 1, y: 0.5)
            cap.frame = CGRect(x: 0, y: y, width: 88, height: 18)
            cap.cornerRadius = 7
            contentView.layer.addSublayer(cap)
        }
        paper.backgroundColor = Theme.cream
        paper.layer.borderColor = Theme.accent.cgColor
        contentView.add(paper, x: 4, y: 14, width: 80, height: 100)
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.backgroundColor = UIColor(white: 0.55, alpha: 1)
        paper.add(picture, x: 4, y: 4, width: 72, height: 64)
        name.font = Paper.text(11, bold: true)
        name.textColor = Theme.ink
        name.textAlignment = .center
        name.adjustsFontSizeToFitWidth = true
        paper.add(name, x: 2, y: 71, width: 76, height: 15)
        blurb.font = Paper.text(9)
        blurb.adjustsFontSizeToFitWidth = true
        blurb.textColor = Theme.ink.withAlphaComponent(0.7)
        blurb.textAlignment = .center
        paper.add(blurb, x: 2, y: 86, width: 76, height: 12)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ look: FilmLookParams, sample: UIImage?, isFavorite: Bool, isSelected: Bool) {
        name.text = isFavorite ? "★ " + look.name : look.name
        blurb.text = look.blurb
        picture.image = sample
        paper.layer.borderWidth = isSelected ? 3 : 0
        accessibilityLabel = look.name
        accessibilityValue = sample == nil ? "empty" : "with preview"
        accessibilityTraits = isSelected ? [.button, .selected] : .button
    }
}
