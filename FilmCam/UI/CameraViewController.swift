import AVFoundation
import FilmCamCore
import UIKit

/// The camera screen, like a darkroom table: the picture as a print, a strip of films, and the shutter.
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
    /// Whether the manual controls are in place of the film strip.
    private var isAdjusting = false {
        didSet { showPanels() }
    }
    private var metered = Exposure(seconds: 1.0 / 60, iso: 100)
    private var meterError: Float = 0
    private var biasAtPanStart: Float = 0
    /// Where the user last tapped in the picture, for the lessons.
    private var lastFocus: CGPoint?
    /// Frames to wait before the film strip gets new previews; nil when it has them.
    private var framesUntilPreviews: Int?
    private var tilt: Double?
    private var countdown: Timer?
    private var isCapturing = false
    private var isLocked = false {
        didSet { showRestingStatus() }
    }

    // MARK: Views

    private let sheet = PaperView()
    private let preview = PreviewView()
    private lazy var print = PrintView(content: preview, area: CGRect(x: 16, y: 64, width: 382, height: 448))
    private let strip = FilmStrip()
    private let panel = AdjustPanel()
    private let reticle = UIView(frame: CGRect(x: 0, y: 0, width: 72, height: 72))
    private let status = Theme.label(15)
    private let countdownLabel = Theme.label(120)

    private lazy var flashButton = Theme.button("Flash", target: self, action: #selector(flashTapped))
    private lazy var learnButton = Theme.button("Learn", target: self, action: #selector(learnTapped))
    /// The film's name; a tap shows the slider for its strength.
    private lazy var filmButton = Theme.button("", target: self, action: #selector(filmTapped))
    private lazy var strength = Theme.slider(target: self, action: #selector(strengthChanged))
    private let strengthBar = UIView()
    private lazy var timerPill = Theme.pill("Timer", target: self, action: #selector(timerTapped))
    private lazy var shapePill = Theme.pill("Shape", target: self, action: #selector(shapeTapped))
    private lazy var gridPill = Theme.pill("Grid", target: self, action: #selector(gridTapped))
    private lazy var flipPill = Theme.pill("Flip", target: self, action: #selector(flipTapped))
    private let pills = UIView()
    /// The task of the current lesson, at the top of the print. A tap opens the lesson.
    private lazy var taskButton = Theme.button("", size: 14, target: self, action: #selector(taskTapped))
    private lazy var stopLessonButton = Theme.button("End", size: 14, target: self, action: #selector(stopLesson))
    private lazy var thumbnail = Theme.button("", target: self, action: #selector(thumbnailTapped))
    private lazy var shutterButton = Theme.button("", target: self, action: #selector(shutterTapped))
    private lazy var adjustButton = Theme.pill("Adjust", size: 16, target: self, action: #selector(adjustTapped))

    override var prefersStatusBarHidden: Bool { return true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { return .portrait }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.paper
        layOut()
        addGestures()
        camera.delegate = self
        volumeShutter.onPress = { [weak self] in self?.shutterTapped() }
        strip.onSelect = { [weak self] name in self?.choose(film: name) }
        strip.onToggleFavorite = { [weak self] name in
            guard let self = self else { return }
            self.settings.toggleFavorite(name)
            self.strip.show(settings: self.settings)
        }
        panel.onMode = { [weak self] mode in
            guard let self = self else { return }
            self.change { $0.select(mode, metered: self.metered) }
        }
        panel.onSetting = { [weak self] setting in self?.change { $0.select(setting) } }
        panel.onDrag = { [weak self] amount in
            guard let self = self, let limits = self.capabilities?.exposure else { return }
            self.change { $0.adjust(by: amount, metered: self.metered, limits: limits) }
        }
        panel.onAutomatic = { [weak self] in
            guard let self = self else { return }
            self.change { $0.reset(metered: self.metered) }
        }
        showLooks()
        showSettings()
        showTask()
        showPanels()

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(becameActive), name: UIApplication.didBecomeActiveNotification,
                           object: nil)
        center.addObserver(self, selector: #selector(resignedActive), name: UIApplication.willResignActiveNotification,
                           object: nil)
        askForCamera()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        sheet.fit(in: view.safeAreaLayoutGuide.layoutFrame)
        // The sheet is scaled: draw no more pixels than end up on the screen.
        preview.contentScaleFactor = UIScreen.main.scale * sheet.scale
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
                self.flashButton.isEnabled = capabilities.hasFlash
                self.shutterButton.isEnabled = true
                self.camera.start()
                self.framesUntilPreviews = 5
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

    @objc private func adjustTapped() {
        strengthBar.isHidden = true
        isAdjusting.toggle()
    }

    @objc private func filmTapped() {
        strengthBar.isHidden = !strengthBar.isHidden || settings.look == .original
    }

    @objc private func strengthChanged() {
        settings.lookStrength = Double(strength.value)
        showSettings()
    }

    /// A newly chosen film starts at full strength; the chosen one again shows its strength.
    private func choose(film name: String) {
        if name == settings.look.name { return filmTapped() }
        settings.lookName = name
        settings.lookStrength = 1
        strengthBar.isHidden = true
        strip.select(name)
        showSettings()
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
        // What the task or the tip sets should be in sight.
        isAdjusting = setup.mode != .auto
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
        showPanels()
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
        strengthBar.isHidden = true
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
        strip.show(settings: settings)
        strip.select(settings.look.name)
    }

    private func showSettings() {
        flashButton.isSelected = settings.flash != .off
        flashButton.setTitle(["off": "Flash", "auto": "Flash auto", "on": "Flash on"][settings.flash.rawValue],
                             for: .normal)
        timerPill.isSelected = settings.timer != .off
        timerPill.setTitle(settings.timer == .off ? "Timer" : "\(settings.timer.rawValue) s", for: .normal)
        shapePill.setTitle(settings.aspect.rawValue, for: .normal)
        shapePill.accessibilityLabel = "Shape \(settings.aspect.rawValue)"
        gridPill.isSelected = settings.showsGrid
        filmButton.setTitle(settings.look.name, for: .normal)
        filmButton.accessibilityLabel = "Film"
        filmButton.accessibilityValue = settings.look.name
        strength.value = Float(settings.lookStrength)
        preview.look = settings.look.scaled(by: settings.lookStrength)
        preview.aspect = settings.aspect
        preview.showsGrid = settings.showsGrid
        fitPrint()
        showControls()
    }

    private func showControls() {
        panel.show(controls, metered: metered, error: meterError, limits: capabilities?.exposure)
        // So that a setting made by hand is not forgotten once the controls are closed.
        adjustButton.isSelected = controls.mode != .auto || controls.bias != 0
            || controls.manual.kelvin != nil || controls.manual.focus != nil
    }

    /// The camera's frames are 3:4; the print takes the shape of what is kept of them, below a lesson's task.
    private func fitPrint() {
        let top: CGFloat = learning.task == nil ? 64 : 112
        print.area = CGRect(x: 16, y: top, width: 382, height: 512 - top)
        print.fit(shape: settings.aspect.crop(CGSize(width: 3, height: 4)).size)
    }

    private func showPanels() {
        panel.isHidden = !isAdjusting
        strip.isHidden = isAdjusting
        // The controls of Adjust take the place of the top row, so that nothing lies on the picture.
        pills.isHidden = !isAdjusting
        for button in [flashButton, filmButton, learnButton] { button.isHidden = isAdjusting }
        fitPrint()
        adjustButton.setTitle(isAdjusting ? "Done" : "Adjust", for: .normal)
    }

    /// Counts frames rather than time: on a slow start the first one can take seconds.
    private func refreshPreviewsIfDue() {
        guard let frames = framesUntilPreviews, let picture = preview.lastPicture else { return }
        guard frames == 0 else { return framesUntilPreviews = frames - 1 }
        framesUntilPreviews = nil
        darkroom.samples(of: picture) { [weak self] in self?.strip.show(samples: $0) }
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

    /// Positions on the 414 x 736 sheet, see `PaperView`.
    private func layOut() {
        view.addSubview(sheet)
        flashButton.contentHorizontalAlignment = .left
        learnButton.contentHorizontalAlignment = .right
        sheet.add(flashButton, x: 16, y: 10, width: 100, height: 48)
        filmButton.titleLabel?.font = UIFont(name: "Georgia-Bold", size: 21)
        sheet.add(filmButton, x: 118, y: 10, width: 178, height: 48)
        sheet.add(learnButton, x: 298, y: 10, width: 100, height: 48)
        sheet.addSubview(print)
        sheet.add(strip, x: 0, y: 522, width: 414, height: FilmStrip.height)
        sheet.add(panel, x: 16, y: 514, width: 382, height: AdjustPanel.height)

        thumbnail.imageView?.contentMode = .scaleAspectFill
        thumbnail.contentHorizontalAlignment = .fill
        thumbnail.contentVerticalAlignment = .fill
        thumbnail.clipsToBounds = true
        thumbnail.backgroundColor = Theme.ink.withAlphaComponent(0.2)
        thumbnail.layer.borderColor = UIColor.white.cgColor
        thumbnail.layer.borderWidth = 3
        thumbnail.accessibilityLabel = "Last photo"
        thumbnail.isEnabled = false
        sheet.add(thumbnail, x: 24, y: 674, width: 52, height: 52)
        shutterButton.backgroundColor = Theme.accent
        shutterButton.layer.cornerRadius = 30
        shutterButton.layer.borderColor = Theme.ink.cgColor
        shutterButton.layer.borderWidth = 2
        shutterButton.accessibilityLabel = "Take photo"
        shutterButton.isEnabled = false
        sheet.add(shutterButton, x: 177, y: 670, width: 60, height: 60)
        sheet.add(adjustButton, x: 308, y: 678, width: 90, height: 44)

        reticle.layer.borderColor = Theme.accent.cgColor
        reticle.layer.borderWidth = 1.5
        reticle.isHidden = true
        reticle.isUserInteractionEnabled = false
        preview.addSubview(reticle)
        for (index, pill) in [flipPill, timerPill, shapePill, gridPill].enumerated() {
            pills.add(pill, x: CGFloat(index) * 91, y: 0, width: 84, height: 40)
        }
        sheet.add(pills, x: 28, y: 14, width: 357, height: 40)
        sheet.add(status, x: 60, y: 176, width: 294, height: 60)
        sheet.add(countdownLabel, x: 60, y: 230, width: 294, height: 160)
        taskButton.titleLabel?.numberOfLines = 2
        taskButton.setTitleColor(.white, for: .normal)
        taskButton.contentHorizontalAlignment = .left
        taskButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 58)
        taskButton.backgroundColor = UIColor(white: 0, alpha: 0.72)
        sheet.add(taskButton, x: 16, y: 60, width: 382, height: 46)
        stopLessonButton.setTitleColor(Theme.accent, for: .normal)
        stopLessonButton.accessibilityLabel = "End lesson"
        sheet.add(stopLessonButton, x: 344, y: 60, width: 54, height: 46)
        strengthBar.backgroundColor = Theme.paper.withAlphaComponent(0.92)
        strengthBar.layer.cornerRadius = 22
        strengthBar.isHidden = true
        strengthBar.add(strength, x: 18, y: 6, width: 306, height: 32)
        sheet.add(strengthBar, x: 36, y: 456, width: 342, height: 44)
    }
}

// MARK: - CameraServiceDelegate

extension CameraViewController: CameraServiceDelegate {

    func cameraService(_ service: CameraService, didOutput frame: CVPixelBuffer) {
        DispatchQueue.main.async {
            self.preview.show(frame)
            self.refreshPreviewsIfDue()
        }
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
            self?.framesUntilPreviews = 5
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
