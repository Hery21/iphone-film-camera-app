import FilmCamCore
import UIKit

/// A film's packaging: its colour, with its pattern drawn in the accent colour.
final class FilmArtView: UIView {

    var label = FilmLookParams.original.label {
        didSet {
            backgroundColor = UIColor(rgb: label.base)
            setNeedsDisplay()
        }
    }

    /// The pattern keeps to the right of this share of the width, so that it never runs through the lettering.
    var patternStart: CGFloat = 0.58
    /// Width kept plain at the right end, for lettering there.
    var plainEnd: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        contentMode = .redraw
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width - plainEnd, h = bounds.height
        UIColor(rgb: label.accent).setFill()
        UIColor(rgb: label.accent).setStroke()

        func fill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            context.fill(CGRect(x: x, y: y, width: width, height: height))
        }
        func shape(_ points: [CGPoint]) {
            context.addLines(between: points)
            context.closePath()
            context.fillPath()
        }
        func circle(_ center: CGPoint, _ radius: CGFloat) -> CGRect {
            return CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)
        }
        let left = w * patternStart
        context.clip(to: CGRect(x: left, y: 0, width: w - left, height: h))

        switch label.pattern {
        case .plain:
            fill(0, h - 3, w, 3)
        case .bands:
            for i in 0..<3 { fill(0, h - CGFloat(i + 1) * 5, w, 2.5) }
        case .sunburst:
            let center = CGPoint(x: w, y: h)
            for i in 0..<6 {
                let a = CGFloat.pi * (1 + CGFloat(i) / 12), b = a + CGFloat.pi / 24
                shape([center, CGPoint(x: w + cos(a) * w, y: h + sin(a) * w),
                       CGPoint(x: w + cos(b) * w, y: h + sin(b) * w)])
            }
        case .diagonal:
            for i in 0..<4 {
                let x = left + CGFloat(i) * 12
                shape([CGPoint(x: x, y: h), CGPoint(x: x + h, y: 0), CGPoint(x: x + h + 5, y: 0), CGPoint(x: x + 5, y: h)])
            }
        case .dots:
            for row in 0..<Int(h / 7) + 1 {
                for column in 0..<6 {
                    let x = left + CGFloat(column) * 7 + (row % 2 == 0 ? 0 : 3.5)
                    context.fillEllipse(in: circle(CGPoint(x: x, y: CGFloat(row) * 7 + 3), 2))
                }
            }
        case .rings:
            context.setLineWidth(3)
            for i in 1...4 { context.strokeEllipse(in: circle(CGPoint(x: w - 4, y: h / 2), CGFloat(i) * 8)) }
        case .waves:
            context.setLineWidth(2.5)
            for row in 0..<3 {
                let y = h - 5 - CGFloat(row) * 7
                context.move(to: CGPoint(x: left, y: y))
                for x in stride(from: left, through: w, by: 2) {
                    context.addLine(to: CGPoint(x: x, y: y + sin(x / 4) * 2.5))
                }
                context.strokePath()
            }
        case .checker:
            for row in 0..<Int(h / 6) + 1 {
                for column in 0..<5 where (row + column) % 2 == 0 {
                    fill(w - 30 + CGFloat(column) * 6, CGFloat(row) * 6, 6, 6)
                }
            }
        case .leak:
            let colors = [UIColor(rgb: label.accent).cgColor, UIColor(rgb: label.accent).withAlphaComponent(0).cgColor]
            if let glow = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0.15, 1]) {
                context.drawRadialGradient(glow, startCenter: CGPoint(x: w, y: 0), startRadius: 0,
                                           endCenter: CGPoint(x: w, y: 0), endRadius: w * 0.7, options: [])
            }
        case .bars:
            for i in 0..<5 {
                let widths: [CGFloat] = [2, 5, 3, 7, 2]
                fill(left + CGFloat(i) * 9, 0, widths[i], h)
            }
        case .halves:
            shape([CGPoint(x: w, y: 0), CGPoint(x: w, y: h), CGPoint(x: left, y: h)])
        case .grid:
            for x in stride(from: left, through: w, by: 8) { fill(x, 0, 1.5, h) }
            for y in stride(from: CGFloat(3), through: h, by: 8) { fill(left, y, w - left, 1.5) }
        case .arch:
            context.setLineWidth(3)
            for i in 1...3 {
                context.addArc(center: CGPoint(x: w * 0.78, y: h), radius: CGFloat(i) * 7,
                               startAngle: .pi, endAngle: 0, clockwise: false)
                context.strokePath()
            }
        case .triangles:
            for i in 0..<3 {
                let x = left + CGFloat(i) * 13, y = i % 2 == 0 ? h * 0.2 : h * 0.55
                shape([CGPoint(x: x, y: y + 11), CGPoint(x: x + 6, y: y), CGPoint(x: x + 12, y: y + 11)])
            }
        case .steps:
            for i in 0..<5 {
                let height = h * CGFloat(i + 1) / 5
                fill(left + CGFloat(i) * 8, h - height, 8, height)
            }
        case .frames:
            context.setLineWidth(1.5)
            for i in 0..<3 {
                context.stroke(CGRect(x: left + CGFloat(i) * 5, y: 3 + CGFloat(i) * 3, width: w * 0.3, height: h * 0.55))
            }
        case .slash:
            shape([CGPoint(x: left, y: h), CGPoint(x: left + h, y: 0), CGPoint(x: left + h + 16, y: 0),
                   CGPoint(x: left + 16, y: h)])
        case .stars:
            let spots: [(CGFloat, CGFloat, CGFloat)] = [(0.6, 0.3, 2), (0.72, 0.7, 1.2), (0.93, 0.62, 1.6), (0.52, 0.8, 1)]
            for (x, y, radius) in spots { context.fillEllipse(in: circle(CGPoint(x: w * x, y: h * y), radius)) }
            context.fillEllipse(in: circle(CGPoint(x: w * 0.85, y: h * 0.3), 6))
            UIColor(rgb: label.base).setFill()
            context.fillEllipse(in: circle(CGPoint(x: w * 0.85 - 3.5, y: h * 0.3 - 2), 5.5))
        }
    }
}

extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}
