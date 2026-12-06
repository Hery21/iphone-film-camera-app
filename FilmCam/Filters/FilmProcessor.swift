import CoreImage
import ImageIO
import UIKit
import FilmCamCore

/// Applies a `FilmLookParams` to images. Create once and reuse (owns the CIContext).
final class FilmProcessor {

    private let context = CIContext(options: nil)

    // MARK: JPEG in, JPEG out

    func processJPEG(_ data: Data, look: FilmLookParams, quality: Double = 0.95) -> Data? {
        if look.isNeutral { return data }
        guard var image = CIImage(data: data) else { return nil }

        // Bake the EXIF orientation into the pixels so the output needs no tag.
        let exif = (image.properties[kCGImagePropertyOrientation as String] as? NSNumber)?.int32Value ?? 1
        image = image.oriented(forExifOrientation: exif)

        let output = apply(look, to: image)
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let qualityKey = CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String)
        return context.jpegRepresentation(of: output, colorSpace: colorSpace, options: [qualityKey: quality])
    }

    // MARK: Look pipeline

    /// Order: color controls, warmth, fade, LUT, vignette, grain, date stamp.
    func apply(_ look: FilmLookParams, to input: CIImage) -> CIImage {
        var image = input
        let extent = input.extent

        image = image.applyingFilter("CIColorControls", parameters: [
            kCIInputContrastKey: look.contrast,
            kCIInputSaturationKey: look.saturation
        ])

        if look.warmth != 0 {
            let w = CGFloat(look.warmth) * 0.08
            image = image.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 1 + w, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: 1, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: 1 - w, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0)
            ])
        }

        if look.fade > 0 {
            let lift = CGFloat(look.fade) * 0.12
            let scale = 1 - lift
            image = image.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: scale, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: scale, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: scale, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                "inputBiasVector": CIVector(x: lift, y: lift, z: lift, w: 0)
            ])
        }

        if let lutName = look.lutName, let lut = LUTLoader.filter(named: lutName) {
            lut.setValue(image, forKey: kCIInputImageKey)
            image = lut.outputImage ?? image
        }

        if look.vignette > 0 {
            image = image.applyingFilter("CIVignette", parameters: [
                kCIInputIntensityKey: look.vignette * 1.2,
                kCIInputRadiusKey: 1.8
            ])
        }

        if look.grain > 0, let noise = CIFilter(name: "CIRandomGenerator")?.outputImage {
            let grain = noise.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 0, y: 1, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: 1, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 1, z: 0, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: CGFloat(look.grain) * 0.6)
            ]).cropped(to: extent)
            image = grain.applyingFilter("CISoftLightBlendMode", parameters: [
                kCIInputBackgroundImageKey: image
            ])
        }

        if look.dateStamp, let stamp = dateStampImage(for: extent) {
            image = stamp.composited(over: image)
        }

        return image.cropped(to: extent)
    }

    // MARK: Date stamp

    private func dateStampImage(for extent: CGRect, date: Date = Date()) -> CIImage? {
        let formatter = DateFormatter()
        formatter.dateFormat = "''yy MM dd"
        let text = formatter.string(from: date) as NSString

        let fontSize = extent.height * 0.035
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .medium),
            .foregroundColor: UIColor(red: 1.0, green: 0.55, blue: 0.1, alpha: 0.9)
        ]
        let textSize = text.size(withAttributes: attributes)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: extent.size, format: format)
        let rendered = renderer.image { _ in
            // UIKit draws top-left origin; place text at the bottom-right.
            let origin = CGPoint(x: extent.width - textSize.width - fontSize * 1.5,
                                 y: extent.height - textSize.height - fontSize * 1.2)
            text.draw(at: origin, withAttributes: attributes)
        }
        guard let ci = CIImage(image: rendered) else { return nil }
        return ci.transformed(by: CGAffineTransform(translationX: extent.origin.x, y: extent.origin.y))
    }
}
