import CoreImage
import FilmCamCore
import FilmCamFilters
import MetalKit

/// The viewfinder: draws camera frames with the look, letterboxed, with an optional grid. Main queue only.
final class PreviewView: MTKView {

    /// Another film may be faster to draw: it gets a new chance.
    var look = FilmLookParams.original { didSet { if look.name != oldValue.name { budget = PreviewBudget() } } }
    /// Pixels per point at full detail.
    var fullScale: CGFloat = 1 { didSet { updateScale() } }
    var aspect = AspectRatio.fourThree { didSet { setNeedsLayout() } }
    /// The grid comes with a level.
    var showsGrid = false {
        didSet {
            grid.isHidden = !showsGrid
            level.isHidden = !showsGrid
        }
    }

    /// Where the picture is, in points.
    var pictureRect: CGRect { return Framing.fit(aspect.crop(PreviewView.frameShape).size, in: bounds) }

    /// An upright camera frame. Every photo format of the supported phones is 4:3.
    private static let frameShape = CGSize(width: 3, height: 4)

    /// The last frame, cropped and without a look, for the film strip.
    private(set) var lastPicture: CIImage?

    private let processor: FilmProcessor
    private let commandQueue: MTLCommandQueue?
    private let grid = CAShapeLayer()
    private let level = CAShapeLayer()
    private var budget = PreviewBudget() {
        didSet { if budget.detail != oldValue.detail { updateScale() } }
    }
    private var isDrawing = false
    private var pending: CVPixelBuffer?

    init() {
        let device = MTLCreateSystemDefaultDevice()
        processor = FilmProcessor(previewOn: device)
        commandQueue = device?.makeCommandQueue()
        super.init(frame: .zero, device: device)
        // Drawn when a frame arrives, not by a timer. Core Image writes to the drawable directly.
        isPaused = true
        enableSetNeedsDisplay = false
        framebufferOnly = false
        backgroundColor = .black
        isAccessibilityElement = true
        accessibilityLabel = "Viewfinder"

        grid.strokeColor = UIColor(white: 1, alpha: 0.4).cgColor
        grid.lineWidth = 0.5
        grid.isHidden = true
        layer.addSublayer(grid)
        level.lineWidth = 2
        level.isHidden = true
        level.path = UIBezierPath(rect: CGRect(x: -40, y: 0, width: 80, height: 0)).cgPath
        layer.addSublayer(level)
    }

    required init(coder: NSCoder) { fatalError("not used") }

    /// Draws `picture`, or skips it while the one before is still being drawn.
    func show(_ picture: CVPixelBuffer) {
        guard !isDrawing else { return }
        pending = picture
        // Not directly: only within draw() does MTKView follow a change of its size.
        draw()
        pending = nil
    }

    override func draw(_ rect: CGRect) {
        guard let frame = pending, let drawable = currentDrawable, let commands = commandQueue?.makeCommandBuffer() else {
            return
        }
        isDrawing = true
        let start = CACurrentMediaTime()
        let bounds = CGRect(origin: .zero, size: drawableSize)
        let picture = processor.crop(CIImage(cvPixelBuffer: frame), to: aspect)

        // Scaled first: on a small screen that leaves fewer pixels to filter.
        lastPicture = picture
        let target = Framing.fit(picture.extent.size, in: bounds).integral
        let scaled = picture.transformed(by: CGAffineTransform(scaleX: target.width / picture.extent.width,
                                                               y: target.height / picture.extent.height))
        let image = processor.apply(look, to: scaled, date: Date(), lite: budget.detail == .lite)
            .transformed(by: CGAffineTransform(translationX: target.minX, y: target.minY))
            .composited(over: CIImage(color: .black).cropped(to: bounds))
        processor.context.render(image, to: drawable.texture, commandBuffer: commands, bounds: bounds,
                                 colorSpace: FilmProcessor.colorSpace)
        commands.present(drawable)
        commands.addCompletedHandler { [weak self] _ in
            let seconds = CACurrentMediaTime() - start
            DispatchQueue.main.async {
                self?.budget.record(seconds: seconds)
                self?.report(seconds)
                self?.isDrawing = false
            }
        }
        commands.commit()
    }

    private func updateScale() { contentScaleFactor = fullScale * (budget.detail == .full ? 1 : 0.7) }

    // To see in the device's log whether the camera or the drawing is slow.
    private var drawn = 0, spent = 0.0, since = CACurrentMediaTime()

    private func report(_ seconds: Double) {
        drawn += 1
        spent += seconds
        guard drawn == 90 else { return }
        let now = CACurrentMediaTime()
        NSLog("Preview %.0f fps, %.0f ms a frame, detail %d", 90 / (now - since), spent / 90 * 1000, budget.detail.rawValue)
        (drawn, spent, since) = (0, 0, now)
    }

    /// Keeps the level's line on the true horizon. It lights up when the phone is straight.
    func showGravity(x: Double, y: Double) {
        guard showsGrid else { return }
        let tilt = CaptureOrientation.tilt(x: x, y: y)
        level.isHidden = tilt == nil
        level.strokeColor = (abs(tilt ?? 90) < 1 ? Theme.accent : UIColor(white: 1, alpha: 0.8)).cgColor
        level.setAffineTransform(CGAffineTransform(rotationAngle: CGFloat(-atan2(x, -y))))
    }

    /// The tap as a fraction of the picture, from its top left; nil outside it.
    func positionInPicture(_ point: CGPoint) -> CGPoint? {
        let rect = pictureRect
        guard rect.contains(point) else { return nil }
        return CGPoint(x: (point.x - rect.minX) / rect.width, y: (point.y - rect.minY) / rect.height)
    }

    func sensorPoint(_ position: CGPoint, mirrored: Bool) -> CGPoint {
        return Framing.sensorPoint(u: position.x, v: position.y, frame: PreviewView.frameShape,
                                   aspect: aspect, mirrored: mirrored)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let rect = pictureRect
        let path = UIBezierPath()
        for i in 1...2 {
            let x = rect.minX + rect.width * CGFloat(i) / 3, y = rect.minY + rect.height * CGFloat(i) / 3
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        grid.path = path.cgPath
        level.position = CGPoint(x: rect.midX, y: rect.midY)
    }
}
