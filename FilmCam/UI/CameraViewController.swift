import AVFoundation
import FilmCamCore
import UIKit

/// The camera screen: a drawn camera body around the live picture.
final class CameraViewController: UIViewController {

    private static let settingsKey = "settings"
    private static let learningKey = "learning"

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
    private var learning = LearnProgress(data: UserDefaults.standard.data(forKey: learningKey)) {
        didSet {
            UserDefaults.standard.set(learning.data, forKey: CameraViewController.learningKey)
            showTask()
        }
    }
    /// nil until the camera is set up.
    private var capabilities: DeviceCapabilities?
    private var position = AVCaptureDevice.Position.back
    private var zoom: CGFloat = 1
    private var controls = CameraControls()
    /// Whether the ruler is open.
    private var isAdjusting = false {
        didSet { showControls() }
    }
    private var metered = Exposure(seconds: 1.0 / 60, iso: 100)
    private var meterError: Float = 0
    private var biasAtPanStart: Float = 0
    /// Where the user last tapped in the picture, for the lessons.
    private var lastFocus: CGPoint?
    private var tilt: Double?
    private var countdown: Timer?
    private var isCapturing = false
    private var isLocked = false {
        didSet { showRestingStatus() }
    }

    // MARK: Views

    private let body = CameraBody(artwork: "body")
    private let preview = PreviewView()
    private let modeSwitch = ModeSwitch()
    private let display = StatusDisplay()
    private let ruler = Ruler()
    /// Timer, shape, grid and full screen, behind MORE.
    private let morePanel = UIView()
    /// Behind the picture when it covers the top plate.
    private let cover = UIView()
    private let reticle = UIView(frame: CGRect(x: 0, y: 0, width: 72, height: 72))
    private let status = Theme.label(15)
    private let countdownLabel = Theme.label(120)

    private lazy var flashKey = Theme.button("FLASH", size: 14, target: self, action: #selector(flashTapped))
    private lazy var timerKey = Theme.button("TIMER", size: 15, target: self, action: #selector(timerTapped))
    private lazy var shapeKey = Theme.button("SHAPE", size: 15, target: self, action: #selector(shapeTapped))
    private lazy var gridKey = Theme.button("GRID", size: 15, target: self, action: #selector(gridTapped))
    private lazy var flipKey = Theme.button("FLIP", size: 14, target: self, action: #selector(flipTapped))
    private lazy var fullKey = Theme.button("FULL", size: 15, target: self, action: #selector(fullTapped))
    private lazy var moreKey = Theme.button("MORE", size: 14, target: self, action: #selector(moreTapped))
    private lazy var learnKey = Theme.button("LEARN", size: 14, target: self, action: #selector(learnTapped))
    /// The task of the current lesson, at the foot of the picture. A tap opens the lesson.
    private lazy var taskButton = Theme.button("", size: 13, target: self, action: #selector(taskTapped))
    private lazy var stopLessonButton = Theme.button("END", size: 11, target: self, action: #selector(stopLesson))
    private lazy var bodyButton = Theme.button("BODY", size: 13, target: self, action: #selector(fullTapped))
    private lazy var filmButton = Theme.button("", target: self, action: #selector(filmTapped))
    private lazy var thumbnail = Theme.button("", target: self, action: #selector(thumbnailTapped))
    private lazy var shutterButton = Theme.button("", target: self, action: #selector(shutterTapped))
    private lazy var lookPicker = LookPicker(button: Theme.button("CLOSE", target: self, action: #selector(filmTapped)))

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
        modeSwitch.onSelect = { [weak self] mode in
            guard let self = self else { return }
            self.change { $0.select(mode, metered: self.metered) }
            self.isAdjusting = mode != .auto
        }
        display.onTap = { [weak self] setting in
            guard let self = self else { return }
            self.change { $0.select(setting) }
            // An automatic value cannot be changed: nothing opens.
            self.isAdjusting = self.controls.selected == setting
        }
        ruler.onDrag = { [weak self] amount in
            guard let self = self, let limits = self.capabilities?.exposure else { return }
            self.change { $0.adjust(by: amount, metered: self.metered, limits: limits) }
        }
        ruler.onAutomatic = { [weak self] in
            guard let self = self else { return }
            self.change { $0.reset(metered: self.metered) }
            self.isAdjusting = false
        }
        ruler.onDone = { [weak self] in self?.isAdjusting = false }
        showLooks()
        showSettings()
        showTask()

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(becameActive), name: UIApplication.didBecomeActiveNotification,
                           object: nil)
        center.addObserver(self, selector: #selector(resignedActive), name: UIApplication.willResignActiveNotification,
                           object: nil)
        askForCamera()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        body.fit(in: view.safeAreaLayoutGuide.layoutFrame)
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
                self.controls = CameraControls()
                self.isAdjusting = false
                self.reticle.isHidden = true
                self.isLocked = false
                self.showControls()
                self.flashKey.isEnabled = capabilities.hasFlash
                self.shutterButton.isEnabled = true
                self.camera.start()
            case .failure(let error):
                self.status.text = error.localizedDescription
            }
        }
    }

    /// Changes the mode, a value or the brightness, and tells the camera.
    private func change(_ body: (inout CameraControls) -> Void) {
        let old = controls
        body(&controls)
        if controls.manual != old.manual { camera.apply(controls.manual) }
        if controls.bias != old.bias { camera.setBias(controls.bias) }
        showControls()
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

    @objc private func shapeTapped() {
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

    @objc private func moreTapped() {
        morePanel.isHidden.toggle()
        moreKey.isSelected = !morePanel.isHidden
    }

    @objc private func filmTapped() {
        lookPicker.isHidden.toggle()
        morePanel.isHidden = true
        moreKey.isSelected = false
    }

    /// The picture over the whole width, or inside the camera body.
    @objc private func fullTapped() {
        morePanel.isHidden = true
        moreKey.isSelected = false
        cover.isHidden.toggle()
        bodyButton.isHidden = cover.isHidden
        reticle.isHidden = true
        placePreview()
    }

    @objc private func thumbnailTapped() {
        let review = ReviewViewController(darkroom: darkroom, settings: settings)
        review.modalPresentationStyle = .fullScreen
        present(review, animated: true)
    }

    // MARK: Learning

    @objc private func learnTapped() {
        show(LearnViewController(progress: learning, darkroom: darkroom, choose: { [weak self] in self?.follow($0) }))
    }

    @objc private func taskTapped() {
        if let lesson = learning.current { show(page(for: lesson)) }
    }

    @objc private func stopLesson() { learning.stop() }

    private func page(for lesson: Lesson) -> UIViewController {
        return ManualPageViewController(lesson: lesson, progress: learning, darkroom: darkroom,
                                        choose: { [weak self] in self?.follow($0) })
    }

    private func show(_ page: UIViewController) {
        present(ManualNavigationController(rootViewController: page), animated: true)
    }

    /// Back from the manual with something to try.
    private func follow(_ choice: ManualChoice) {
        dismiss(animated: true)
        let setup: CameraSetup
        switch choice {
        case .lesson(let lesson):
            learning.start(lesson)
            setup = lesson.setup
        case .situation(let situation):
            learning.stop()
            setup = situation.setup
        }
        settings.setUp(setup)
        showLooks()
        showSettings()
        change { $0.setUp(setup, metered: metered) }
    }

    /// Checks a new photo against the task of the current lesson.
    private func check(_ shot: Shot) {
        let lesson = learning.current
        switch learning.add(shot) {
        case .noLesson, .accepted: break
        case .notYet:
            // The task line still shows what to do.
            status.text = "Not yet: look at the task below"
            taskButton.alpha = 0.2
            UIView.animate(withDuration: 0.5) { self.taskButton.alpha = 1 }
        case .finished:
            if let lesson = lesson, presentedViewController == nil { show(page(for: lesson)) }
        }
    }

    private func showTask() {
        taskButton.setTitle(learning.task, for: .normal)
        taskButton.isHidden = learning.task == nil
        stopLessonButton.isHidden = learning.task == nil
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
        lastFocus = position
        camera.focus(at: preview.sensorPoint(position, mirrored: self.position == .front), lock: lock)
        change { $0.bias = 0 }
        isLocked = lock

        reticle.center = point
        reticle.isHidden = false
        reticle.alpha = 1
        reticle.transform = CGAffineTransform(scaleX: 1.4, y: 1.4)
        UIView.animate(withDuration: 0.2) { self.reticle.transform = .identity }
        if !lock { UIView.animate(withDuration: 0.4, delay: 1.5, animations: { self.reticle.alpha = 0 }) }
    }

    @objc private func previewDragged(_ gesture: UIPanGestureRecognizer) {
        if gesture.state == .began { biasAtPanStart = controls.bias }
        let up = -gesture.translation(in: preview).y / preview.pictureRect.height
        change { $0.bias = ExposureControl.bias(start: biasAtPanStart, dragUp: Float(up)) }
        status.text = ExposureControl.biasLabel(controls.bias)
        if gesture.state == .ended || gesture.state == .cancelled { showRestingStatus() }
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

    private func showLooks() {
        lookPicker.show(settings: settings)
        lookPicker.select(settings.look.name, strength: settings.lookStrength)
    }

    private func showSettings() {
        flashKey.isSelected = settings.flash != .off
        flashKey.setTitle(["off": "FLASH", "auto": "FLASH A", "on": "FLASH ON"][settings.flash.rawValue], for: .normal)
        timerKey.isSelected = settings.timer != .off
        timerKey.setTitle(settings.timer == .off ? "TIMER" : "TIMER \(settings.timer.rawValue) s", for: .normal)
        shapeKey.setTitle("SHAPE \(settings.aspect.rawValue)", for: .normal)
        gridKey.isSelected = settings.showsGrid
        filmButton.setImage(UIImage(named: settings.look.name), for: .normal)
        filmButton.accessibilityValue = settings.look.name
        preview.look = settings.look.scaled(by: settings.lookStrength)
        preview.aspect = settings.aspect
        preview.showsGrid = settings.showsGrid
        showControls()
    }

    private func showControls() {
        modeSwitch.show(controls.mode)
        let value = display.show(controls, metered: metered, error: meterError, isAdjusting: isAdjusting)
        ruler.isHidden = !isAdjusting
        guard isAdjusting, let limits = capabilities?.exposure else { return }
        ruler.show(position: controls.position(metered: metered, limits: limits), value: value)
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

    /// Positions are those of the artwork, art/camera.html.
    private func layOut() {
        view.addSubview(body)
        for (key, x) in [(flashKey, 8), (flipKey, 76), (moreKey, 182), (learnKey, 250)] {
            // Taller than the drawn key, to be easy to hit.
            body.add(key, x: CGFloat(x), y: 0, width: 62, height: 42)
        }
        body.add(display, x: 10, y: 43, width: 300, height: 36)
        body.add(modeSwitch, x: 17, y: 430, width: 286, height: 40)

        cover.backgroundColor = .black
        cover.isHidden = true
        body.add(cover, x: 0, y: 0, width: 320, height: 424)
        body.addSubview(preview)
        placePreview()
        bodyButton.isHidden = true
        bodyButton.titleLabel?.layer.shadowOpacity = 0.8
        body.add(bodyButton, x: 264, y: 12, width: 52, height: 44)

        thumbnail.imageView?.contentMode = .scaleAspectFill
        thumbnail.contentHorizontalAlignment = .fill
        thumbnail.contentVerticalAlignment = .fill
        thumbnail.clipsToBounds = true
        thumbnail.layer.cornerRadius = 6
        thumbnail.accessibilityLabel = "Last photo"
        thumbnail.isEnabled = false
        body.add(thumbnail, x: 18, y: 500, width: 56, height: 56)
        filmButton.accessibilityLabel = "Change film"
        filmButton.imageView?.contentMode = .scaleAspectFit
        body.add(filmButton, x: 245, y: 499, width: 58, height: 58)
        shutterButton.setImage(UIImage(named: "shutter"), for: .normal)
        shutterButton.accessibilityLabel = "Take photo"
        shutterButton.isEnabled = false
        body.add(shutterButton, x: 124, y: 492, width: 72, height: 72)

        reticle.layer.borderColor = Theme.accent.cgColor
        reticle.layer.borderWidth = 1
        reticle.isHidden = true
        reticle.isUserInteractionEnabled = false
        preview.addSubview(reticle)
        body.add(status, x: 40, y: 140, width: 240, height: 60)
        body.add(countdownLabel, x: 40, y: 180, width: 240, height: 160)
        taskButton.titleLabel?.numberOfLines = 2
        taskButton.contentHorizontalAlignment = .left
        taskButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 48)
        taskButton.backgroundColor = UIColor(white: 0, alpha: 0.7)
        body.add(taskButton, x: 22, y: 92, width: 276, height: 42)
        stopLessonButton.setTitleColor(Theme.accent, for: .normal)
        stopLessonButton.accessibilityLabel = "End lesson"
        body.add(stopLessonButton, x: 254, y: 92, width: 44, height: 42)
        ruler.isHidden = true
        body.add(ruler, x: 22, y: 362, width: 276, height: 56)
        morePanel.backgroundColor = UIColor(white: 0, alpha: 0.8)
        morePanel.layer.cornerRadius = 8
        morePanel.isHidden = true
        for (index, key) in [timerKey, shapeKey, gridKey, fullKey].enumerated() {
            morePanel.add(key, x: CGFloat(index % 2) * 136 + 4, y: CGFloat(index / 2) * 52 + 4, width: 132, height: 48)
        }
        body.add(morePanel, x: 22, y: 140, width: 276, height: 108)
        lookPicker.isHidden = true
        body.add(lookPicker, x: 0, y: 568 - LookPicker.height, width: 320, height: LookPicker.height)
    }

    private func placePreview() {
        preview.frame = cover.isHidden ? CGRect(x: 22, y: 92, width: 276, height: 326)
            : CGRect(x: 0, y: 0, width: 320, height: 424)
    }
}

// MARK: - CameraServiceDelegate

extension CameraViewController: CameraServiceDelegate {

    func cameraService(_ service: CameraService, didOutput frame: CVPixelBuffer) {
        DispatchQueue.main.async { self.preview.show(frame) }
    }

    func cameraService(_ service: CameraService, didMeter exposure: Exposure, error: Float) {
        metered = exposure
        meterError = error
        showControls()
    }

    func cameraService(_ service: CameraService, didFeelGravityX x: Double, y: Double) {
        tilt = CaptureOrientation.tilt(x: x, y: y)
        preview.showGravity(x: x, y: y)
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
        let exposure = Exposure(seconds: controls.manual.shutter ?? metered.seconds,
                                iso: controls.manual.iso ?? metered.iso)
        let (controls, meterError, focus, tilt) = (self.controls, self.meterError, lastFocus, self.tilt)
        darkroom.add(photo, edit: edit) { [weak self] kept, error in
            self?.updateThumbnail()
            self?.status.text = error.map { "Not saved to Photos: \($0.localizedDescription)" }
            guard let kept = kept else { return }
            self?.check(Shot(photoID: kept.id, date: edit.date, mode: controls.mode, exposure: exposure,
                             bias: controls.bias, kelvin: controls.manual.kelvin, meterError: meterError, focus: focus,
                             tilt: tilt, showsGrid: self?.settings.showsGrid ?? false, lookName: edit.lookName))
        }
    }

    func cameraService(_ service: CameraService, didFail error: Error) {
        isCapturing = false
        status.text = error.localizedDescription
    }
}
