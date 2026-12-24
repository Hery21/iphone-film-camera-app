import AVFoundation
import FilmCamCore
import UIKit

/// The camera screen: options on top, the viewfinder, then thumbnail, shutter and looks.
final class CameraViewController: UIViewController {

    private static let settingsKey = "settings"

    #if targetEnvironment(simulator)
    private let camera: CameraService = SimulatedCamera()
    #else
    private let camera = CameraService()
    #endif
    private let darkroom = Darkroom()
    private let volumeShutter = VolumeShutter()

    private var settings = CameraSettings(data: UserDefaults.standard.data(forKey: settingsKey)) {
        didSet { UserDefaults.standard.set(settings.data, forKey: CameraViewController.settingsKey) }
    }
    /// nil until the camera is set up.
    private var capabilities: DeviceCapabilities?
    private var position = AVCaptureDevice.Position.back
    private var zoom: CGFloat = 1
    private var bias: Float = 0
    private var biasAtPanStart: Float = 0
    private var countdown: Timer?
    private var isCapturing = false
    private var isLocked = false {
        didSet { showRestingStatus() }
    }

    // MARK: Views

    private let preview = PreviewView()
    private let reticle = UIView(frame: CGRect(x: 0, y: 0, width: 72, height: 72))
    private let status = Theme.label(14)
    private let countdownLabel = Theme.label(120)
    private let lookPicker = LookPicker()
    private let proPanel = ProPanel()

    private lazy var flashButton = Theme.button("", target: self, action: #selector(flashTapped))
    private lazy var timerButton = Theme.button("", target: self, action: #selector(timerTapped))
    private lazy var aspectButton = Theme.button("", target: self, action: #selector(aspectTapped))
    private lazy var gridButton = Theme.button("GRID", target: self, action: #selector(gridTapped))
    private lazy var proButton = Theme.button("PRO", target: self, action: #selector(proTapped))
    private lazy var flipButton = Theme.button("FLIP", target: self, action: #selector(flipTapped))
    private lazy var lookButton = Theme.button("", target: self, action: #selector(lookTapped))
    private lazy var thumbnail = Theme.button("", target: self, action: #selector(thumbnailTapped))
    private lazy var shutterButton = Theme.button("", target: self, action: #selector(shutterTapped))

    override var prefersStatusBarHidden: Bool { return true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { return .portrait }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        layOut()
        addGestures()
        camera.delegate = self
        volumeShutter.onPress = { [weak self] in self?.shutterTapped() }
        lookPicker.onChange = { [weak self] name, strength in
            self?.settings.lookName = name
            self?.settings.lookStrength = strength
            self?.showSettings()
        }
        lookPicker.onToggleFavorite = { [weak self] name in
            guard let self = self else { return }
            self.settings.toggleFavorite(name)
            self.lookPicker.show(settings: self.settings)
        }
        proPanel.onChange = { [weak self] controls in self?.camera.apply(controls) }
        lookPicker.show(settings: settings)
        lookPicker.select(settings.look.name, strength: settings.lookStrength)
        showSettings()

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(becameActive), name: UIApplication.didBecomeActiveNotification,
                           object: nil)
        center.addObserver(self, selector: #selector(resignedActive), name: UIApplication.willResignActiveNotification,
                           object: nil)
        askForCamera()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if capabilities != nil { camera.start() }
        volumeShutter.start(in: view)
        updateThumbnail()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        cancelCountdown()
        volumeShutter.stop()
        camera.stop()
    }

    @objc private func becameActive() {
        if presentedViewController == nil { volumeShutter.start(in: view) }
    }

    @objc private func resignedActive() {
        cancelCountdown()
        volumeShutter.stop()
        // A photo that was interrupted never reports back.
        isCapturing = false
    }

    // MARK: Camera

    private func askForCamera() {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                if granted {
                    self.configureCamera()
                } else {
                    self.status.text = "FilmCam may not use the camera.\nAllow it in Settings > FilmCam."
                }
            }
        }
    }

    private func configureCamera() {
        shutterButton.isEnabled = false
        camera.configure(position: position) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let capabilities):
                self.capabilities = capabilities
                self.zoom = 1
                self.bias = 0
                self.reticle.isHidden = true
                self.isLocked = false
                self.proPanel.reset(for: capabilities)
                self.flashButton.isEnabled = capabilities.hasFlash
                self.shutterButton.isEnabled = true
                self.camera.start()
            case .failure(let error):
                self.status.text = error.localizedDescription
            }
        }
    }

    private func capture() {
        guard capabilities != nil, !isCapturing else { return }
        isCapturing = true
        camera.capturePhoto(flash: settings.flash)
    }

    // MARK: Actions

    @objc private func shutterTapped() {
        if countdown != nil { return cancelCountdown() }
        guard settings.timer != .off else { return capture() }
        var left = settings.timer.rawValue
        countdownLabel.text = "\(left)"
        countdown = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            left -= 1
            self?.countdownLabel.text = "\(left)"
            guard left == 0 else { return }
            self?.cancelCountdown()
            self?.capture()
        }
    }

    private func cancelCountdown() {
        countdown?.invalidate()
        countdown = nil
        countdownLabel.text = nil
    }

    @objc private func flashTapped() {
        settings.flash = settings.flash.next
        showSettings()
    }

    @objc private func timerTapped() {
        cancelCountdown()
        settings.timer = settings.timer.next
        showSettings()
    }

    @objc private func aspectTapped() {
        settings.aspect = settings.aspect.next
        reticle.isHidden = true
        showSettings()
    }

    @objc private func gridTapped() {
        settings.showsGrid.toggle()
        showSettings()
    }

    @objc private func flipTapped() {
        cancelCountdown()
        position = position == .back ? .front : .back
        configureCamera()
    }

    @objc private func lookTapped() {
        proPanel.isHidden = true
        lookPicker.isHidden.toggle()
        showSettings()
        guard !lookPicker.isHidden, let picture = preview.lastPicture else { return }
        darkroom.samples(of: picture) { [weak self] in self?.lookPicker.show(samples: $0) }
    }

    /// Leaving Pro makes everything automatic again, so a hidden setting never spoils a photo.
    @objc private func proTapped() {
        lookPicker.isHidden = true
        proPanel.isHidden.toggle()
        if proPanel.isHidden { proPanel.resetToAutomatic() }
        showSettings()
    }

    @objc private func thumbnailTapped() {
        let review = ReviewViewController(darkroom: darkroom, settings: settings)
        review.modalPresentationStyle = .fullScreen
        present(review, animated: true)
    }

    // MARK: Gestures

    private func addGestures() {
        preview.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(previewTapped)))
        preview.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(previewHeld)))
        preview.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(previewDragged)))
        preview.addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(previewPinched)))
    }

    @objc private func previewTapped(_ gesture: UITapGestureRecognizer) { focus(gesture, lock: false) }

    @objc private func previewHeld(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { focus(gesture, lock: true) }
    }

    private func focus(_ gesture: UIGestureRecognizer, lock: Bool) {
        let point = gesture.location(in: preview)
        guard capabilities != nil, let position = preview.positionInPicture(point) else { return }
        camera.focus(at: preview.sensorPoint(position, mirrored: self.position == .front), lock: lock)
        setBias(0)
        isLocked = lock

        reticle.center = point
        reticle.isHidden = false
        reticle.alpha = 1
        reticle.transform = CGAffineTransform(scaleX: 1.4, y: 1.4)
        UIView.animate(withDuration: 0.2) { self.reticle.transform = .identity }
        if !lock { UIView.animate(withDuration: 0.4, delay: 1.5, animations: { self.reticle.alpha = 0 }) }
    }

    @objc private func previewDragged(_ gesture: UIPanGestureRecognizer) {
        if gesture.state == .began { biasAtPanStart = bias }
        let up = -gesture.translation(in: preview).y / preview.pictureRect.height
        setBias(ExposureControl.bias(start: biasAtPanStart, dragUp: Float(up)))
        status.text = ExposureControl.biasLabel(bias)
        if gesture.state == .ended || gesture.state == .cancelled { showRestingStatus() }
    }

    private func setBias(_ new: Float) {
        bias = new
        camera.setBias(new)
    }

    @objc private func previewPinched(_ gesture: UIPinchGestureRecognizer) {
        guard let capabilities = capabilities else { return }
        zoom = min(max(zoom * gesture.scale, 1), capabilities.maxZoom)
        gesture.scale = 1
        camera.setZoom(zoom)
        status.text = String(format: "%.1fx", Double(zoom))
        if gesture.state == .ended || gesture.state == .cancelled { showRestingStatus() }
    }

    // MARK: Display

    private func showRestingStatus() { status.text = isLocked ? "AE/AF LOCK" : nil }

    private func showSettings() {
        flashButton.setTitle("FLASH \(settings.flash.rawValue.uppercased())", for: .normal)
        flashButton.isSelected = settings.flash != .off
        timerButton.setTitle(settings.timer == .off ? "TIMER" : "\(settings.timer.rawValue) S", for: .normal)
        timerButton.isSelected = settings.timer != .off
        aspectButton.setTitle(settings.aspect.rawValue, for: .normal)
        gridButton.isSelected = settings.showsGrid
        proButton.isSelected = !proPanel.isHidden
        lookButton.setTitle(settings.look.name, for: .normal)
        lookButton.isSelected = !lookPicker.isHidden
        preview.look = settings.look.scaled(by: settings.lookStrength)
        preview.aspect = settings.aspect
        preview.showsGrid = settings.showsGrid
    }

    private func updateThumbnail() {
        darkroom.photos { [weak self] photos in
            guard let self = self else { return }
            self.thumbnail.isEnabled = !photos.isEmpty
            guard let newest = photos.first else { return self.thumbnail.setImage(nil, for: .normal) }
            self.darkroom.proof(of: newest, longSide: 160) { [weak self] in
                self?.thumbnail.setImage($0, for: .normal)
            }
        }
    }

    private func layOut() {
        let options = UIStackView(arrangedSubviews: [flashButton, timerButton, aspectButton, gridButton, proButton,
                                                     flipButton])
        options.distribution = .fillEqually
        options.spacing = 4

        reticle.layer.borderColor = Theme.accent.cgColor
        reticle.layer.borderWidth = 1
        reticle.isHidden = true
        reticle.isUserInteractionEnabled = false
        preview.addSubview(reticle)
        status.numberOfLines = 0
        status.layer.shadowOpacity = 0.8
        status.layer.shadowOffset = .zero
        countdownLabel.layer.shadowOpacity = 0.5
        lookPicker.isHidden = true
        proPanel.isHidden = true

        shutterButton.backgroundColor = .white
        shutterButton.layer.cornerRadius = 32
        shutterButton.layer.borderWidth = 4
        shutterButton.layer.borderColor = Theme.accent.cgColor
        shutterButton.accessibilityLabel = "Take photo"
        shutterButton.isEnabled = false
        thumbnail.imageView?.contentMode = .scaleAspectFill
        thumbnail.clipsToBounds = true
        thumbnail.layer.cornerRadius = 6
        thumbnail.backgroundColor = UIColor(white: 0.15, alpha: 1)
        thumbnail.accessibilityLabel = "Last photo"
        thumbnail.isEnabled = false
        lookButton.titleLabel?.numberOfLines = 2
        lookButton.titleLabel?.textAlignment = .center

        let guide = view.safeAreaLayoutGuide
        view.add(options, [
            options.topAnchor.constraint(equalTo: guide.topAnchor),
            options.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 8),
            options.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -8),
            options.heightAnchor.constraint(equalToConstant: 44)
        ])
        view.add(shutterButton, [
            shutterButton.centerXAnchor.constraint(equalTo: guide.centerXAnchor),
            shutterButton.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -16),
            shutterButton.widthAnchor.constraint(equalToConstant: 64),
            shutterButton.heightAnchor.constraint(equalToConstant: 64)
        ])
        view.add(preview, [
            preview.topAnchor.constraint(equalTo: options.bottomAnchor),
            preview.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            preview.bottomAnchor.constraint(equalTo: shutterButton.topAnchor, constant: -16)
        ])
        view.add(thumbnail, [
            thumbnail.centerYAnchor.constraint(equalTo: shutterButton.centerYAnchor),
            thumbnail.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 20),
            thumbnail.widthAnchor.constraint(equalToConstant: 52),
            thumbnail.heightAnchor.constraint(equalToConstant: 52)
        ])
        view.add(lookButton, [
            lookButton.centerYAnchor.constraint(equalTo: shutterButton.centerYAnchor),
            lookButton.leadingAnchor.constraint(equalTo: shutterButton.trailingAnchor, constant: 12),
            lookButton.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -12),
            lookButton.heightAnchor.constraint(equalToConstant: 52)
        ])
        for panel in [lookPicker, proPanel] {
            view.add(panel, [
                panel.leadingAnchor.constraint(equalTo: preview.leadingAnchor),
                panel.trailingAnchor.constraint(equalTo: preview.trailingAnchor),
                panel.bottomAnchor.constraint(equalTo: preview.bottomAnchor)
            ])
        }
        view.add(status, [
            status.topAnchor.constraint(equalTo: preview.topAnchor, constant: 12),
            status.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 24),
            status.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -24)
        ])
        view.add(countdownLabel, [
            countdownLabel.centerXAnchor.constraint(equalTo: preview.centerXAnchor),
            countdownLabel.centerYAnchor.constraint(equalTo: preview.centerYAnchor)
        ])
    }
}

// MARK: - CameraServiceDelegate

extension CameraViewController: CameraServiceDelegate {

    func cameraService(_ service: CameraService, didOutput frame: CVPixelBuffer) {
        DispatchQueue.main.async { self.preview.show(frame) }
    }

    func cameraService(_ service: CameraService, didMeter exposure: Exposure) {
        proPanel.show(metered: exposure)
    }

    func cameraServiceWillCapture(_ service: CameraService) {
        // The 5s has no Taptic Engine, so the blink is its only feedback besides the sound.
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        preview.alpha = 0
        UIView.animate(withDuration: 0.25) { self.preview.alpha = 1 }
    }

    func cameraService(_ service: CameraService, didCapture photo: Data) {
        isCapturing = false
        let edit = PhotoEdit(lookName: settings.look.name, strength: settings.lookStrength, aspect: settings.aspect,
                             date: Date())
        darkroom.add(photo, edit: edit) { [weak self] error in
            self?.updateThumbnail()
            self?.status.text = error.map { "Not saved to Photos: \($0.localizedDescription)" }
        }
    }

    func cameraService(_ service: CameraService, didFail error: Error) {
        isCapturing = false
        status.text = error.localizedDescription
    }
}
