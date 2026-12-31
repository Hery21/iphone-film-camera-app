#if canImport(CoreImage)
import CoreImage
import CoreText
import FilmCamCore
import ImageIO
import Metal

/// Applies looks to images. Create once and reuse: it owns the `CIContext`.
public final class FilmProcessor {

    /// Core Image works in linear light by default. Contrast, fade and `.cube` files are all meant for ordinary
    /// gamma-encoded values, so that is the working space here.
    public static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    public let context: CIContext

    /// Keeps grain, dust, leak and shade from frame to frame, instead of computing them again for each.
    private let isPreview: Bool
    private var textures: [String: (key: String, image: CIImage)] = [:]

    /// For photos.
    public init() {
        context = CIContext(options: [.workingColorSpace: FilmProcessor.colorSpace])
        isPreview = false
    }

    /// For the viewfinder: the same looks, with less work for each frame.
    public init(previewOn device: MTLDevice?) {
        let options: [CIContextOption: Any] = [
            .workingColorSpace: FilmProcessor.colorSpace,
            // Half the memory traffic of the usual half floats; eight bits are what the screen shows.
            .workingFormat: NSNumber(value: CIFormat.BGRA8.rawValue),
            // No frame is drawn twice.
            .cacheIntermediates: false
        ]
        context = device.map { CIContext(mtlDevice: $0, options: options) } ?? CIContext(options: options)
        isPreview = true
    }

    // MARK: Photos

    /// Develops an original: upright, cropped, with the look, keeping the camera's metadata.
    public func develop(_ original: Data, edit: PhotoEdit) -> Data? {
        if edit.look.isNeutral, edit.aspect == .fourThree { return original }
        guard let image = CIImage(data: original) else { return nil }

        var metadata = image.properties
        metadata[kCGImagePropertyOrientation as String] = 1
        if var tiff = metadata[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            tiff[kCGImagePropertyTIFFOrientation as String] = 1
            metadata[kCGImagePropertyTIFFDictionary as String] = tiff
        }

        let output = apply(edit.look, to: crop(upright(image), to: edit.aspect),
                           date: edit.date).settingProperties(metadata)
        let quality = CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String)
        return context.jpegRepresentation(of: output, colorSpace: FilmProcessor.colorSpace, options: [quality: 0.95])
    }

    /// A small developed picture for the screen.
    public func proof(_ original: Data, edit: PhotoEdit, longSide: CGFloat) -> CGImage? {
        guard let image = CIImage(data: original) else { return nil }
        return proof(crop(upright(image), to: edit.aspect), look: edit.look, date: edit.date, longSide: longSide)
    }

    public func proof(_ image: CIImage, look: FilmLookParams, date: Date, longSide: CGFloat) -> CGImage? {
        let small = image.transformed(by: scale(image, toLongSide: longSide))
        let output = apply(look, to: small.cropped(to: small.extent.integral), date: date)
        return context.createCGImage(output, from: output.extent)
    }

    private func scale(_ image: CIImage, toLongSide longSide: CGFloat) -> CGAffineTransform {
        let scale = longSide / max(image.extent.width, image.extent.height)
        return CGAffineTransform(scaleX: scale, y: scale)
    }

    private func upright(_ image: CIImage) -> CIImage {
        let exif = (image.properties[kCGImagePropertyOrientation as String] as? NSNumber)?.int32Value ?? 1
        return image.oriented(forExifOrientation: exif)
    }

    /// Crops to the shape and moves the result to the origin.
    public func crop(_ image: CIImage, to aspect: AspectRatio) -> CIImage {
        let extent = image.extent
        let rect = aspect.crop(extent.size).offsetBy(dx: extent.minX, dy: extent.minY).integral.intersection(extent)
        return image.cropped(to: rect).transformed(by: CGAffineTransform(translationX: -rect.minX, y: -rect.minY))
    }

    // MARK: Look

    /// - Parameters:
    ///   - lite: leaves out grain, dust and halation, for a preview on a slow phone.
    ///   - date: what the date stamp shows.
    public func apply(_ look: FilmLookParams, to input: CIImage, date: Date, lite: Bool = false) -> CIImage {
        let extent = input.extent
        // Texture is sized by the picture, not by pixels, so the preview and the photo look alike.
        let unit = max(extent.width, extent.height) / 1000
        var image = input

        if look.halation > 0, !lite { image = addHalation(look.halation, to: image, unit: unit) }
        let matrix = look.colorMatrix
        if matrix != FilmLookParams.original.colorMatrix {
            image = image.applyingFilter("CIColorMatrix", parameters: parameters(matrix)).clamped01()
        }
        if let name = look.lutName, let lut = LUTLoader.filter(named: name) {
            lut.setValue(image, forKey: kCIInputImageKey)
            image = lut.outputImage ?? image
        }
        if look.lightLeak > 0 { image = addLightLeak(look.lightLeak, to: image) }
        if look.vignette > 0 { image = addVignette(look.vignette, to: image) }
        if look.dust > 0, !lite { image = addDust(look.dust, date: date, to: image, unit: unit) }
        if look.grain > 0, !lite { image = addGrain(look.grain, to: image, unit: unit) }
        if look.dateStamp { image = addDateStamp(date, to: image, unit: unit) }
        return image.cropped(to: extent)
    }

    /// What `make` computes, drawn once in the preview and then reused until the look or the size changes.
    private func texture(_ name: String, _ amount: Double, _ extent: CGRect, _ make: () -> CIImage) -> CIImage {
        guard isPreview else { return make() }
        let area = extent.integral
        let key = "\(amount) \(area)"
        if let known = textures[name], known.key == key { return known.image }
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:], kCVPixelBufferMetalCompatibilityKey: true] as CFDictionary
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, Int(area.width), Int(area.height), kCVPixelFormatType_32BGRA, attributes, &buffer)
        guard let target = buffer else { return make() }
        let move = CGAffineTransform(translationX: -area.minX, y: -area.minY)
        context.render(make().transformed(by: move), to: target, bounds: CGRect(origin: .zero, size: area.size),
                       colorSpace: FilmProcessor.colorSpace)
        let image = CIImage(cvPixelBuffer: target, options: [.colorSpace: FilmProcessor.colorSpace])
            .transformed(by: move.inverted())
        textures[name] = (key, image)
        return image
    }

    private func parameters(_ m: ColorMatrix) -> [String: Any] {
        func row(_ r: Int) -> CIVector {
            return CIVector(x: CGFloat(m.rows[r][0]), y: CGFloat(m.rows[r][1]), z: CGFloat(m.rows[r][2]), w: 0)
        }
        return ["inputRVector": row(0), "inputGVector": row(1), "inputBVector": row(2),
                "inputBiasVector": CIVector(x: CGFloat(m.bias[0]), y: CGFloat(m.bias[1]), z: CGFloat(m.bias[2]), w: 0)]
    }

    /// Light that went through the film and bounced back: a blurred red copy of the highlights.
    private func addHalation(_ amount: Double, to image: CIImage, unit: CGFloat) -> CIImage {
        // Blur a small copy: far cheaper, and a glow has no detail to lose.
        let scale = min(1, 0.25 / unit)
        let gain: CGFloat = 5 / 3
        let threshold = CIVector(x: gain, y: gain, z: gain, w: 0)
        let none = CIVector(x: 0, y: 0, z: 0, w: 0)
        let glow = image
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": threshold, "inputGVector": none, "inputBVector": none,
                "inputBiasVector": CIVector(x: -4, y: 0, z: 0, w: 0)
            ])
            .clamped01()
            .clampedToExtent()
            .applyingGaussianBlur(sigma: Double(12 * unit * scale))
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: CGFloat(amount), y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: CGFloat(amount) * 0.25, y: 0, z: 0, w: 0),
                "inputBVector": none
            ])
            .transformed(by: CGAffineTransform(scaleX: 1 / scale, y: 1 / scale))
            .cropped(to: image.extent)
        return glow.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: image])
    }

    private func addLightLeak(_ amount: Double, to image: CIImage) -> CIImage {
        let extent = image.extent
        let a = CGFloat(amount)
        let leak = texture("leak", amount, extent) {
            CIFilter(name: "CIRadialGradient", parameters: [
                kCIInputCenterKey: CIVector(x: extent.maxX + extent.width * 0.05, y: extent.minY + extent.height * 0.7),
                "inputRadius0": 0,
                "inputRadius1": extent.width * 0.65,
                "inputColor0": CIColor(red: a, green: a * 0.45, blue: a * 0.1),
                "inputColor1": CIColor(red: 0, green: 0, blue: 0)
            ])!.outputImage!
        }.cropped(to: extent)
        return leak.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: image])
    }

    private func addVignette(_ amount: Double, to image: CIImage) -> CIImage {
        let extent = image.extent
        let edge = 1 - CGFloat(amount) * 0.7
        let shade = texture("shade", amount, extent) {
            CIFilter(name: "CIRadialGradient", parameters: [
                kCIInputCenterKey: CIVector(x: extent.midX, y: extent.midY),
                "inputRadius0": min(extent.width, extent.height) * 0.4,
                "inputRadius1": hypot(extent.width, extent.height) / 2,
                "inputColor0": CIColor(red: 1, green: 1, blue: 1),
                "inputColor1": CIColor(red: edge, green: edge, blue: edge)
            ])!.outputImage!
        }.cropped(to: extent)
        return shade.applyingFilter("CIMultiplyBlendMode", parameters: [kCIInputBackgroundImageKey: image])
    }

    /// Specks and a few hairs, white on black, 1000 x 1000. Always the same, so that a proof shows what is saved.
    private static let dust: CIImage? = {
        guard let bitmap = CGContext(data: nil, width: 1000, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
                                     space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
            return nil
        }
        var seed: UInt32 = 1
        func random(_ range: ClosedRange<CGFloat>) -> CGFloat {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return range.lowerBound + CGFloat(seed >> 8) / CGFloat(1 << 24) * (range.upperBound - range.lowerBound)
        }
        bitmap.setFillColor(CGColor(colorSpace: colorSpace, components: [0.7, 0.7, 0.7, 1])!)
        bitmap.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0.5, 0.5, 0.5, 1])!)
        for _ in 0..<60 {
            let size = random(1.5...4)
            bitmap.fillEllipse(in: CGRect(x: random(0...996), y: random(0...996), width: size, height: size))
        }
        for _ in 0..<4 {
            let x = random(50...900), y = random(50...900)
            bitmap.move(to: CGPoint(x: x, y: y))
            bitmap.addQuadCurve(to: CGPoint(x: x + random(-40...40), y: y + random(-40...40)),
                                control: CGPoint(x: x + random(-40...40), y: y + random(-40...40)))
            bitmap.strokePath()
        }
        return bitmap.makeImage().map(CIImage.init(cgImage:))
    }()

    private func addDust(_ amount: Double, date: Date, to image: CIImage, unit: CGFloat) -> CIImage {
        guard let dust = FilmProcessor.dust else { return image }
        // The sheet is turned every minute, or the same hair would lie on every photo.
        let turns = Int(date.timeIntervalSince1970 / 60) % 4
        let place = CGAffineTransform(translationX: -500, y: -500)
            .concatenating(CGAffineTransform(rotationAngle: CGFloat(turns) * .pi / 2))
            .concatenating(CGAffineTransform(scaleX: unit, y: unit))
            .concatenating(CGAffineTransform(translationX: image.extent.midX, y: image.extent.midY))
        let strength = CIVector(x: CGFloat(amount), y: 0, z: 0, w: 0)
        let specks = texture("dust \(turns)", amount, image.extent) {
            dust.transformed(by: place)
                .applyingFilter("CIColorMatrix", parameters: [
                    "inputRVector": strength, "inputGVector": strength, "inputBVector": strength
                ])
                .composited(over: CIImage(color: .black))
        }.cropped(to: image.extent)
        return specks.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: image])
    }

    private func addGrain(_ amount: Double, to image: CIImage, unit: CGFloat) -> CIImage {
        // Grey noise around the middle; soft light leaves the picture alone at 0.5.
        let gain = CGFloat(amount) * 0.6
        let mono = CIVector(x: 0, y: gain, z: 0, w: 0)
        let bias = 0.5 - gain / 2
        let size = max(1, unit)
        let grain = texture("grain", amount, image.extent) {
            let noise = CIFilter(name: "CIRandomGenerator")!.outputImage!
            return noise.settingAlphaOne(in: noise.extent)
                .applyingFilter("CIColorMatrix", parameters: [
                    "inputRVector": mono, "inputGVector": mono, "inputBVector": mono,
                    "inputBiasVector": CIVector(x: bias, y: bias, z: bias, w: 0)
                ])
                .transformed(by: CGAffineTransform(scaleX: size, y: size))
        }.cropped(to: image.extent)
        return grain.applyingFilter("CISoftLightBlendMode", parameters: [kCIInputBackgroundImageKey: image])
    }

    private func addDateStamp(_ date: Date, to image: CIImage, unit: CGFloat) -> CIImage {
        let text = NSAttributedString(string: DateStamp.text(for: date), attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String):
                CTFontCreateWithName("Menlo-Bold" as CFString, 32 * unit, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String):
                CGColor(colorSpace: FilmProcessor.colorSpace, components: [1, 0.5, 0.1, 0.9])!
        ])
        let line = CTLineCreateWithAttributedString(text)
        let margin = 45 * unit
        let size = CGSize(width: ceil(CTLineGetTypographicBounds(line, nil, nil, nil)), height: ceil(44 * unit))
        guard let bitmap = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                     bytesPerRow: 0, space: FilmProcessor.colorSpace,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        bitmap.textPosition = CGPoint(x: 0, y: 10 * unit)
        CTLineDraw(line, bitmap)
        guard let stamp = bitmap.makeImage() else { return image }
        return CIImage(cgImage: stamp)
            .transformed(by: CGAffineTransform(translationX: image.extent.maxX - size.width - margin,
                                               y: image.extent.minY + margin))
            .composited(over: image)
    }
}

private extension CIImage {
    /// Core Image keeps values outside 0...1 between filters, and blend modes misbehave on them.
    func clamped01() -> CIImage { return applyingFilter("CIColorClamp", parameters: [:]) }
}
#endif
