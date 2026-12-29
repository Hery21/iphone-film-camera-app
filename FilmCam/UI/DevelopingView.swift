import UIKit

/// After a shot, the print slides out of its slot and develops. It goes away by itself, and the shutter stays free.
final class DevelopingView: UIView {

    static let size = CGSize(width: 414, height: 534)

    var onChangeFilm: () -> Void = {}

    private let print = InstantPrint()
    private var dismissal: DispatchWorkItem?

    init() {
        super.init(frame: CGRect(origin: .zero, size: DevelopingView.size))
        backgroundColor = Theme.leather
        clipsToBounds = true
        addSubview(print)
        let slot = UIView()
        slot.backgroundColor = .black
        slot.layer.cornerRadius = 9
        slot.layer.borderColor = UIColor(white: 0.3, alpha: 1).cgColor
        slot.layer.borderWidth = 3
        add(slot, x: 36, y: 4, width: 342, height: 22)
        let change = Theme.key("Change film", dark: true, target: self, action: #selector(changeTapped))
        add(change, x: 46, y: 468, width: 150, height: 48)
        let keep = Theme.key("Keep", dark: false, target: self, action: #selector(dismiss))
        add(keep, x: 218, y: 468, width: 150, height: 48)
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func develop(_ photo: UIImage, film: String) {
        dismissal?.cancel()
        print.photo.image = photo
        print.name = film
        print.fit(shape: photo.size, in: CGRect(x: 30, y: 30, width: 354, height: 424))
        isHidden = false

        let resting = print.center
        print.veil.alpha = 0.85
        print.center.y -= print.bounds.height
        UIView.animate(withDuration: 0.5, delay: 0, options: .curveEaseOut, animations: { self.print.center = resting })
        UIView.animate(withDuration: 1.8, delay: 0.3, options: [], animations: { self.print.veil.alpha = 0 })

        let work = DispatchWorkItem { [weak self] in self?.dismiss() }
        dismissal = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }

    @objc func dismiss() {
        dismissal?.cancel()
        isHidden = true
    }

    @objc private func changeTapped() {
        dismiss()
        onChangeFilm()
    }
}
