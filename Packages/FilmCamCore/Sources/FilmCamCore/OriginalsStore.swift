import Foundation

/// How a photo was developed. Kept next to its original, so the look can be changed later.
public struct PhotoEdit: Codable, Equatable {
    public var lookName: String
    public var strength: Double
    public var aspect: AspectRatio
    public var date: Date

    public init(lookName: String, strength: Double, aspect: AspectRatio, date: Date) {
        self.lookName = lookName
        self.strength = strength
        self.aspect = aspect
        self.date = date
    }

    public var look: FilmLookParams { return FilmLookParams.named(lookName).scaled(by: strength) }
}

public struct StoredPhoto: Equatable {
    public let id: String
    public var edit: PhotoEdit
}

/// Untouched photos in a folder of the app: `<id>.jpg` with its `<id>.json`. Only the newest `limit` are kept.
/// Not thread safe: use it from one queue.
public final class OriginalsStore {

    private let directory: URL
    private let limit: Int

    public init(directory: URL, limit: Int) {
        self.directory = directory
        self.limit = limit
    }

    @discardableResult
    public func add(_ jpeg: Data, edit: PhotoEdit) throws -> StoredPhoto {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Ids sort by time.
        let milliseconds = String(Int64(edit.date.timeIntervalSince1970 * 1000))
        let padded = String(repeating: "0", count: max(0, 15 - milliseconds.count)) + milliseconds
        let photo = StoredPhoto(id: padded + "-" + UUID().uuidString, edit: edit)
        try jpeg.write(to: file(photo.id, "jpg"), options: .atomic)
        try update(photo)
        try photos().dropFirst(limit).forEach(remove)
        return photo
    }

    /// Newest first.
    public func photos() -> [StoredPhoto] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.filter { $0.hasSuffix(".json") }.sorted(by: >).compactMap { name in
            let id = String(name.dropLast(5))
            guard let data = try? Data(contentsOf: file(id, "json")),
                  let edit = try? JSONDecoder().decode(PhotoEdit.self, from: data) else { return nil }
            return StoredPhoto(id: id, edit: edit)
        }
    }

    public func original(of photo: StoredPhoto) throws -> Data {
        return try Data(contentsOf: file(photo.id, "jpg"))
    }

    public func update(_ photo: StoredPhoto) throws {
        try JSONEncoder().encode(photo.edit).write(to: file(photo.id, "json"), options: .atomic)
    }

    public func remove(_ photo: StoredPhoto) throws {
        try FileManager.default.removeItem(at: file(photo.id, "json"))
        try FileManager.default.removeItem(at: file(photo.id, "jpg"))
    }

    private func file(_ id: String, _ type: String) -> URL {
        return directory.appendingPathComponent(id).appendingPathExtension(type)
    }
}
