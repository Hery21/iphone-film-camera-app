#if canImport(CoreImage)
import CoreImage
import FilmCamCore
import ImageIO
import Metal
import XCTest
@testable import FilmCamFilters

final class FilmProcessorTests: XCTestCase {

    private let processor = FilmProcessor()
    private let date = Date(timeIntervalSince1970: 915_148_800)

    // MARK: Helpers

    private func solid(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, width: CGFloat = 400, height: CGFloat = 300) -> CIImage {
        let color = CIColor(red: r, green: g, blue: b, colorSpace: FilmProcessor.colorSpace)!
        return CIImage(color: color).cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
    }

    /// RGBA bytes, first row at the top.
    private func pixels(_ image: CIImage) -> [UInt8] {
        let width = Int(image.extent.width), height = Int(image.extent.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        processor.context.render(image, toBitmap: &bytes, rowBytes: width * 4, bounds: image.extent,
                                 format: .RGBA8, colorSpace: FilmProcessor.colorSpace)
        return bytes
    }

    private func pixel(_ image: CIImage, x: CGFloat, y: CGFloat) -> [Int] {
        return pixels(image.cropped(to: CGRect(x: x, y: y, width: 1, height: 1))).map(Int.init)
    }

    private func develop(_ image: CIImage, _ look: FilmLookParams, lite: Bool = false) -> CIImage {
        return processor.apply(look, to: image, date: date, lite: lite)
    }

    private func assertClose(_ a: [Int], _ b: [Int], within limit: Int = 2, line: UInt = #line) {
        for (x, y) in zip(a, b) { XCTAssertLessThanOrEqual(abs(x - y), limit, "\(a) vs \(b)", line: line) }
    }

    // MARK: Looks

    func testOriginalLeavesPixelsAlone() {
        assertClose(pixel(develop(solid(0.2, 0.5, 0.8), .original), x: 10, y: 10), [51, 128, 204, 255], within: 1)
    }

    func testColourWorkMatchesTheMatrixInGammaSpace() {
        let look = FilmLookParams(name: "", contrast: 1.2, saturation: 0.7, fade: 0.5, warmth: 0.5, splitTone: 0.5)
        let expected = look.colorMatrix.apply([0.3, 0.5, 0.6]).map { Int(($0 * 255).rounded()) }
        assertClose(pixel(develop(solid(0.3, 0.5, 0.6), look), x: 10, y: 10), expected)
    }

    func testEveryLookKeepsTheSizeAndStaysOpaque() {
        for look in FilmLookParams.presets {
            let output = develop(solid(0.5, 0.5, 0.5), look)
            XCTAssertEqual(output.extent, CGRect(x: 0, y: 0, width: 400, height: 300), look.name)
            let bytes = pixels(output)
            XCTAssertTrue(stride(from: 3, to: bytes.count, by: 4).allSatisfy { bytes[$0] == 255 }, look.name)
        }
    }

    /// The viewfinder takes short cuts. What it shows must still be what the photo will be.
    func testThePreviewShowsWhatThePhotoWillBe() {
        let preview = FilmProcessor(previewOn: MTLCreateSystemDefaultDevice())
        let left = solid(0.7, 0.5, 0.35, width: 200)
        let scene = left.composited(over: solid(0.2, 0.35, 0.5))
        for look in FilmLookParams.presets {
            // Twice: the second time from the kept textures.
            _ = pixels(preview.apply(look, to: scene, date: date))
            let shown = pixels(preview.apply(look, to: scene, date: date)), photo = pixels(develop(scene, look))
            let difference = zip(shown, photo).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
            XCTAssertLessThan(Double(difference) / Double(photo.count), 1.5, look.name)
        }
    }

    func testAnotherSizeOrStrengthGetsNewTextures() {
        let preview = FilmProcessor(previewOn: nil)
        func corner(_ vignette: Double, _ width: CGFloat) -> Int {
            let look = FilmLookParams(name: "", vignette: vignette)
            return pixel(preview.apply(look, to: solid(0.6, 0.6, 0.6, width: width), date: date), x: width - 2, y: 1)[0]
        }
        let strong = corner(1, 400)
        XCTAssertGreaterThan(corner(0.3, 400), strong + 20)
        XCTAssertEqual(corner(1, 600), strong, accuracy: 4)
    }

    func testVignetteDarkensOnlyTheCorners() {
        let output = develop(solid(0.6, 0.6, 0.6), FilmLookParams(name: "", vignette: 1))
        assertClose(pixel(output, x: 200, y: 150), [153, 153, 153, 255])
        XCTAssertLessThan(pixel(output, x: 1, y: 1)[0], 100)
    }

    func testGrainVariesPixelsButKeepsBrightness() {
        let bytes = pixels(develop(solid(0.5, 0.5, 0.5), FilmLookParams(name: "", grain: 1)))
        let reds = stride(from: 0, to: bytes.count, by: 4).map { Double(bytes[$0]) }
        let mean = reds.reduce(0, +) / Double(reds.count)
        let deviation = (reds.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(reds.count)).squareRoot()
        XCTAssertEqual(mean, 128, accuracy: 6)
        XCTAssertGreaterThan(deviation, 4)
    }

    func testDustIsSparseAndWhite() {
        let bytes = pixels(develop(solid(0.2, 0.2, 0.2, width: 1000, height: 750), FilmLookParams(name: "", dust: 1)))
        let bright = stride(from: 0, to: bytes.count, by: 4).filter { bytes[$0] > 90 }.count
        XCTAssertGreaterThan(bright, 5)
        XCTAssertLessThan(bright, 750_000 / 200)
    }

    func testHalationGlowsRedNextToALight() {
        let lamp = solid(1, 1, 1, width: 60, height: 60).transformed(by: CGAffineTransform(translationX: 170, y: 120))
        let scene = lamp.composited(over: solid(0.1, 0.1, 0.1))
        let look = FilmLookParams(name: "", halation: 1)
        let beside = pixel(develop(scene, look), x: 167, y: 150)
        XCTAssertGreaterThan(beside[0], beside[2] + 15)
        assertClose(pixel(develop(scene, look), x: 5, y: 5), [26, 26, 26, 255])
        assertClose(pixel(develop(scene, look, lite: true), x: 167, y: 150), [26, 26, 26, 255])
    }

    func testLightLeakIsOrangeOnOneSide() {
        let output = develop(solid(0.2, 0.2, 0.2), FilmLookParams(name: "", lightLeak: 1))
        let right = pixel(output, x: 398, y: 210)
        XCTAssertGreaterThan(right[0], right[1])
        XCTAssertGreaterThan(right[1], right[2])
        assertClose(pixel(output, x: 2, y: 210), [51, 51, 51, 255])
    }

    func testDateStampIsOrangeAtTheBottomRight() {
        let output = develop(solid(0, 0, 0, width: 1000, height: 750), FilmLookParams(name: "", dateStamp: true))
        let bytes = pixels(output)
        let lit = (0..<750_000).filter { bytes[$0 * 4] > 150 }
        XCTAssertFalse(lit.isEmpty)
        XCTAssertTrue(lit.allSatisfy { $0 % 1000 > 700 && $0 / 1000 > 650 })
    }

    // MARK: Photos

    /// A landscape JPEG that says "turn me 90° clockwise", as the camera writes portrait photos.
    private func cameraJPEG(_ image: CIImage) -> Data {
        let cg = processor.context.createCGImage(image, from: image.extent)!
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, cg, [
            kCGImagePropertyOrientation: 6,
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifISOSpeedRatings: [320]]
        ] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    func testDevelopedPhotoIsUprightCroppedAndKeepsItsMetadata() throws {
        let edit = PhotoEdit(lookName: "Mono 400", strength: 1, aspect: .square, date: date)
        let data = try XCTUnwrap(processor.develop(cameraJPEG(solid(0.8, 0.3, 0.3)), edit: edit))
        let image = try XCTUnwrap(CIImage(data: data))
        XCTAssertEqual(image.extent, CGRect(x: 0, y: 0, width: 300, height: 300))
        XCTAssertEqual((image.properties[kCGImagePropertyOrientation as String] as? Int) ?? 1, 1)
        let exif = image.properties[kCGImagePropertyExifDictionary as String] as? [String: Any]
        XCTAssertEqual(exif?[kCGImagePropertyExifISOSpeedRatings as String] as? [Int], [320])
        let centre = pixel(image, x: 150, y: 150)
        XCTAssertLessThanOrEqual(abs(centre[0] - centre[2]), 3, "monochrome")
    }

    func testAnUnchangedPhotoIsNotCompressedAgain() {
        let original = cameraJPEG(solid(0.8, 0.3, 0.3))
        let edit = PhotoEdit(lookName: "Original", strength: 1, aspect: .fourThree, date: date)
        XCTAssertEqual(processor.develop(original, edit: edit), original)
    }

    func testProofIsUprightAndSmall() throws {
        let edit = PhotoEdit(lookName: "Warm 400", strength: 1, aspect: .fourThree, date: date)
        let proof = try XCTUnwrap(processor.proof(cameraJPEG(solid(0.8, 0.3, 0.3)), edit: edit, longSide: 100))
        XCTAssertEqual(proof.width, 75)
        XCTAssertEqual(proof.height, 100)
    }

    func testDamagedDataGivesNothing() {
        let edit = PhotoEdit(lookName: "Mono 400", strength: 1, aspect: .fourThree, date: date)
        XCTAssertNil(processor.develop(Data([1, 2, 3]), edit: edit))
    }

    // MARK: Samples

    /// `FILMCAM_SAMPLES=<folder> swift test` writes one JPEG per look, to judge by eye.
    func testWriteSamples() throws {
        guard let folder = ProcessInfo.processInfo.environment["FILMCAM_SAMPLES"] else { return }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        for look in FilmLookParams.presets {
            let output = processor.crop(develop(scene(), look), to: .fourThree)
            let data = processor.context.jpegRepresentation(of: output, colorSpace: FilmProcessor.colorSpace, options: [:])
            try XCTUnwrap(data).write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(look.name).jpg"))
        }
    }

    /// Sky, sea, a low sun, skin tones, foliage and a grey ramp.
    private func scene() -> CIImage {
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: [CGFloat]) -> CIImage {
            return solid(c[0], c[1], c[2], width: w, height: h)
                .transformed(by: CGAffineTransform(translationX: x, y: y))
        }
        var image = CIFilter(name: "CILinearGradient", parameters: [
            "inputPoint0": CIVector(x: 0, y: 350), "inputPoint1": CIVector(x: 0, y: 900),
            "inputColor0": CIColor(red: 0.95, green: 0.75, blue: 0.55),
            "inputColor1": CIColor(red: 0.25, green: 0.45, blue: 0.75)
        ])!.outputImage!.cropped(to: CGRect(x: 0, y: 0, width: 1200, height: 900))
        image = box(0, 0, 1200, 350, [0.12, 0.28, 0.34]).composited(over: image)
        let sun = CIFilter(name: "CIRadialGradient", parameters: [
            "inputCenter": CIVector(x: 850, y: 560), "inputRadius0": 50, "inputRadius1": 56,
            "inputColor0": CIColor(red: 1, green: 1, blue: 0.97), "inputColor1": CIColor(red: 1, green: 1, blue: 1, alpha: 0)
        ])!.outputImage!.cropped(to: image.extent)
        image = sun.composited(over: image)
        let patches: [[CGFloat]] = [[0.93, 0.76, 0.65], [0.72, 0.50, 0.38], [0.36, 0.23, 0.17],
                                    [0.25, 0.45, 0.18], [0.75, 0.15, 0.15], [0.9, 0.75, 0.2]]
        for (i, c) in patches.enumerated() { image = box(60 + CGFloat(i) * 110, 180, 100, 120, c).composited(over: image) }
        for i in 0..<11 {
            let v = CGFloat(i) / 10
            image = box(60 + CGFloat(i) * 60, 90, 60, 70, [v, v, v]).composited(over: image)
        }
        return image
    }
}
#endif
