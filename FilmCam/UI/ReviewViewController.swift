import FilmCamCore
import UIKit

/// My photos: the kept photos as instant prints, newest first. Swipe between them; give one another film and save
/// a copy.
final class ReviewViewController: UIViewController {

    private let darkroom: Darkroom
    private var settings: CameraSettings
    private var photos: [StoredPhoto] = []
    private var index = 0
    /// Only one proof is made at a time; a change meanwhile asks for another one after it.
    private var isProofing = false
    private var needsProof = false

    private let sheet = PaperView()
    private let print = InstantPrint()
    private let caption = UILabel()
    private let filmBar = FilmBar()
    private let drawer = FilmDrawer()
    private lazy var strength = Theme.slider(target: self, action: #selector(strengthChanged))
    private lazy var closeButton = Theme.button("✕", size: 20, color: .white, target: self,
                                                action: #selector(closeTapped))
    private lazy var deleteButton = Theme.key("Delete", dark: true, target: self, action: #selector(deleteTapped))
    private lazy var saveButton = Theme.key("Save copy", dark: true, target: self, action: #selector(saveTapped))

    override var prefersStatusBarHidden: Bool { return true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { return .portrait }

    init(darkroom: Darkroom, settings: CameraSettings) {
        self.darkroom = darkroom
        self.settings = settings
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.ink
        layOut()
        drawer.show(settings: settings)
        filmBar.onStep = { [weak self] step in self?.stepFilm(step) }
        filmBar.onOpen = { [weak self] in
            guard let drawer = self?.drawer else { return }
            drawer.isHidden.toggle()
        }
        drawer.onSelect = { [weak self] name in
            self?.change(film: name, strength: 1)
            self?.drawer.isHidden = true
        }
        drawer.onStrength = { [weak self] value in
            guard let self = self, self.photos.indices.contains(self.index) else { return }
            self.change(film: self.photos[self.index].edit.lookName, strength: value)
        }
        for direction in [UISwipeGestureRecognizer.Direction.left, .right] {
            let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swiped))
            swipe.direction = direction
            print.addGestureRecognizer(swipe)
        }
        reload()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        sheet.fit(in: view.safeAreaLayoutGuide.layoutFrame)
    }

    private func reload() {
        darkroom.photos { [weak self] photos in
            guard let self = self else { return }
            self.photos = photos
            guard !photos.isEmpty else { return self.closeTapped() }
            self.show(min(self.index, photos.count - 1))
        }
    }

    private func show(_ index: Int) {
        guard photos.indices.contains(index) else { return }
        self.index = index
        caption.text = "\(index + 1) / \(photos.count)"
        showEdit()
        // The drawer shows this photo in every film.
        drawer.clearSamples()
        darkroom.original(of: photos[index]) { [weak self] image in
            guard let self = self, let image = image, self.index == index else { return }
            self.darkroom.samples(of: image) { [weak self] name, sample in
                if self?.index == index { self?.drawer.show(sample: sample, of: name) }
            }
        }
        updateProof()
    }

    private func stepFilm(_ step: Int) {
        guard photos.indices.contains(index) else { return }
        let looks = settings.orderedLooks
        let current = looks.firstIndex { $0.name == photos[index].edit.look.name } ?? 0
        change(film: looks[(current + step + looks.count) % looks.count].name, strength: 1)
    }

    private func change(film: String, strength: Double) {
        guard photos.indices.contains(index) else { return }
        photos[index].edit.lookName = film
        photos[index].edit.strength = strength
        showEdit()
        updateProof()
    }

    private func showEdit() {
        let edit = photos[index].edit
        filmBar.show(edit.look.name)
        drawer.select(edit.look.name, strength: edit.strength)
        print.name = edit.look.name
        strength.value = Float(edit.strength)
        strength.isEnabled = edit.look != .original
    }

    private func updateProof() {
        guard !isProofing else { return needsProof = true }
        isProofing = true
        needsProof = false
        darkroom.proof(of: photos[index], longSide: 800) { [weak self] image in
            guard let self = self else { return }
            self.print.photo.image = image
            if let size = image?.size {
                self.print.fit(shape: size, in: CGRect(x: 30, y: 88, width: 354, height: 386))
            }
            self.isProofing = false
            if self.needsProof, self.photos.indices.contains(self.index) { self.updateProof() }
        }
    }

    // MARK: Actions

    @objc private func strengthChanged() {
        guard photos.indices.contains(index) else { return }
        change(film: photos[index].edit.lookName, strength: Double(strength.value))
    }

    @objc private func swiped(_ gesture: UISwipeGestureRecognizer) {
        show(gesture.direction == .left ? index + 1 : index - 1)
    }

    @objc private func closeTapped() { dismiss(animated: true) }

    @objc private func saveTapped() {
        guard photos.indices.contains(index) else { return }
        saveButton.isEnabled = false
        caption.text = "Saving…"
        darkroom.saveCopy(of: photos[index]) { [weak self] error in
            self?.saveButton.isEnabled = true
            self?.caption.text = error?.localizedDescription ?? "Saved to Photos"
        }
    }

    @objc private func deleteTapped() {
        guard photos.indices.contains(index) else { return }
        let photo = photos[index]
        let confirm = UIAlertController(title: nil, message: "Copies you saved to Photos stay there.",
                                        preferredStyle: .actionSheet)
        confirm.addAction(UIAlertAction(title: "Delete Original", style: .destructive) { [weak self] _ in
            self?.darkroom.remove(photo) { _ in self?.reload() }
        })
        confirm.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(confirm, animated: true)
    }

    /// Positions on the 414 x 736 sheet, see `PaperView`.
    private func layOut() {
        view.addSubview(sheet)
        sheet.backgroundColor = Theme.leather
        let body = UIView()
        body.backgroundColor = Theme.cream
        sheet.add(body, x: 0, y: 490, width: 414, height: 246)

        closeButton.setBackgroundImage(UIImage(named: "knob"), for: .normal)
        closeButton.accessibilityLabel = "Close"
        sheet.add(closeButton, x: 14, y: 6, width: 58, height: 58)
        sheet.add(UIImageView(image: UIImage(named: "lens")), x: 175, y: 0, width: 64, height: 72)
        caption.font = Paper.text(14, bold: true)
        caption.textColor = .white
        caption.textAlignment = .right
        caption.adjustsFontSizeToFitWidth = true
        sheet.add(caption, x: 250, y: 12, width: 148, height: 48)

        print.isUserInteractionEnabled = true
        print.transform = CGAffineTransform(rotationAngle: -0.02)
        sheet.addSubview(print)
        sheet.add(filmBar, x: 40, y: 506, width: FilmBar.size.width, height: FilmBar.size.height)
        let label = UILabel()
        label.text = "Strength"
        label.font = Paper.text(13, bold: true)
        label.textColor = Theme.ink
        sheet.add(label, x: 40, y: 578, width: 70, height: 36)
        sheet.add(strength, x: 116, y: 580, width: 258, height: 32)
        sheet.add(deleteButton, x: 40, y: 644, width: 150, height: 52)
        sheet.add(saveButton, x: 224, y: 644, width: 150, height: 52)
        drawer.isHidden = true
        sheet.add(drawer, x: 0, y: 72, width: FilmDrawer.size.width, height: FilmDrawer.size.height)
    }
}
