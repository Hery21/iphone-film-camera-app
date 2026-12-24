import CoreImage
import FilmCamCore
import FilmCamFilters
import MetalKit

/// The viewfinder: draws camera frames with the look, letterboxed, with an optional grid. Main queue only.
final class PreviewView: MTKView {

    var look = FilmLookParams.original
    var aspect = AspectRatio.fourThree { didSet { setNeedsLayout() } }
    var showsGrid = false { didSet { grid.isHidden = !showsGrid } }

    /// The last frame, cropped but without a look.
    private(set) var lastPicture: CIImage?
    /// Where the picture is, in points.
    var pictureRect: CGRect { return Framing.fit(aspect.crop(PreviewView.frameShape).size, in: bounds) }

    /// An upright camera frame. Every photo format of the supported phones is 4:3.
    private static let frameShape = CGSize(width: 3, height: 4)

    private let processor: FilmProcessor
    private let commandQueue: MTLCommandQueue?
    private let grid = CAShapeLayer()
    private var budget = PreviewBudget()
    private var isDrawing = false

    init() {
        let device = MTLCreateSystemDefaultDevice()
        processor = FilmProcessor(device: device)
        commandQueue = device?.makeCommandQueue()
        super.init(frame: .zero, device: device)
        // Drawn when a frame arrives, not by a timer. Core Image writes to the drawable directly.
        isPaused = true
        enableSetNeedsDisplay = false
        framebufferOnly = false
        backgroundColor = .black

        grid.strokeColor = UIColor(white: 1, alpha: 0.4).cgColor
        grid.lineWidth = 0.5
        grid.isHidden = true
        layer.addSublayer(grid)
    }

    required init(coder: NSCoder) { fatalError("not used") }

    /// Draws `frame`, or skips it while the one before is still being drawn.
    func show(_ frame: CVPixelBuffer) {
        guard !isDrawing, let drawable = currentDrawable, let commands = commandQueue?.makeCommandBuffer() else {
            return
        }
        isDrawing = true
        let start = CACurrentMediaTime()
        let bounds = CGRect(origin: .zero, size: drawableSize)
        let picture = processor.crop(CIImage(cvPixelBuffer: frame), to: aspect)
        lastPicture = picture

        // Scaled first: on a small screen that leaves fewer pixels to filter.
        let target = Framing.fit(picture.extent.size, in: bounds).integral
        let scaled = picture.transformed(by: CGAffineTransform(scaleX: target.width / picture.extent.width,
                                                               y: target.height / picture.extent.height))
        let image = processor.apply(look, to: scaled, date: Date(), lite: budget.isLite)
            .transformed(by: CGAffineTransform(translationX: target.minX, y: target.minY))
            .composited(over: CIImage(color: .black).cropped(to: bounds))
        processor.context.render(image, to: drawable.texture, commandBuffer: commands, bounds: bounds,
                                 colorSpace: FilmProcessor.colorSpace)
        commands.present(drawable)
        commands.addCompletedHandler { [weak self] _ in
            let seconds = CACurrentMediaTime() - start
            DispatchQueue.main.async {
                self?.budget.record(seconds: seconds)
                self?.isDrawing = false
            }
        }
        commands.commit()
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
    }
}
