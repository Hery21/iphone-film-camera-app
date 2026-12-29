import FilmCamCore
import UIKit

/// The kept photos, newest first. Swipe between them; choose another look and save a copy.
final class ReviewViewController: UIViewController {

    private let darkroom: Darkroom
    private var settings: CameraSettings
    private var photos: [StoredPhoto] = []
    private var index = 0
    /// Only one proof is made at a time; a change meanwhile asks for another one after it.
    private var isProofing = false
    private var needsProof = false

    private let sheet = PaperView()
    private let picture = UIImageView()
    private lazy var print = PrintView(content: picture, area: CGRect(x: 16, y: 64, width: 382, height: 430))
    private let caption = UILabel()
    private let strip = FilmStrip()
    private lazy var strength = Theme.slider(target: self, action: #selector(strengthChanged))
    private lazy var closeButton = Theme.button("Close", target: self, action: #selector(closeTapped))
    private lazy var deleteButton = Theme.button("Delete", target: self, action: #selector(deleteTapped))
    private lazy var saveButton = Theme.pill("Save copy", size: 16, target: self, action: #selector(saveTapped))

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
        view.backgroundColor = Theme.paper
        picture.contentMode = .scaleAspectFill
        layOut()
        strip.show(settings: settings)
        strip.onSelect = { [weak self] name in self?.change(look: name, strength: 1) }
        for direction in [UISwipeGestureRecognizer.Direction.left, .right] {
            let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swiped))
            swipe.direction = direction
            view.addGestureRecognizer(swipe)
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
        // The strip shows this photo in every film.
        darkroom.original(of: photos[index]) { [weak self] image in
            guard let self = self, let image = image else { return }
            self.darkroom.samples(of: image) { [weak self] in self?.strip.show(samples: $0) }
        }
        updateProof()
    }

    private func change(look: String, strength: Double) {
        guard photos.indices.contains(index) else { return }
        photos[index].edit.lookName = look
        photos[index].edit.strength = strength
        showEdit()
        updateProof()
    }

    private func showEdit() {
        let edit = photos[index].edit
        strip.select(edit.look.name)
        strength.value = Float(edit.strength)
        strength.isEnabled = edit.look != .original
    }

    private func updateProof() {
        guard !isProofing else { return needsProof = true }
        isProofing = true
        needsProof = false
        // Sharp enough on every phone: the picture is about two thirds of the screen high.
        darkroom.proof(of: photos[index], longSide: view.bounds.height * 1.3) { [weak self] image in
            guard let self = self else { return }
            self.picture.image = image
            if let size = image?.size { self.print.fit(shape: size) }
            self.isProofing = false
            if self.needsProof, self.photos.indices.contains(self.index) { self.updateProof() }
        }
    }

    // MARK: Actions

    @objc private func strengthChanged() {
        guard photos.indices.contains(index) else { return }
        change(look: photos[index].edit.lookName, strength: Double(strength.value))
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
        let sheet = UIAlertController(title: nil, message: "Copies you saved to Photos stay there.",
                                      preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Delete Original", style: .destructive) { [weak self] _ in
            self?.darkroom.remove(photo) { _ in self?.reload() }
        })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(sheet, animated: true)
    }

    /// Positions on the 414 x 736 sheet, see `PaperView`.
    private func layOut() {
        view.addSubview(sheet)
        closeButton.contentHorizontalAlignment = .left
        deleteButton.contentHorizontalAlignment = .right
        sheet.add(closeButton, x: 16, y: 10, width: 100, height: 48)
        caption.font = Paper.text(15, bold: true)
        caption.textColor = Theme.ink
        caption.textAlignment = .center
        sheet.add(caption, x: 118, y: 10, width: 178, height: 48)
        sheet.add(deleteButton, x: 298, y: 10, width: 100, height: 48)
        sheet.addSubview(print)
        sheet.add(strength, x: 36, y: 504, width: 342, height: 32)
        sheet.add(strip, x: 0, y: 542, width: 414, height: FilmStrip.height)
        sheet.add(saveButton, x: 132, y: 678, width: 150, height: 46)
    }

}
