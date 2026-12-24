import AVFoundation
import CoreMotion
import FilmCamCore

/// All called on the main queue, except `didOutput`.
protocol CameraServiceDelegate: AnyObject {
    /// Called on the video queue for every preview frame, upright.
    func cameraService(_ service: CameraService, didOutput frame: CVPixelBuffer)
    /// What the camera currently uses, a few times per second. `error`: stops too bright (+) or too dark (-).
    func cameraService(_ service: CameraService, didMeter exposure: Exposure, error: Float)
    /// Gravity along the screen's right and top edges, in g.
    func cameraService(_ service: CameraService, didFeelGravityX x: Double, y: Double)
    func cameraServiceWillCapture(_ service: CameraService)
    func cameraService(_ service: CameraService, didCapture photo: Data)
    func cameraService(_ service: CameraService, didFail error: Error)
}

enum CameraServiceError: LocalizedError {
    case noCamera, cannotConfigure, noPhoto

    var errorDescription: String? {
        switch self {
        case .noCamera: return "This device has no camera."
        case .cannotConfigure: return "The camera could not be set up."
        case .noPhoto: return "The camera returned no photo."
        }
    }
}

/// Owns the capture session. All device and session work runs on `sessionQueue`.
class CameraService: NSObject {

    weak var delegate: CameraServiceDelegate?

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "filmcam.session")
    private let videoQueue = DispatchQueue(label: "filmcam.video", qos: .userInteractive)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let motion = CMMotionManager()

    // Used on `sessionQueue` only.
    private var device: AVCaptureDevice?
    private var controls = ManualControls()
    private var orientation = CaptureOrientation.portrait
    /// Counts focus requests, so that a delayed lock knows it is out of date.
    private var focusRequest = 0

    // Used on `videoQueue` only.
    private var frameCount = 0

    override init() {
        super.init()
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        ]
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(sessionFailed), name: .AVCaptureSessionRuntimeError,
                           object: session)
        center.addObserver(self, selector: #selector(sceneChanged),
                           name: .AVCaptureDeviceSubjectAreaDidChange, object: nil)
    }

    // MARK: Session

    /// Sets up the camera on that side, all automatic. `completion` is called on the main queue.
    func configure(position: AVCaptureDevice.Position,
                   completion: @escaping (Result<DeviceCapabilities, Error>) -> Void) {
        sessionQueue.async {
            let result = Result { try self.configureSession(position: position) }
            DispatchQueue.main.async { completion(result) }
        }
    }

    private func configureSession(position: AVCaptureDevice.Position) throws -> DeviceCapabilities {
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
            throw CameraServiceError.noCamera
        }
        try connect(camera)
        device = camera
        controls = ManualControls()
        withDevice {
            $0.videoZoomFactor = 1
            $0.setExposureTargetBias(0, completionHandler: nil)
            self.setAutomatic($0)
        }
        // Only now: the active format may change when the configuration is committed.
        return DeviceCapabilities(device: camera, photoOutput: photoOutput)
    }

    private func connect(_ camera: AVCaptureDevice) throws {
        let input = try AVCaptureDeviceInput(device: camera)
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        session.inputs.forEach(session.removeInput)
        guard session.canAddInput(input) else { throw CameraServiceError.cannotConfigure }
        session.addInput(input)
        for output in [photoOutput, videoOutput] where !session.outputs.contains(output) {
            guard session.canAddOutput(output) else { throw CameraServiceError.cannotConfigure }
            session.addOutput(output)
        }
        if let connection = videoOutput.connection(with: .video) {
            connection.videoOrientation = .portrait
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = camera.position == .front
        }
    }

    func start() {
        sessionQueue.async { if !self.session.isRunning { self.session.startRunning() } }
        guard motion.isAccelerometerAvailable else { return }
        motion.accelerometerUpdateInterval = 0.1
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self = self, let a = data?.acceleration else { return }
            self.delegate?.cameraService(self, didFeelGravityX: a.x, y: a.y)
            self.sessionQueue.async { self.orientation = self.orientation.updated(x: a.x, y: a.y) }
        }
    }

    func stop() {
        motion.stopAccelerometerUpdates()
        sessionQueue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    @objc private func sessionFailed(_ notification: Notification) {
        guard let error = notification.userInfo?[AVCaptureSessionErrorKey] as? AVError else { return }
        // The system's media service crashed and is back: the documented remedy is to start again.
        if error.code == .mediaServicesWereReset {
            sessionQueue.async { self.session.startRunning() }
        } else {
            report(error)
        }
    }

    // MARK: Capture

    func capturePhoto(flash: FlashMode) {
        sessionQueue.async {
            guard self.session.isRunning, let connection = self.photoOutput.connection(with: .video) else {
                return self.report(CameraServiceError.noPhoto)
            }
            connection.videoOrientation = AVCaptureVideoOrientation(self.orientation)
            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            let mode = AVCaptureDevice.FlashMode(flash)
            if self.photoOutput.supportedFlashModes.contains(mode) { settings.flashMode = mode }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    // MARK: Focus, brightness, zoom

    /// Focuses and measures the light at `point` (sensor coordinates). Leaves alone what is set by hand.
    /// With `lock`, both stay as they are until the next call or `unlock`.
    func focus(at point: CGPoint, lock: Bool) {
        sessionQueue.async {
            self.focusRequest += 1
            let request = self.focusRequest
            self.withDevice { d in
                if self.controls.focus == nil, d.isFocusPointOfInterestSupported, d.isFocusModeSupported(.autoFocus) {
                    d.focusPointOfInterest = point
                    d.focusMode = .autoFocus
                }
                if !self.controls.fixesExposure, d.isExposurePointOfInterestSupported,
                   d.isExposureModeSupported(.continuousAutoExposure) {
                    d.exposurePointOfInterest = point
                    d.exposureMode = .continuousAutoExposure
                }
                d.isSubjectAreaChangeMonitoringEnabled = !lock
            }
            guard lock else { return }
            // Give focus and exposure time to settle on the point.
            self.sessionQueue.asyncAfter(deadline: .now() + 1) {
                guard request == self.focusRequest else { return }
                self.withDevice { d in
                    if self.controls.focus == nil, d.isFocusModeSupported(.locked) { d.focusMode = .locked }
                    if !self.controls.fixesExposure, d.isExposureModeSupported(.locked) { d.exposureMode = .locked }
                }
            }
        }
    }

    func unlock() {
        sessionQueue.async { self.withDevice(self.setAutomatic) }
    }

    @objc private func sceneChanged() { unlock() }

    func setBias(_ bias: Float) {
        sessionQueue.async {
            self.withDevice {
                $0.setExposureTargetBias(min(max(bias, $0.minExposureTargetBias), $0.maxExposureTargetBias),
                                         completionHandler: nil)
            }
        }
    }

    func setZoom(_ factor: CGFloat) {
        sessionQueue.async {
            self.withDevice { $0.videoZoomFactor = min(max(factor, 1), $0.activeFormat.videoMaxZoomFactor) }
        }
    }

    // MARK: Manual controls

    func apply(_ new: ManualControls) {
        sessionQueue.async {
            let old = self.controls
            self.controls = new
            self.withDevice { d in
                if new.shutter != old.shutter || new.iso != old.iso {
                    if new.fixesExposure {
                        self.setExposure(ExposureControl.resolve(shutter: new.shutter, iso: new.iso,
                                                                 metered: Exposure(d)), on: d)
                    } else if d.isExposureModeSupported(.continuousAutoExposure) {
                        d.exposureMode = .continuousAutoExposure
                    }
                }
                if new.focus != old.focus {
                    if let focus = new.focus, d.isLockingFocusWithCustomLensPositionSupported {
                        d.setFocusModeLocked(lensPosition: focus, completionHandler: nil)
                    } else if d.isFocusModeSupported(.continuousAutoFocus) {
                        d.focusMode = .continuousAutoFocus
                    }
                }
                if new.kelvin != old.kelvin {
                    if let kelvin = new.kelvin, d.isLockingWhiteBalanceWithCustomDeviceGainsSupported {
                        d.setWhiteBalanceModeLocked(with: d.gains(kelvin: kelvin), completionHandler: nil)
                    } else if d.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                        d.whiteBalanceMode = .continuousAutoWhiteBalance
                    }
                }
            }
        }
    }

    /// Everything not set by hand goes back to continuous, measured at the centre.
    private func setAutomatic(_ d: AVCaptureDevice) {
        focusRequest += 1
        let centre = CGPoint(x: 0.5, y: 0.5)
        if controls.focus == nil, d.isFocusModeSupported(.continuousAutoFocus) {
            if d.isFocusPointOfInterestSupported { d.focusPointOfInterest = centre }
            d.focusMode = .continuousAutoFocus
        }
        if !controls.fixesExposure, d.isExposureModeSupported(.continuousAutoExposure) {
            if d.isExposurePointOfInterestSupported { d.exposurePointOfInterest = centre }
            d.exposureMode = .continuousAutoExposure
        }
        if controls.kelvin == nil, d.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
            d.whiteBalanceMode = .continuousAutoWhiteBalance
        }
        d.isSubjectAreaChangeMonitoringEnabled = false
    }

    private func setExposure(_ exposure: Exposure, on d: AVCaptureDevice) {
        let limits = ExposureLimits(d.activeFormat)
        let seconds = ExposureMath.clamp(exposure.seconds, limits.shutter.lowerBound, limits.shutter.upperBound)
        let iso = ExposureMath.clamp(exposure.iso, limits.iso.lowerBound, limits.iso.upperBound)
        d.setExposureModeCustom(duration: CMTimeMakeWithSeconds(seconds, preferredTimescale: 1_000_000_000),
                                iso: min(max(Float(iso), d.activeFormat.minISO), d.activeFormat.maxISO),
                                completionHandler: nil)
    }

    /// Reports the exposure and, when only one of shutter and ISO is fixed, lets the other follow the light.
    private func meter() {
        guard let d = device else { return }
        var exposure = Exposure(d)
        let offset = d.exposureTargetOffset
        DispatchQueue.main.async { [exposure] in
            self.delegate?.cameraService(self, didMeter: exposure, error: offset)
        }

        guard d.exposureMode == .custom, (controls.shutter == nil) != (controls.iso == nil) else { return }
        let limits = ExposureLimits(d.activeFormat)
        if let shutter = controls.shutter {
            exposure.seconds = shutter
            exposure.iso = ExposureControl.adjusted(exposure.iso, offset: Double(offset),
                                                    min: limits.iso.lowerBound, max: limits.iso.upperBound)
        } else if let iso = controls.iso {
            exposure.iso = iso
            exposure.seconds = ExposureControl.adjusted(exposure.seconds, offset: Double(offset),
                                                        min: limits.shutter.lowerBound, max: limits.shutter.upperBound)
        }
        withDevice { self.setExposure(exposure, on: $0) }
    }

    // MARK: Helpers

    /// Call on `sessionQueue`.
    private func withDevice(_ body: (AVCaptureDevice) -> Void) {
        guard let d = device else { return }
        do {
            try d.lockForConfiguration()
            body(d)
            d.unlockForConfiguration()
        } catch {
            report(error)
        }
    }

    private func report(_ error: Error) {
        DispatchQueue.main.async { self.delegate?.cameraService(self, didFail: error) }
    }
}

// MARK: - Output

extension CameraService: AVCaptureVideoDataOutputSampleBufferDelegate {

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let frame = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        delegate?.cameraService(self, didOutput: frame)
        frameCount += 1
        if frameCount % 5 == 0 { sessionQueue.async(execute: meter) }
    }
}

extension CameraService: AVCapturePhotoCaptureDelegate {

    func photoOutput(_ output: AVCapturePhotoOutput, willCapturePhotoFor settings: AVCaptureResolvedPhotoSettings) {
        DispatchQueue.main.async { self.delegate?.cameraServiceWillCapture(self) }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation() else {
            return report(error ?? CameraServiceError.noPhoto)
        }
        DispatchQueue.main.async { self.delegate?.cameraService(self, didCapture: data) }
    }
}

// MARK: - Conversions

private extension Exposure {
    init(_ device: AVCaptureDevice) {
        self.init(seconds: CMTimeGetSeconds(device.exposureDuration), iso: Double(device.iso))
    }
}

private extension AVCaptureDevice {
    func gains(kelvin: Float) -> WhiteBalanceGains {
        var gains = deviceWhiteBalanceGains(for: WhiteBalanceTemperatureAndTintValues(temperature: kelvin, tint: 0))
        gains.redGain = min(max(gains.redGain, 1), maxWhiteBalanceGain)
        gains.greenGain = min(max(gains.greenGain, 1), maxWhiteBalanceGain)
        gains.blueGain = min(max(gains.blueGain, 1), maxWhiteBalanceGain)
        return gains
    }
}

private extension AVCaptureVideoOrientation {
    init(_ orientation: CaptureOrientation) {
        switch orientation {
        case .portrait: self = .portrait
        case .portraitUpsideDown: self = .portraitUpsideDown
        case .homeRight: self = .landscapeRight
        case .homeLeft: self = .landscapeLeft
        }
    }
}

extension AVCaptureDevice.FlashMode {
    init(_ mode: FlashMode) {
        switch mode {
        case .off: self = .off
        case .auto: self = .auto
        case .on: self = .on
        }
    }
}
