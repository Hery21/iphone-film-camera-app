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

    /// Keeps the original of a new photo and saves the developed one to Photos. The photo is there even if saving
    /// failed.
    func add(_ original: Data, edit: PhotoEdit, completion: @escaping (StoredPhoto?, Error?) -> Void) {
        var kept: StoredPhoto?
        run({ completion(kept, $0) }) {
            // Kept first, so nothing is lost if developing or saving fails.
            kept = try self.store.add(original, edit: edit)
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

    /// The photos with these ids that are still kept, in this order.
    func proofs(ofPhotos ids: [String], longSide: CGFloat, completion: @escaping ([UIImage]) -> Void) {
        photos { photos in
            var images: [UIImage] = []
            let group = DispatchGroup()
            for id in ids {
                guard let photo = photos.first(where: { $0.id == id }) else { continue }
                group.enter()
                self.proof(of: photo, longSide: longSide) { image in
                    if let image = image { images.append(image) }
                    group.leave()
                }
            }
            group.notify(queue: .main) { completion(images) }
        }
    }

    /// The untouched photo, upright as taken, without a look.
    func original(of photo: StoredPhoto, completion: @escaping (CIImage?) -> Void) {
        queue.async {
            let edit = PhotoEdit(lookName: FilmLookParams.original.name, strength: 1, aspect: photo.edit.aspect,
                                 date: photo.edit.date)
            let image = autoreleasepool {
                (try? self.store.original(of: photo))
                    .flatMap { self.processor.proof($0, edit: edit, longSide: 360) }
                    .map { CIImage(cgImage: $0) }
            }
            DispatchQueue.main.async { completion(image) }
        }
    }

    /// The picture in every look, one at a time, so that each shows as soon as it is ready.
    func samples(of image: CIImage, each: @escaping (_ name: String, _ sample: UIImage) -> Void) {
        for look in FilmLookParams.presets {
            queue.async {
                let sample = autoreleasepool {
                    self.processor.proof(image, look: look, date: Date(), longSide: 200).map { UIImage(cgImage: $0) }
                }
                if let sample = sample { DispatchQueue.main.async { each(look.name, sample) } }
            }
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

    /// Asks the first time, and waits for the answer. A refusal shows as the error of the save that follows.
    private func askToSave() {
        let answered = DispatchSemaphore(value: 0)
        let done = { (_: PHAuthorizationStatus) in _ = answered.signal() }
        if #available(iOS 14, *) {
            PHPhotoLibrary.requestAuthorization(for: .addOnly, handler: done)
        } else {
            // iOS 12 knows only full access.
            PHPhotoLibrary.requestAuthorization(done)
        }
        answered.wait()
    }

    private func developAndSave(_ original: Data, edit: PhotoEdit) throws {
        guard let photo = processor.develop(original, edit: edit) else { throw Failure.cannotDevelop }
        askToSave()
        try PHPhotoLibrary.shared().performChangesAndWait {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: photo, options: nil)
        }
    }
}
