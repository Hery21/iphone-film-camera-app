import CoreImage
import FilmCamCore
import FilmCamFilters
import Photos
import UIKit

/// Develops photos, keeps their originals and saves them. Works on its own queue; completions are on the main queue.
final class Darkroom {

    private enum Failure: LocalizedError {
        case cannotDevelop
        var errorDescription: String? { return "The photo could not be developed." }
    }

    private let queue = DispatchQueue(label: "filmcam.darkroom", qos: .userInitiated)
    private let processor = FilmProcessor()
    /// 50 originals of 8 megapixels are about 150 MB.
    private let store = OriginalsStore(
        directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Originals"),
        limit: 50)

    /// Keeps the original of a new photo and saves the developed one to Photos.
    func add(_ original: Data, edit: PhotoEdit, completion: @escaping (Error?) -> Void) {
        run(completion) {
            // Kept first, so nothing is lost if developing or saving fails.
            try self.store.add(original, edit: edit)
            try self.developAndSave(original, edit: edit)
        }
    }

    /// Saves another copy of a kept photo with its current edit.
    func saveCopy(of photo: StoredPhoto, completion: @escaping (Error?) -> Void) {
        run(completion) {
            try self.store.update(photo)
            try self.developAndSave(self.store.original(of: photo), edit: photo.edit)
        }
    }

    func remove(_ photo: StoredPhoto, completion: @escaping (Error?) -> Void) {
        run(completion) { try self.store.remove(photo) }
    }

    /// Newest first.
    func photos(completion: @escaping ([StoredPhoto]) -> Void) {
        queue.async {
            let photos = self.store.photos()
            DispatchQueue.main.async { completion(photos) }
        }
    }

    /// The photo with its look, `longSide` pixels long.
    func proof(of photo: StoredPhoto, longSide: CGFloat, completion: @escaping (UIImage?) -> Void) {
        queue.async {
            let image = autoreleasepool {
                (try? self.store.original(of: photo))
                    .flatMap { self.processor.proof($0, edit: photo.edit, longSide: longSide) }
                    .map { UIImage(cgImage: $0) }
            }
            DispatchQueue.main.async { completion(image) }
        }
    }

    /// The picture in every look, by look name.
    func samples(of image: CIImage, completion: @escaping ([String: UIImage]) -> Void) {
        queue.async {
            var samples: [String: UIImage] = [:]
            for look in FilmLookParams.presets {
                samples[look.name] = self.processor.proof(image, look: look, date: Date(), longSide: 160)
                    .map { UIImage(cgImage: $0) }
            }
            DispatchQueue.main.async { completion(samples) }
        }
    }

    private func run(_ completion: @escaping (Error?) -> Void, _ work: @escaping () throws -> Void) {
        queue.async {
            var failure: Error?
            autoreleasepool {
                do { try work() } catch { failure = error }
            }
            DispatchQueue.main.async { completion(failure) }
        }
    }

    private func developAndSave(_ original: Data, edit: PhotoEdit) throws {
        guard let photo = processor.develop(original, edit: edit) else { throw Failure.cannotDevelop }
        // No permission request first: iOS asks for add-only access by itself on the first save. Asking through
        // requestAuthorization would need full library access, and crashes without its usage description.
        try PHPhotoLibrary.shared().performChangesAndWait {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: photo, options: nil)
        }
    }
}
