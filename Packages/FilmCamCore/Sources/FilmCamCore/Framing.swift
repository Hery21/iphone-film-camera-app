#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Picture shape, as long side to short side, so it holds for portrait and landscape alike.
public enum AspectRatio: String, Codable, CaseIterable {
    case fourThree = "4:3"
    case square = "1:1"
    case sixteenNine = "16:9"

    private var longToShort: CGFloat {
        switch self {
        case .fourThree: return 4.0 / 3
        case .square: return 1
        case .sixteenNine: return 16.0 / 9
        }
    }

    /// The largest centred rectangle of this shape inside `size`.
    public func crop(_ size: CGSize) -> CGRect {
        let shape = size.width > size.height
            ? CGSize(width: longToShort, height: 1)
            : CGSize(width: 1, height: longToShort)
        return Framing.fit(shape, in: CGRect(origin: .zero, size: size))
    }
}

public enum Framing {

    /// `size` scaled to fit inside `bounds`, centred.
    public static func fit(_ size: CGSize, in bounds: CGRect) -> CGRect {
        let scale = min(bounds.width / size.width, bounds.height / size.height)
        let width = size.width * scale, height = size.height * scale
        return CGRect(x: bounds.midX - width / 2, y: bounds.midY - height / 2, width: width, height: height)
    }

    /// Turns a tap into the camera's point of interest.
    ///
    /// `u` and `v` (0...1, from the top left) are the tap inside the visible, cropped picture. `frame` is the size of
    /// the whole upright frame. The result is in sensor coordinates: origin top left, home button on the right.
    public static func sensorPoint(u: CGFloat, v: CGFloat, frame: CGSize,
                                   aspect: AspectRatio, mirrored: Bool) -> CGPoint {
        let crop = aspect.crop(frame)
        let across = (crop.minX + u * crop.width) / frame.width
        let down = (crop.minY + v * crop.height) / frame.height
        return CGPoint(x: down, y: mirrored ? across : 1 - across)
    }
}
