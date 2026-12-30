import FilmCamCore
import UIKit

/// The screen's sheet. Everything is placed on 414 x 736, the iPhone 7 Plus in points; other phones have nearly the
/// same shape and get the whole sheet scaled.
final class PaperView: UIView {

    static let size = CGSize(width: 414, height: 736)
    /// Where the camera's cream body begins, below the viewfinder.
    static let bodyTop: CGFloat = 556

    private(set) var scale: CGFloat = 1

    init() {
        super.init(frame: CGRect(origin: .zero, size: PaperView.size))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func fit(in area: CGRect) {
        let target = Framing.fit(PaperView.size, in: area)
        scale = target.width / PaperView.size.width
        transform = CGAffineTransform(scaleX: scale, y: scale)
        center = CGPoint(x: target.midX, y: target.midY)
    }
}
