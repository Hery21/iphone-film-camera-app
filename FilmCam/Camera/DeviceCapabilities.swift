import AVFoundation
import FilmCamCore

/// What the active camera supports. Asked from the camera itself, never guessed from the model name.
struct DeviceCapabilities {

    let exposure: ExposureLimits
    let hasFlash: Bool
    let maxZoom: CGFloat
}

extension DeviceCapabilities {

    init(device: AVCaptureDevice, photoOutput: AVCapturePhotoOutput) {
        exposure = ExposureLimits(device.activeFormat)
        hasFlash = photoOutput.supportedFlashModes.contains(.on)
        // Digital zoom: beyond 5x there is nothing left to see.
        maxZoom = min(device.activeFormat.videoMaxZoomFactor, 5)
    }
}

extension ExposureLimits {

    /// No shutter time longer than 1/3 s, so the preview keeps moving.
    init(_ format: AVCaptureDevice.Format) {
        let longest = min(CMTimeGetSeconds(format.maxExposureDuration), 1.0 / 3)
        self.init(iso: Double(format.minISO)...Double(format.maxISO),
                  shutter: CMTimeGetSeconds(format.minExposureDuration)...longest)
    }
}
