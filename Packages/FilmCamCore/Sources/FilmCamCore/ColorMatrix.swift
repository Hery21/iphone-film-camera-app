import Foundation

/// `out = rows * in + bias` on RGB. All of a look's colour work fits in one, so the GPU does it in a single pass.
public struct ColorMatrix: Equatable {
    public var rows: [[Double]]
    public var bias: [Double]

    public init(rows: [[Double]], bias: [Double]) {
        self.rows = rows
        self.bias = bias
    }

    /// Per-channel `out = in * gain + bias`.
    init(gain: [Double], bias: [Double]) {
        self.init(rows: [[gain[0], 0, 0], [0, gain[1], 0], [0, 0, gain[2]]], bias: bias)
    }

    /// Stretches each channel around middle grey.
    init(contrast: [Double]) {
        self.init(gain: contrast, bias: contrast.map { 0.5 - 0.5 * $0 })
    }

    init(saturation s: Double) {
        let grey = [0.2126, 0.7152, 0.0722].map { $0 * (1 - s) }
        self.init(rows: [[grey[0] + s, grey[1], grey[2]],
                         [grey[0], grey[1] + s, grey[2]],
                         [grey[0], grey[1], grey[2] + s]], bias: [0, 0, 0])
    }

    public func apply(_ c: [Double]) -> [Double] {
        return zip(rows, bias).map { row, bias in row[0] * c[0] + row[1] * c[1] + row[2] * c[2] + bias }
    }

    /// First `self`, then `next`.
    func then(_ next: ColorMatrix) -> ColorMatrix {
        let columns = (0..<3).map { c in rows.map { $0[c] } }
        let linear = ColorMatrix(rows: next.rows, bias: [0, 0, 0])
        let product = columns.map(linear.apply)
        return ColorMatrix(rows: (0..<3).map { r in product.map { $0[r] } }, bias: next.apply(bias))
    }
}

public extension FilmLookParams {

    var colorMatrix: ColorMatrix {
        let lift = 0.15 * fade
        return ColorMatrix(contrast: [contrast, contrast, contrast])
            .then(ColorMatrix(saturation: saturation))
            .then(ColorMatrix(gain: [1 + 0.1 * warmth, 1 - 0.1 * tint, 1 - 0.1 * warmth], bias: [0, 0, 0]))
            .then(ColorMatrix(contrast: [1 + 0.25 * splitTone, 1 - 0.25 * greenShadows, 1 - 0.25 * splitTone]))
            .then(ColorMatrix(gain: [1 - lift, 1 - lift, 1 - lift], bias: [lift, lift, lift]))
    }
}
