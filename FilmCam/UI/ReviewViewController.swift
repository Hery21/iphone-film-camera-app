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

    private let picture = UIImageView()
    private let caption = Theme.label(13)
    private let lookPicker = LookPicker()
    private lazy var closeButton = Theme.button("CLOSE", target: self, action: #selector(closeTapped))
    private lazy var deleteButton = Theme.button("DELETE", target: self, action: #selector(deleteTapped))
    private lazy var saveButton = Theme.button("SAVE COPY", target: self, action: #selector(saveTapped))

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
        view.backgroundColor = .black
        picture.contentMode = .scaleAspectFit
        saveButton.setTitleColor(Theme.accent, for: .normal)
        layOut()
        lookPicker.show(settings: settings)
        lookPicker.onChange = { [weak self] name, strength in self?.change(look: name, strength: strength) }
        for direction in [UISwipeGestureRecognizer.Direction.left, .right] {
            let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swiped))
            swipe.direction = direction
            view.addGestureRecognizer(swipe)
        }
        reload()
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
        lookPicker.select(photos[index].edit.look.name, strength: photos[index].edit.strength)
        updateProof()
    }

    private func change(look: String, strength: Double) {
        guard photos.indices.contains(index) else { return }
        photos[index].edit.lookName = look
        photos[index].edit.strength = strength
        updateProof()
    }

    private func updateProof() {
        guard !isProofing else { return needsProof = true }
        isProofing = true
        needsProof = false
        // Sharp enough on every phone: the picture is about two thirds of the screen high.
        darkroom.proof(of: photos[index], longSide: view.bounds.height * 1.5) { [weak self] image in
            guard let self = self else { return }
            self.picture.image = image
            self.isProofing = false
            if self.needsProof, self.photos.indices.contains(self.index) { self.updateProof() }
        }
    }

    // MARK: Actions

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

    private func layOut() {
        let bar = UIStackView(arrangedSubviews: [closeButton, caption, deleteButton])
        bar.distribution = .fillEqually
        let guide = view.safeAreaLayoutGuide
        view.add(bar, [
            bar.topAnchor.constraint(equalTo: guide.topAnchor),
            bar.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: 44)
        ])
        view.add(saveButton, [
            saveButton.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
            saveButton.centerXAnchor.constraint(equalTo: guide.centerXAnchor),
            saveButton.widthAnchor.constraint(equalToConstant: 160),
            saveButton.heightAnchor.constraint(equalToConstant: 44)
        ])
        view.add(lookPicker, [
            lookPicker.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            lookPicker.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            lookPicker.bottomAnchor.constraint(equalTo: saveButton.topAnchor)
        ])
        view.add(picture, [
            picture.topAnchor.constraint(equalTo: bar.bottomAnchor),
            picture.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            picture.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            picture.bottomAnchor.constraint(equalTo: lookPicker.topAnchor)
        ])
    }
}
