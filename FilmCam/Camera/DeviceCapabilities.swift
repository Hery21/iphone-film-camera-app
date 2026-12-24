import AVFoundation

/// What the active camera supports. Asked from the camera itself, never guessed from the model name.
struct DeviceCapabilities {

    struct ExposureLimits {
        let iso: ClosedRange<Double>
        /// Seconds. No longer than 1/3, so the preview keeps moving.
        let shutter: ClosedRange<Double>

        init(_ format: AVCaptureDevice.Format) {
            iso = Double(format.minISO)...Double(format.maxISO)
            shutter = CMTimeGetSeconds(format.minExposureDuration)...min(CMTimeGetSeconds(format.maxExposureDuration),
                                                                         1.0 / 3)
        }
    }

    let exposure: ExposureLimits
    let hasFlash: Bool
    let hasManualFocus: Bool
    let hasManualWhiteBalance: Bool
    let maxZoom: CGFloat

    init(device: AVCaptureDevice, photoOutput: AVCapturePhotoOutput) {
        exposure = ExposureLimits(device.activeFormat)
        hasFlash = photoOutput.supportedFlashModes.contains(.on)
        hasManualFocus = device.isLockingFocusWithCustomLensPositionSupported
        hasManualWhiteBalance = device.isLockingWhiteBalanceWithCustomDeviceGainsSupported
        // Digital zoom: beyond 5x there is nothing left to see.
        maxZoom = min(device.activeFormat.videoMaxZoomFactor, 5)
    }
}
