#if canImport(CoreImage)
import CoreImage
import FilmCamCore

/// Loads `.cube` files from the app bundle and turns them into `CIColorCube` filters.
enum LUTLoader {

    private static var cache: [String: CubeLUT] = [:]
    /// The preview and the photos are rendered on different queues.
    private static let lock = NSLock()

    static func filter(named name: String, bundle: Bundle = .main) -> CIFilter? {
        guard let lut = load(name, bundle: bundle) else { return nil }
        let data = lut.data.withUnsafeBufferPointer { Data(buffer: $0) }
        let filter = CIFilter(name: "CIColorCube")
        filter?.setValue(lut.size, forKey: "inputCubeDimension")
        filter?.setValue(data, forKey: "inputCubeData")
        return filter
    }

    private static func load(_ name: String, bundle: Bundle) -> CubeLUT? {
        lock.lock()
        defer { lock.unlock() }
        if let cached = cache[name] { return cached }
        guard let url = bundle.url(forResource: name, withExtension: "cube"),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let lut = try? CubeLUTParser.parse(text) else {
            return nil
        }
        cache[name] = lut
        return lut
    }
}
#endif
