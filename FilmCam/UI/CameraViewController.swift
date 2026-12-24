import AVFoundation
import UIKit
import FilmCamCore
import FilmCamFilters

/// Single-screen camera: preview, shutter button, manual-control slider and look picker.
final class CameraViewController: UIViewController {

    private enum Mode: Int, CaseIterable {
        case auto, shutter, iso, focus, wb
        var title: String {
            switch self {
            case .auto: return "AUTO"
            case .shutter: return "S"
            case .iso: return "ISO"
            case .focus: return "F"
            case .wb: return "WB"
            }
        }
    }

    // Services
    private let camera = CameraService()
    private let processor = FilmProcessor()
    private let processingQueue = DispatchQueue(label: "filmcam.processing", qos: .userInitiated)

    // State
    private var capabilities = DeviceCapabilities()
    private var mode: Mode = .auto
    private var shutterSlider = 0.5
    private var isoSlider = 0.0
    private var focusPosition: Float = 0.5
    private var kelvin: Float = 5500
    private var lookIndex = 0
    private var currentLook: FilmLookParams { return FilmLookParams.presets[lookIndex] }

    // Views
    private let previewView = PreviewView()
    private let modeControl = UISegmentedControl(items: Mode.allCases.map { $0.title })
    private let slider = UISlider()
    private let valueLabel = UILabel()
    private let lookButton = UIButton(type: .system)
    private let shutterButton = UIButton(type: .custom)
    private let statusLabel = UILabel()

    override var prefersStatusBarHidden: Bool { return true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { return .portrait }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        buildUI()
        camera.delegate = self
        previewView.previewLayer.session = camera.session
        previewView.previewLayer.videoGravity = .resizeAspectFill
        requestCameraAccess()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        camera.start()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        camera.stop()
    }

    // MARK: Setup

    private func requestCameraAccess() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureCamera()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    granted ? self.configureCamera() : self.showStatus("Camera access denied. Enable it in Settings.")
                }
            }
        default:
            showStatus("Camera access denied. Enable it in Settings.")
        }
    }

    private func configureCamera() {
        camera.configure { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let caps):
                self.capabilities = caps
                self.camera.start()
                self.updateControls()
            case .failure(let error):
                self.showStatus("Camera error: \(error.localizedDescription)")
            }
        }
    }

    private func buildUI() {
        previewView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(previewView)

        statusLabel.textColor = .white
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)

        modeControl.selectedSegmentIndex = 0
        modeControl.addTarget(self, action: #selector(modeChanged), for: .valueChanged)

        slider.minimumValue = 0
        slider.maximumValue = 1
        slider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)

        valueLabel.textColor = .white
        valueLabel.textAlignment = .center
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)

        lookButton.setTitleColor(.white, for: .normal)
        lookButton.addTarget(self, action: #selector(cycleLook), for: .touchUpInside)

        shutterButton.backgroundColor = .white
        shutterButton.layer.cornerRadius = 32
        shutterButton.layer.borderWidth = 4
        shutterButton.layer.borderColor = UIColor(white: 0.8, alpha: 1).cgColor
        shutterButton.addTarget(self, action: #selector(shutterTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [lookButton, valueLabel, slider, modeControl])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.backgroundColor = UIColor(white: 0, alpha: 0.35)
        view.addSubview(stack)

        shutterButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(shutterButton)

        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            previewView.topAnchor.constraint(equalTo: view.topAnchor),
            previewView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            previewView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            previewView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            statusLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 24),
            statusLabel.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -24),

            shutterButton.widthAnchor.constraint(equalToConstant: 64),
            shutterButton.heightAnchor.constraint(equalToConstant: 64),
            shutterButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            shutterButton.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -16),

            stack.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: shutterButton.topAnchor, constant: -16)
        ])
        updateControls()
    }

    // MARK: Actions

    @objc private func modeChanged() {
        mode = Mode(rawValue: modeControl.selectedSegmentIndex) ?? .auto
        switch mode {
        case .auto: camera.setAuto()
        case .shutter, .iso: applyExposure()
        case .focus: camera.setManualFocus(position: focusPosition)
        case .wb: camera.setWhiteBalance(kelvin: kelvin)
        }
        updateControls()
    }

    @objc private func sliderChanged() {
        let t = Double(slider.value)
        switch mode {
        case .auto: break
        case .shutter: shutterSlider = t; applyExposure()
        case .iso: isoSlider = t; applyExposure()
        case .focus: focusPosition = Float(t); camera.setManualFocus(position: focusPosition)
        case .wb: kelvin = Float(2500 + t * 7500); camera.setWhiteBalance(kelvin: kelvin)
        }
        updateValueLabel()
    }

    @objc private func cycleLook() {
        lookIndex = (lookIndex + 1) % FilmLookParams.presets.count
        updateControls()
    }

    @objc private func shutterTapped() {
        camera.capturePhoto()
    }

    // MARK: State to UI

    private func applyExposure() {
        guard capabilities.maxISO > 0 else { return }
        let seconds = ExposureMath.shutterSeconds(slider: shutterSlider,
                                                  min: capabilities.minShutter,
                                                  max: min(capabilities.maxShutter, 1.0 / 3))
        let iso = ExposureMath.iso(slider: isoSlider,
                                   min: Double(capabilities.minISO),
                                   max: Double(capabilities.maxISO))
        camera.setManualExposure(shutterSeconds: seconds, iso: Float(iso))
    }

    private func updateControls() {
        lookButton.setTitle("Look: \(currentLook.name)", for: .normal)
        slider.isHidden = (mode == .auto)
        switch mode {
        case .auto: break
        case .shutter: slider.value = Float(shutterSlider)
        case .iso: slider.value = Float(isoSlider)
        case .focus: slider.value = focusPosition
        case .wb: slider.value = (kelvin - 2500) / 7500
        }
        // Disable segments the hardware cannot do.
        modeControl.setEnabled(capabilities.supportsManualFocus || capabilities.maxISO == 0, forSegmentAt: Mode.focus.rawValue)
        modeControl.setEnabled(capabilities.supportsLockedWhiteBalance || capabilities.maxISO == 0, forSegmentAt: Mode.wb.rawValue)
        updateValueLabel()
    }

    private func updateValueLabel() {
        switch mode {
        case .auto:
            valueLabel.text = "Auto"
        case .shutter:
            let s = ExposureMath.shutterSeconds(slider: shutterSlider,
                                                min: capabilities.minShutter,
                                                max: min(capabilities.maxShutter, 1.0 / 3))
            valueLabel.text = ExposureMath.shutterLabel(s)
        case .iso:
            let iso = ExposureMath.iso(slider: isoSlider,
                                       min: Double(capabilities.minISO),
                                       max: Double(capabilities.maxISO))
            valueLabel.text = "ISO \(Int(iso.rounded()))"
        case .focus:
            valueLabel.text = String(format: "Focus %.2f", focusPosition)
        case .wb:
            valueLabel.text = "\(Int(kelvin))K"
        }
    }

    private func showStatus(_ text: String) {
        statusLabel.text = text
    }
}

// MARK: - CameraServiceDelegate

extension CameraViewController: CameraServiceDelegate {

    func cameraService(_ service: CameraService, didCapturePhoto data: Data) {
        let edit = PhotoEdit(lookName: currentLook.name, strength: 1, aspect: .fourThree, date: Date())
        processingQueue.async {
            guard let output = self.processor.develop(data, edit: edit) else {
                DispatchQueue.main.async { self.showStatus("Processing failed") }
                return
            }
            PhotoSaver.save(jpegData: output) { error in
                self.showStatus(error == nil ? "Saved" : "Save failed: \(error!.localizedDescription)")
            }
        }
    }

    func cameraService(_ service: CameraService, didFail error: Error) {
        showStatus(error.localizedDescription)
    }
}

// MARK: - Preview view

private final class PreviewView: UIView {
    override class var layerClass: AnyClass { return AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { return layer as! AVCaptureVideoPreviewLayer }
}
