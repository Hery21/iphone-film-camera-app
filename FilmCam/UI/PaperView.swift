import FilmCamCore
import UIKit

/// The screen's sheet. Everything is placed on 414 x 736, the iPhone 7 Plus in points; other phones have nearly the
/// same shape and get the whole sheet scaled.
final class PaperView: UIView {

    static let size = CGSize(width: 414, height: 736)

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

/// A print with its white border, as large as its picture allows.
final class PrintView: UIView {

    static let border: CGFloat = 12

    let content: UIView
    /// Where the print may lie, border included.
    var area: CGRect

    /// - Parameter area: see `area`.
    init(content: UIView, area: CGRect) {
        self.content = content
        self.area = area
        super.init(frame: area)
        // Not pure white: that is kept for what is really white in a picture.
        backgroundColor = UIColor(red: 0.984, green: 0.973, blue: 0.945, alpha: 1)
        layer.shadowOpacity = 0.2
        layer.shadowRadius = 10
        layer.shadowOffset = CGSize(width: 0, height: 6)
        content.clipsToBounds = true
        addSubview(content)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// - Parameter shape: width and height of the picture, in any unit.
    func fit(shape: CGSize) {
        let border = PrintView.border
        let room = area.insetBy(dx: border, dy: border)
        let picture = Framing.fit(shape, in: room).integral
        frame = picture.insetBy(dx: -border, dy: -border)
        content.frame = CGRect(x: border, y: border, width: picture.width, height: picture.height)
    }
}
