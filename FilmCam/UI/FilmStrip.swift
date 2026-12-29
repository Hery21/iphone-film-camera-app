import FilmCamCore
import UIKit

/// The films as frames of one strip, each showing the scene in that look. Hold one to make it a favourite.
final class FilmStrip: UIView {

    static let height: CGFloat = 126

    var onSelect: (_ name: String) -> Void = { _ in }
    var onToggleFavorite: (_ name: String) -> Void = { _ in }

    private var selected = FilmLookParams.original.name
    private var looks: [FilmLookParams] = []
    private var favorites: Set<String> = []
    private var samples: [String: UIImage] = [:]
    private let list: UICollectionView

    init() {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 84, height: FilmStrip.height)
        layout.minimumLineSpacing = 6
        layout.sectionInset = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
        list = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: .zero)

        let film = CALayer()
        film.backgroundColor = UIColor(red: 0.11, green: 0.09, blue: 0.08, alpha: 1).cgColor
        film.frame = CGRect(x: 0, y: 0, width: PaperView.size.width, height: 108)
        layer.addSublayer(film)
        let holes = UIBezierPath()
        for x in stride(from: CGFloat(6), to: PaperView.size.width, by: 20) {
            for y in [CGFloat(1), 101] {
                holes.append(UIBezierPath(roundedRect: CGRect(x: x, y: y, width: 9, height: 6), cornerRadius: 1.5))
            }
        }
        let perforation = CAShapeLayer()
        perforation.path = holes.cgPath
        perforation.fillColor = Theme.paper.cgColor
        layer.addSublayer(perforation)

        list.backgroundColor = .clear
        list.showsHorizontalScrollIndicator = false
        list.dataSource = self
        list.delegate = self
        list.register(FrameCell.self, forCellWithReuseIdentifier: "frame")
        list.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held)))
        add(list, x: 0, y: 0, width: PaperView.size.width, height: FilmStrip.height)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(settings: CameraSettings) {
        looks = settings.orderedLooks
        favorites = settings.favorites
        list.reloadData()
    }

    func select(_ name: String) {
        selected = name
        list.reloadData()
        guard let index = looks.firstIndex(where: { $0.name == name }) else { return }
        list.layoutIfNeeded()
        list.scrollToItem(at: IndexPath(item: index, section: 0), at: .centeredHorizontally, animated: false)
    }

    func show(samples: [String: UIImage]) {
        self.samples = samples
        list.reloadData()
    }

    @objc private func held(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let index = list.indexPathForItem(at: gesture.location(in: list)),
              looks[index.item] != .original else { return }
        onToggleFavorite(looks[index.item].name)
    }
}

extension FilmStrip: UICollectionViewDataSource, UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return looks.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "frame", for: indexPath)
        let name = looks[indexPath.item].name
        (cell as? FrameCell)?.show(name: name, sample: samples[name], isFavorite: favorites.contains(name),
                                   isSelected: name == selected)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        onSelect(looks[indexPath.item].name)
    }
}

private final class FrameCell: UICollectionViewCell {

    private let picture = UIImageView()
    private let name = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.backgroundColor = UIColor(white: 0.3, alpha: 1)
        picture.layer.borderColor = Theme.accent.cgColor
        contentView.add(picture, x: 0, y: 9, width: 84, height: 90)
        name.textAlignment = .center
        name.adjustsFontSizeToFitWidth = true
        name.minimumScaleFactor = 0.7
        contentView.add(name, x: 0, y: 110, width: 84, height: 15)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(name: String, sample: UIImage?, isFavorite: Bool, isSelected: Bool) {
        self.name.text = isFavorite ? "★ " + name : name
        self.name.font = Paper.text(11, bold: isSelected)
        self.name.textColor = isSelected ? Theme.accent : Theme.ink
        picture.image = sample
        picture.layer.borderWidth = isSelected ? 3 : 0
        accessibilityLabel = name
        accessibilityValue = sample == nil ? "empty" : "with preview"
        accessibilityTraits = isSelected ? [.button, .selected] : .button
    }
}
