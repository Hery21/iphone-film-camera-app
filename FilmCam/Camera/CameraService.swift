import AVFoundation
import FilmCamCore

protocol CameraServiceDelegate: AnyObject {
    func cameraService(_ service: CameraService, didCapturePhoto data: Data)
    func cameraService(_ service: CameraService, didFail error: Error)
}

enum CameraServiceError: Error {
    case noCamera
    case cannotAddInput
    case cannotAddOutput
}

/// Owns the capture session. All device and session work runs on `sessionQueue`.
final class CameraService: NSObject {

    let session = AVCaptureSession()
    weak var delegate: CameraServiceDelegate?
    private(set) var capabilities = DeviceCapabilities()

    private let sessionQueue = DispatchQueue(label: "filmcam.session")
    private let photoOutput = AVCapturePhotoOutput()
    private var device: AVCaptureDevice?

    // MARK: Session

    /// Configures the session. `completion` is called on the main queue.
    func configure(position: AVCaptureDevice.Position = .back,
                   completion: @escaping (Result<DeviceCapabilities, Error>) -> Void) {
        sessionQueue.async {
            do {
                try self.configureSession(position: position)
                let caps = self.capabilities
                DispatchQueue.main.async { completion(.success(caps)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    private func configureSession(position: AVCaptureDevice.Position) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .photo
        session.inputs.forEach { session.removeInput($0) }

        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
            throw CameraServiceError.noCamera
        }
        let input = try AVCaptureDeviceInput(device: camera)
        guard session.canAddInput(input) else { throw CameraServiceError.cannotAddInput }
        session.addInput(input)

        if !session.outputs.contains(photoOutput) {
            guard session.canAddOutput(photoOutput) else { throw CameraServiceError.cannotAddOutput }
            session.addOutput(photoOutput)
        }
        device = camera
        capabilities = DeviceCapabilities(device: camera, photoOutput: photoOutput)
    }

    func start() { sessionQueue.async { if !self.session.isRunning { self.session.startRunning() } } }
    func stop() { sessionQueue.async { if self.session.isRunning { self.session.stopRunning() } } }

    // MARK: Capture

    func capturePhoto() {
        sessionQueue.async {
            self.photoOutput.connection(with: .video)?.videoOrientation = .portrait
            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    // MARK: Manual controls

    /// Back to continuous auto exposure, focus and white balance.
    func setAuto() {
        withDevice { d in
            if d.isExposureModeSupported(.continuousAutoExposure) { d.exposureMode = .continuousAutoExposure }
            if d.isFocusModeSupported(.continuousAutoFocus) { d.focusMode = .continuousAutoFocus }
            if d.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                d.whiteBalanceMode = .continuousAutoWhiteBalance
            }
        }
    }

    func setManualExposure(shutterSeconds: Double, iso: Float) {
        withDevice { d in
            let f = d.activeFormat
            let lo = CMTimeGetSeconds(f.minExposureDuration)
            let hi = CMTimeGetSeconds(f.maxExposureDuration)
            let seconds = ExposureMath.clamp(shutterSeconds, lo, hi)
            let duration = CMTimeMakeWithSeconds(seconds, preferredTimescale: 1_000_000_000)
            let clampedISO = min(max(iso, f.minISO), f.maxISO)
            d.setExposureModeCustom(duration: duration, iso: clampedISO, completionHandler: nil)
        }
    }

    /// `position` 0 (near) ... 1 (far).
    func setManualFocus(position: Float) {
        withDevice { d in
            guard d.isLockingFocusWithCustomLensPositionSupported else { return }
            d.setFocusModeLocked(lensPosition: min(max(position, 0), 1), completionHandler: nil)
        }
    }

    func setWhiteBalance(kelvin: Float) {
        withDevice { d in
            guard d.isWhiteBalanceModeSupported(.locked) else { return }
            let tt = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: kelvin, tint: 0)
            var gains = d.deviceWhiteBalanceGains(for: tt)
            let maxGain = d.maxWhiteBalanceGain
            gains.redGain = min(max(gains.redGain, 1), maxGain)
            gains.greenGain = min(max(gains.greenGain, 1), maxGain)
            gains.blueGain = min(max(gains.blueGain, 1), maxGain)
            d.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
        }
    }

    private func withDevice(_ body: @escaping (AVCaptureDevice) -> Void) {
        sessionQueue.async {
            guard let d = self.device else { return }
            do {
                try d.lockForConfiguration()
                body(d)
                d.unlockForConfiguration()
            } catch {
                DispatchQueue.main.async { self.delegate?.cameraService(self, didFail: error) }
            }
        }
    }
}

extension CameraService: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        if let error = error {
            DispatchQueue.main.async { self.delegate?.cameraService(self, didFail: error) }
            return
        }
        guard let data = photo.fileDataRepresentation() else { return }
        DispatchQueue.main.async { self.delegate?.cameraService(self, didCapturePhoto: data) }
    }
}
