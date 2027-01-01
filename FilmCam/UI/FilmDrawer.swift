import FilmCamCore
import UIKit

/// A wooden drawer of film cartridges, each showing the scene in its film. Hold one to make it a favourite.
final class FilmDrawer: UIView {

    static let size = CGSize(width: 414, height: 592)

    var onSelect: (_ name: String) -> Void = { _ in }
    var onStrength: (Double) -> Void = { _ in }
    var onToggleFavorite: (_ name: String) -> Void = { _ in }
    var isGlass = false {
        didSet {
            backgroundColor = isGlass ? Theme.glass : Theme.wood
            bar.backgroundColor = isGlass ? .clear : Theme.cream
            strengthLabel.textColor = isGlass ? .white : Theme.ink
            strength.minimumTrackTintColor = strengthLabel.textColor
            strength.maximumTrackTintColor = strengthLabel.textColor.withAlphaComponent(0.25)
        }
    }

    private var selected = FilmLookParams.original.name
    private var looks: [FilmLookParams] = []
    private var favorites: Set<String> = []
    private var samples: [String: UIImage] = [:]
    private let list: UICollectionView
    private let bar = UIView()
    private let strengthLabel = UILabel()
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

        bar.backgroundColor = Theme.cream
        add(bar, x: 0, y: FilmDrawer.size.height - 52, width: FilmDrawer.size.width, height: 52)
        strengthLabel.text = "Strength"
        strengthLabel.font = Paper.text(13, bold: true)
        strengthLabel.textColor = Theme.ink
        bar.add(strengthLabel, x: 22, y: 8, width: 70, height: 36)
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
    private let art = FilmArtView()
    private let speed = UILabel()
    private let kind = UILabel()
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
        paper.layer.borderColor = UIColor.white.cgColor
        paper.clipsToBounds = true
        contentView.add(paper, x: 4, y: 14, width: 80, height: 100)
        paper.add(art, x: 0, y: 0, width: 80, height: 30)
        speed.font = UIFont(name: "AvenirNextCondensed-Heavy", size: 19) ?? .boldSystemFont(ofSize: 19)
        paper.add(speed, x: 5, y: 1, width: 44, height: 20)
        kind.font = Paper.text(7, bold: true)
        paper.add(kind, x: 5, y: 19, width: 48, height: 10)
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.backgroundColor = UIColor(white: 0.55, alpha: 1)
        paper.add(picture, x: 4, y: 30, width: 72, height: 42)
        name.font = Paper.text(11, bold: true)
        name.textAlignment = .center
        name.adjustsFontSizeToFitWidth = true
        paper.add(name, x: 2, y: 73, width: 76, height: 15)
        blurb.font = Paper.text(9)
        blurb.textAlignment = .center
        blurb.adjustsFontSizeToFitWidth = true
        paper.add(blurb, x: 2, y: 87, width: 76, height: 12)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ look: FilmLookParams, sample: UIImage?, isFavorite: Bool, isSelected: Bool) {
        let label = look.label
        let ink = UIColor(rgb: label.ink)
        paper.backgroundColor = UIColor(rgb: label.base)
        art.label = label
        speed.text = label.speed
        kind.text = label.kind
        for text in [speed, kind, name, blurb] { text.textColor = ink }
        name.text = isFavorite ? "★ " + look.name : look.name
        blurb.text = look.blurb
        picture.image = sample
        paper.layer.borderWidth = isSelected ? 3 : 0
        transform = isSelected ? CGAffineTransform(scaleX: 1.06, y: 1.06) : .identity
        accessibilityLabel = look.name
        accessibilityValue = sample == nil ? "empty" : "with preview"
        accessibilityTraits = isSelected ? [.button, .selected] : .button
    }
}
