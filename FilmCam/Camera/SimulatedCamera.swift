#if targetEnvironment(simulator)
import AVFoundation
import CoreImage
import FilmCamCore

/// Stands in for the camera in the simulator, so that UI tests can take and develop photos.
final class SimulatedCamera: CameraService {

    private let context = CIContext()
    private var timer: Timer?

    private lazy var frame: CVPixelBuffer = {
        var buffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferMetalCompatibilityKey: true, kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        CVPixelBufferCreate(nil, 750, 1000, kCVPixelFormatType_32BGRA, attributes, &buffer)
        context.render(scene(width: 750, height: 1000), to: buffer!)
        return buffer!
    }()

    override func configure(position: AVCaptureDevice.Position,
                            completion: @escaping (Result<DeviceCapabilities, Error>) -> Void) {
        let exposure = DeviceCapabilities.ExposureLimits(iso: 32...1600, shutter: 1.0 / 8000...1.0 / 3)
        completion(.success(DeviceCapabilities(exposure: exposure, hasFlash: position == .back, hasManualFocus: true,
                                               hasManualWhiteBalance: true, maxZoom: 5)))
    }

    override func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.delegate?.cameraService(self, didOutput: self.frame)
            self.delegate?.cameraService(self, didMeter: Exposure(seconds: 1.0 / 125, iso: 100))
        }
    }

    override func stop() { timer?.invalidate() }

    override func capturePhoto(flash: FlashMode) {
        delegate?.cameraServiceWillCapture(self)
        let photo = context.jpegRepresentation(of: scene(width: 1500, height: 2000),
                                               colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, options: [:])!
        delegate?.cameraService(self, didCapture: photo)
    }

    /// Bright sky above, dark ground below, a lamp at the upper left: enough to see a flipped picture.
    private func scene(width: CGFloat, height: CGFloat) -> CIImage {
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let sky = CIFilter(name: "CILinearGradient", parameters: [
            "inputPoint0": CIVector(x: 0, y: height * 0.35), "inputPoint1": CIVector(x: 0, y: height),
            "inputColor0": CIColor(red: 0.95, green: 0.75, blue: 0.55),
            "inputColor1": CIColor(red: 0.25, green: 0.45, blue: 0.75)
        ])!.outputImage!
        let ground = CIImage(color: CIColor(red: 0.15, green: 0.3, blue: 0.2))
            .cropped(to: CGRect(x: 0, y: 0, width: width, height: height * 0.35))
        let lamp = CIImage(color: .white)
            .cropped(to: CGRect(x: width * 0.2, y: height * 0.7, width: width * 0.12, height: width * 0.12))
        return lamp.composited(over: ground.composited(over: sky)).cropped(to: bounds)
    }
}
#endif
