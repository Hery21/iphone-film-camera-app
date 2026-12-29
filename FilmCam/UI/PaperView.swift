import FilmCamCore
import UIKit

/// The screen's sheet. Everything is placed on 414 x 736, the iPhone 7 Plus in points; other phones have nearly the
/// same shape and get the whole sheet scaled.
final class PaperView: UIView {

    static let size = CGSize(width: 414, height: 736)
    /// Where the camera's cream body begins, below the viewfinder.
    static let bodyTop: CGFloat = 478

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

/// An instant print: a white card, the photo, and a handwritten name in the wider border below.
final class InstantPrint: UIView {

    private static let border: CGFloat = 14
    private static let chin: CGFloat = 58

    let photo = UIImageView()
    /// Lies over a photo that is still developing.
    let veil = UIView()
    private let caption = UILabel()

    init() {
        super.init(frame: .zero)
        // Not pure white: that is kept for what is really white in a picture.
        backgroundColor = UIColor(red: 0.984, green: 0.973, blue: 0.945, alpha: 1)
        layer.shadowOpacity = 0.35
        layer.shadowRadius = 9
        layer.shadowOffset = CGSize(width: 0, height: 6)
        photo.contentMode = .scaleAspectFill
        photo.clipsToBounds = true
        photo.backgroundColor = UIColor(white: 0.2, alpha: 1)
        veil.backgroundColor = UIColor(red: 0.16, green: 0.13, blue: 0.11, alpha: 1)
        veil.alpha = 0
        caption.font = UIFont(name: "Noteworthy-Bold", size: 24) ?? Paper.text(22, bold: true)
        caption.textColor = Theme.ink
        caption.textAlignment = .center
        caption.adjustsFontSizeToFitWidth = true
        for view in [photo, veil, caption] { addSubview(view) }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    var name: String? {
        get { return caption.text }
        set { caption.text = newValue }
    }

    /// The largest print of a picture of this shape that lies in `area`.
    func fit(shape: CGSize, in area: CGRect) {
        let border = InstantPrint.border
        let room = CGSize(width: area.width - 2 * border, height: area.height - border - InstantPrint.chin)
        let picture = Framing.fit(shape, in: CGRect(origin: .zero, size: room)).size
        let size = CGSize(width: picture.width + 2 * border, height: picture.height + border + InstantPrint.chin)
        // Bounds and centre, so that a print laid down askew keeps its turn.
        bounds = CGRect(origin: .zero, size: size)
        center = CGPoint(x: area.midX, y: area.midY)
        photo.frame = CGRect(x: border, y: border, width: picture.width, height: picture.height)
        veil.frame = photo.frame
        caption.frame = CGRect(x: border, y: picture.height + border + 6, width: picture.width, height: 44)
    }
}
