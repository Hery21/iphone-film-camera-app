import AVFoundation
import CoreMotion
import FilmCamCore

/// All called on the main queue, except `didOutput`.
protocol CameraServiceDelegate: AnyObject {
    /// Called on the video queue for every preview frame, upright.
    func cameraService(_ service: CameraService, didOutput frame: CVPixelBuffer)
    /// What the camera currently uses, a few times per second. `error`: stops too bright (+) or too dark (-).
    func cameraService(_ service: CameraService, didMeter reading: Reading, error: Float)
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

    // On their way from the main queue to `sessionQueue`.
    private let newControls = Latest<ManualControls>()
    private let newBias = Latest<Float>()

    // Used on `sessionQueue` only.
    private var device: AVCaptureDevice?
    private var controls = ManualControls()
    private var tint: Float = 0
    private var follower = ExposureFollower(metered: Exposure(seconds: 1.0 / 60, iso: 100))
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
        _ = newControls.take()
        _ = newBias.take()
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
        guard newBias.put(bias) else { return }
        sessionQueue.async {
            guard let bias = self.newBias.take() else { return }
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

    /// The ruler sends more of these than the camera can follow: only the newest counts.
    func apply(_ controls: ManualControls) {
        guard newControls.put(controls) else { return }
        sessionQueue.async {
            guard let new = self.newControls.take() else { return }
            let old = self.controls
            self.controls = new
            self.withDevice { d in
                if new.shutter != old.shutter || new.iso != old.iso {
                    if new.fixesExposure {
                        // Another mode starts at the exposure there is.
                        if (new.shutter == nil, new.iso == nil) != (old.shutter == nil, old.iso == nil) {
                            self.follower = ExposureFollower(metered: Exposure(d))
                        }
                        self.setFollowedExposure(on: d)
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
                    // Starts from the tint there is, or the colours would jump.
                    if old.kelvin == nil { self.tint = d.colour.tint }
                    if let kelvin = new.kelvin, d.isLockingWhiteBalanceWithCustomDeviceGainsSupported {
                        d.setWhiteBalanceModeLocked(with: d.gains(kelvin: kelvin, tint: self.tint), completionHandler: nil)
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

    private func setFollowedExposure(on d: AVCaptureDevice) {
        let exposure = follower.exposure(shutter: controls.shutter, iso: controls.iso, limits: ExposureLimits(d.activeFormat))
        d.setExposureModeCustom(duration: CMTimeMakeWithSeconds(exposure.seconds, preferredTimescale: 1_000_000_000),
                                iso: min(max(Float(exposure.iso), d.activeFormat.minISO), d.activeFormat.maxISO),
                                completionHandler: nil)
    }

    private func reportExposure() {
        guard let d = device else { return }
        let reading = Reading(exposure: Exposure(d), kelvin: d.colour.temperature, focus: d.lensPosition)
        let offset = d.exposureTargetOffset
        DispatchQueue.main.async { self.delegate?.cameraService(self, didMeter: reading, error: offset) }
    }

    /// When only one of shutter and ISO is fixed, the other follows the light.
    private func followLight() {
        guard let d = device, d.exposureMode == .custom, (controls.shutter == nil) != (controls.iso == nil),
              follower.follow(offset: Double(d.exposureTargetOffset), shutter: controls.shutter, iso: controls.iso,
                              limits: ExposureLimits(d.activeFormat)) else { return }
        withDevice(setFollowedExposure)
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
        if frameCount % 2 == 0 { sessionQueue.async(execute: followLight) }
        if frameCount % 5 == 0 { sessionQueue.async(execute: reportExposure) }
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
    /// The colour of the light, as white balance takes it to be.
    var colour: WhiteBalanceTemperatureAndTintValues {
        return temperatureAndTintValues(for: possible(deviceWhiteBalanceGains))
    }

    func gains(kelvin: Float, tint: Float) -> WhiteBalanceGains {
        return possible(deviceWhiteBalanceGains(for: WhiteBalanceTemperatureAndTintValues(temperature: kelvin, tint: tint)))
    }

    /// Others raise an exception, also the zeros that a camera has before it runs.
    private func possible(_ gains: WhiteBalanceGains) -> WhiteBalanceGains {
        var gains = gains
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
