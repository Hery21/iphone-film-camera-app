import AVFoundation

/// Snapshot of what the active camera supports. Built from the live device, never from the model name.
struct DeviceCapabilities {
    var minISO: Float = 0
    var maxISO: Float = 0
    /// Seconds.
    var minShutter: Double = 0
    var maxShutter: Double = 0
    var supportsManualFocus = false
    var supportsLockedWhiteBalance = false
    var maxWhiteBalanceGain: Float = 1
    var supportsRAW = false
    var backLenses: [AVCaptureDevice.DeviceType] = []

    init() {}

    init(device: AVCaptureDevice, photoOutput: AVCapturePhotoOutput?) {
        let format = device.activeFormat
        minISO = format.minISO
        maxISO = format.maxISO
        minShutter = CMTimeGetSeconds(format.minExposureDuration)
        maxShutter = CMTimeGetSeconds(format.maxExposureDuration)
        supportsManualFocus = device.isLockingFocusWithCustomLensPositionSupported
        supportsLockedWhiteBalance = device.isWhiteBalanceModeSupported(.locked)
        maxWhiteBalanceGain = device.maxWhiteBalanceGain
        if let output = photoOutput {
            supportsRAW = !output.availableRawPhotoPixelFormatTypes.isEmpty
        }
        backLenses = DeviceCapabilities.discoverBackLenses()
    }

    private static func discoverBackLenses() -> [AVCaptureDevice.DeviceType] {
        var types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera, .builtInTelephotoCamera]
        if #available(iOS 13.0, *) {
            types.append(.builtInUltraWideCamera)
        }
        let session = AVCaptureDevice.DiscoverySession(deviceTypes: types,
                                                       mediaType: .video,
                                                       position: .back)
        return session.devices.map { $0.deviceType }
    }
}
