import AVFoundation
import FilmCamCore
import UIKit

/// The camera screen, an instant camera: viewfinder in the leatherette, film and modes on the cream body below.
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
    /// Waits for the camera to have flipped.
    private var pendingSetup: CameraSetup?
    private var zoom: CGFloat = 1
    private var controls = CameraControls()
    /// Whether the manual controls are in place of the film strip.
    private var isAdjusting = false {
        didSet { showPanels() }
    }
    private var metered = Reading(exposure: Exposure(seconds: 1.0 / 60, iso: 100))
    private var meterError: Float = 0
    private let newFrame = Latest<CVPixelBuffer>()
    private var biasAtPanStart: Float = 0
    /// Where the user last tapped in the picture, for the lessons.
    private var lastFocus: CGPoint?
    /// Whether the drawer's previews still show an earlier scene.
    private var previewsAreOld = true
    private var tilt: Double?
    private var countdown: Timer?
    private var isCapturing = false
    private var isLocked = false {
        didSet { showRestingStatus() }
    }

    // MARK: Views

    private let sheet = PaperView()
    /// The cream lower part of the camera.
    private let body = UIView()
    /// The black surround of the viewfinder, as large as the picture.
    private let finder = UIView()
    private let preview = PreviewView()
    private let lens = UIImageView(image: UIImage(named: "lens"))
    private let filmBar = FilmBar()
    private let modeSwitch = ModeSwitch()
    private let panel = AdjustPanel()
    private let drawer = FilmDrawer()
    private let reticle = UIView(frame: CGRect(x: 0, y: 0, width: 72, height: 72))
    private let status = Theme.label(15)
    private let countdownLabel = Theme.label(120)

    private lazy var flipButton = Theme.button("⟲", size: 24, color: .white, target: self, action: #selector(flipTapped))
    private lazy var flashButton = Theme.button("", size: 13, target: self, action: #selector(flashTapped))
    private lazy var timerKey = Theme.key("Timer", dark: false, size: 14, target: self, action: #selector(timerTapped))
    private lazy var shapeKey = Theme.key("Shape", dark: false, size: 14, target: self, action: #selector(shapeTapped))
    private lazy var gridKey = Theme.key("Grid", dark: false, size: 14, target: self, action: #selector(gridTapped))
    private lazy var viewKey = Theme.key("", dark: false, size: 14, target: self, action: #selector(viewTapped))
    /// The task of the current lesson, above the viewfinder. A tap opens the lesson.
    private lazy var taskButton = Theme.key("", dark: false, size: 14, target: self, action: #selector(taskTapped))
    private lazy var stopLessonButton = Theme.key("End", dark: true, size: 13, target: self,
                                                  action: #selector(stopLesson))
    private lazy var thumbnail = Theme.button("", target: self, action: #selector(thumbnailTapped))
    private lazy var shutterButton = Theme.button("", target: self, action: #selector(shutterTapped))
    private lazy var learnButton = Theme.key("Learn", dark: true, size: 14, target: self,
                                             action: #selector(learnTapped))

    override var prefersStatusBarHidden: Bool { return true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { return .portrait }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.ink
        layOut()
        addGestures()
        camera.delegate = self
        volumeShutter.onPress = { [weak self] in self?.shutterTapped() }
        filmBar.onStep = { [weak self] step in self?.stepFilm(step) }
        filmBar.onOpen = { [weak self] in self?.openDrawer() }
        drawer.onSelect = { [weak self] name in
            self?.choose(film: name)
            self?.drawer.isHidden = true
        }
        drawer.onStrength = { [weak self] strength in
            self?.settings.lookStrength = strength
            self?.showSettings()
        }
        drawer.onToggleFavorite = { [weak self] name in
            guard let self = self else { return }
            self.settings.toggleFavorite(name)
            self.showLooks()
        }
        modeSwitch.onSelect = { [weak self] mode in
            guard let self = self else { return }
            self.drawer.isHidden = true
            self.change { $0.select(mode, metered: self.metered) }
            // Choosing S, ISO or M is choosing to set something.
            if mode != .auto { return self.isAdjusting = true }
            // Focus and exposure held by a long press are let go too.
            self.camera.unlock()
            self.isLocked = false
            self.reticle.isHidden = true
        }
        modeSwitch.onAdjust = { [weak self] in
            guard let self = self else { return }
            self.drawer.isHidden = true
            self.isAdjusting.toggle()
        }
        panel.onSetting = { [weak self] setting in self?.change { $0.select(setting) } }
        panel.onDrag = { [weak self] amount in
            guard let self = self, let limits = self.capabilities?.exposure else { return }
            self.change { $0.adjust(by: amount, metered: self.metered, limits: limits) }
        }
        panel.onAutomatic = { [weak self] in
            guard let self = self else { return }
            self.change { $0.reset() }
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
        preview.fullScale = UIScreen.main.scale * sheet.scale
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
                self.previewsAreOld = true
                if let setup = self.pendingSetup { self.apply(setup) }
                self.pendingSetup = nil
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
        drawer.isHidden = true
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

    @objc private func viewTapped() {
        settings.toggleFullView()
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

    /// Through the films in the drawer's order, round and round.
    private func stepFilm(_ step: Int) {
        let looks = settings.orderedLooks
        let index = looks.firstIndex { $0.name == settings.look.name } ?? 0
        choose(film: looks[(index + step + looks.count) % looks.count].name)
    }

    /// A newly chosen film starts at full strength.
    private func choose(film name: String) {
        guard name != settings.look.name else { return }
        settings.lookName = name
        settings.lookStrength = 1
        showSettings()
        drawer.select(name, strength: 1)
    }

    private func openDrawer() {
        guard drawer.isHidden else { return drawer.isHidden = true }
        drawer.isHidden = false
        drawer.select(settings.look.name, strength: settings.lookStrength)
        // Drawn only when asked for: eighteen previews are work for an old phone.
        guard previewsAreOld, let picture = preview.lastPicture else { return }
        previewsAreOld = false
        drawer.clearSamples()
        darkroom.samples(of: picture) { [weak self] name, sample in self?.drawer.show(sample: sample, of: name) }
    }

    @objc private func thumbnailTapped() {
        drawer.isHidden = true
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
        drawer.isHidden = true
        showLooks()
        showSettings()
        if let front = setup.frontCamera, front != (position == .front) {
            // The other camera starts afresh: set it once it is there.
            pendingSetup = setup
            flipTapped()
        } else {
            apply(setup)
        }
    }

    private func apply(_ setup: CameraSetup) {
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
            status.text = "Not yet: look at the task above"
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
        drawer.show(settings: settings)
        drawer.select(settings.look.name, strength: settings.lookStrength)
    }

    private func showSettings() {
        flashButton.setBackgroundImage(UIImage(named: settings.flash == .on ? "flashOn" : "flash"), for: .normal)
        flashButton.setTitle(settings.flash == .auto ? "A" : "", for: .normal)
        flashButton.accessibilityLabel = "Flash"
        flashButton.accessibilityValue = settings.flash.rawValue
        timerKey.setTitle(settings.timer == .off ? "Timer" : "Timer \(settings.timer.rawValue)s", for: .normal)
        shapeKey.setTitle("Shape \(settings.aspect.rawValue)", for: .normal)
        viewKey.setTitle(settings.isFullView ? "Camera view" : "Full view", for: .normal)
        filmBar.show(settings.look.name)
        preview.look = settings.look.scaled(by: settings.lookStrength)
        preview.aspect = settings.aspect
        preview.showsGrid = settings.showsGrid
        showMaterial()
        fitFinder()
        showControls()
    }

    /// The camera's body, or in full view glass controls on the picture.
    private func showMaterial() {
        let isGlass = settings.isFullView
        sheet.backgroundColor = isGlass ? .black : Theme.leather
        body.isHidden = isGlass
        lens.alpha = isGlass ? 0 : 1
        finder.layer.borderWidth = isGlass ? 0 : 1
        finder.layer.cornerRadius = isGlass ? 0 : 12
        for view in [flipButton, flashButton, shutterButton] { view.alpha = isGlass ? 0.85 : 1 }
        Theme.style(timerKey, dark: false, glass: isGlass, isOn: settings.timer != .off)
        Theme.style(gridKey, dark: false, glass: isGlass, isOn: settings.showsGrid)
        for key in [shapeKey, viewKey, taskButton] { Theme.style(key, dark: false, glass: isGlass) }
        for key in [learnButton, stopLessonButton] { Theme.style(key, dark: true, glass: isGlass) }
        filmBar.isGlass = isGlass
        modeSwitch.isGlass = isGlass
        panel.isGlass = isGlass
        drawer.isGlass = isGlass
    }

    private func showControls() {
        modeSwitch.show(controls.mode, isAdjusting: isAdjusting)
        panel.show(controls, metered: metered, error: meterError, limits: capabilities?.exposure)
    }

    /// A lesson's task takes a strip above the viewfinder. The manual controls take none of it.
    /// In full view the picture is under everything.
    private func fitFinder() {
        if settings.isFullView {
            finder.frame = sheet.bounds
            preview.frame = finder.bounds
            return
        }
        let top: CGFloat = learning.task == nil ? 60 : 110
        // The camera's frames are 3:4; the viewfinder takes the shape of what is kept of them.
        let shape = settings.aspect.crop(CGSize(width: 3, height: 4)).size
        let picture = Framing.fit(shape, in: CGRect(x: 28, y: top + 6, width: 358,
                                                    height: PaperView.bodyTop - top - 16)).integral
        finder.frame = picture.insetBy(dx: -6, dy: -6)
        preview.frame = CGRect(x: 6, y: 6, width: picture.width, height: picture.height)
    }

    /// With the manual controls open, the modes take the top row, the values and ruler the body, and timer, shape
    /// and grid the places beside the shutter.
    private func showPanels() {
        panel.isHidden = !isAdjusting
        for key in [timerKey, shapeKey, gridKey, viewKey] { key.isHidden = !isAdjusting }
        for view in [filmBar, flipButton, lens, flashButton, thumbnail, learnButton] { view.isHidden = isAdjusting }
        modeSwitch.frame.origin.y = isAdjusting ? 10 : 604
        fitFinder()
        showControls()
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
        sheet.backgroundColor = Theme.leather
        body.backgroundColor = Theme.cream
        sheet.add(body, x: 0, y: PaperView.bodyTop, width: 414, height: PaperView.size.height - PaperView.bodyTop)

        flipButton.setBackgroundImage(UIImage(named: "knob"), for: .normal)
        flipButton.accessibilityLabel = "Flip"
        sheet.add(flipButton, x: 16, y: 7, width: 46, height: 46)
        sheet.add(lens, x: 181, y: 0, width: 52, height: 58)
        sheet.add(flashButton, x: 332, y: 9, width: 66, height: 42)

        finder.backgroundColor = .black
        finder.layer.cornerRadius = 12
        finder.layer.borderWidth = 1
        finder.layer.borderColor = UIColor(white: 0.35, alpha: 1).cgColor
        finder.addSubview(preview)
        sheet.addSubview(finder)

        sheet.add(filmBar, x: 82, y: 562, width: FilmBar.size.width, height: FilmBar.size.height)
        sheet.add(modeSwitch, x: 22, y: 604, width: ModeSwitch.size.width, height: ModeSwitch.size.height)
        sheet.add(panel, x: 22, y: 562, width: AdjustPanel.size.width, height: AdjustPanel.size.height)
        sheet.add(timerKey, x: 22, y: 654, width: 110, height: 36)
        sheet.add(gridKey, x: 22, y: 696, width: 110, height: 36)
        sheet.add(shapeKey, x: 282, y: 654, width: 110, height: 36)
        sheet.add(viewKey, x: 282, y: 696, width: 110, height: 36)

        thumbnail.imageView?.contentMode = .scaleAspectFill
        thumbnail.contentHorizontalAlignment = .fill
        thumbnail.contentVerticalAlignment = .fill
        thumbnail.clipsToBounds = true
        thumbnail.backgroundColor = Theme.ink
        thumbnail.layer.cornerRadius = 10
        thumbnail.layer.borderColor = Theme.ink.cgColor
        thumbnail.layer.borderWidth = 4
        thumbnail.accessibilityLabel = "Last photo"
        thumbnail.isEnabled = false
        sheet.add(thumbnail, x: 34, y: 668, width: 52, height: 52)
        shutterButton.setBackgroundImage(UIImage(named: "shutter"), for: .normal)
        shutterButton.accessibilityLabel = "Take photo"
        shutterButton.isEnabled = false
        sheet.add(shutterButton, x: 167, y: 652, width: 80, height: 83)
        sheet.add(learnButton, x: 318, y: 672, width: 64, height: 44)

        reticle.layer.borderColor = Theme.stripes[1].cgColor
        reticle.layer.borderWidth = 1.5
        reticle.isHidden = true
        reticle.isUserInteractionEnabled = false
        preview.addSubview(reticle)
        sheet.add(status, x: 60, y: 140, width: 294, height: 60)
        sheet.add(countdownLabel, x: 60, y: 190, width: 294, height: 160)
        taskButton.titleLabel?.numberOfLines = 2
        taskButton.contentHorizontalAlignment = .left
        taskButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 64)
        sheet.add(taskButton, x: 22, y: 58, width: 370, height: 46)
        stopLessonButton.accessibilityLabel = "End lesson"
        sheet.add(stopLessonButton, x: 330, y: 64, width: 56, height: 34)

        sheet.sendSubviewToBack(finder)

        // Over everything between the camera's top and the shutter.
        drawer.isHidden = true
        sheet.add(drawer, x: 0, y: 60, width: FilmDrawer.size.width, height: FilmDrawer.size.height)
    }
}

// MARK: - CameraServiceDelegate

extension CameraViewController: CameraServiceDelegate {

    func cameraService(_ service: CameraService, didOutput frame: CVPixelBuffer) {
        // Old frames must not queue up behind a busy main queue: the camera soon has none left to fill.
        guard newFrame.put(frame) else { return }
        DispatchQueue.main.async { if let frame = self.newFrame.take() { self.preview.show(frame) } }
    }

    func cameraService(_ service: CameraService, didMeter reading: Reading, error: Float) {
        metered = reading
        meterError = error
        if isAdjusting { showControls() }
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
        let exposure = Exposure(seconds: controls.manual.shutter ?? metered.exposure.seconds,
                                iso: controls.manual.iso ?? metered.exposure.iso)
        let (controls, meterError, focus, tilt) = (self.controls, self.meterError, lastFocus, self.tilt)
        darkroom.add(photo, edit: edit) { [weak self] kept, error in
            self?.updateThumbnail()
            self?.previewsAreOld = true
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
