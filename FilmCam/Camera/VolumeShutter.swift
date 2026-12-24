import AVFoundation
import MediaPlayer

/// Makes the volume buttons (and the ones on a headset) release the shutter.
///
/// iOS 12 has no API for this. The usual way: watch the volume, put it back after each press, and keep an
/// `MPVolumeView` on screen so that the system does not show its own volume display.
final class VolumeShutter {

    var onPress: () -> Void = {}

    private let audio = AVAudioSession.sharedInstance()
    private let volumeView = MPVolumeView(frame: CGRect(x: -200, y: -200, width: 100, height: 40))
    private var observation: NSKeyValueObservation?
    private var resting: Float = 0.5

    func start(in view: UIView) {
        guard observation == nil else { return }
        if volumeView.superview == nil { view.insertSubview(volumeView, at: 0) }
        // Ambient and mixing: music keeps playing.
        try? audio.setCategory(.ambient, mode: .default, options: .mixWithOthers)
        try? audio.setActive(true)
        // Away from the ends, or one of the buttons would change nothing.
        resting = min(max(audio.outputVolume, 0.1), 0.9)
        restore()
        observation = audio.observe(\.outputVolume, options: .new) { [weak self] _, change in
            guard let volume = change.newValue else { return }
            DispatchQueue.main.async { self?.volumeChanged(to: volume) }
        }
    }

    func stop() { observation = nil }

    private func volumeChanged(to volume: Float) {
        guard observation != nil, abs(volume - resting) > 0.01 else { return }
        restore()
        onPress()
    }

    private func restore() {
        let slider = volumeView.subviews.lazy.compactMap { $0 as? UISlider }.first
        // The slider ignores changes made in the same turn as the button press.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [resting] in slider?.value = resting }
    }
}
