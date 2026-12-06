import Photos

enum PhotoSaver {

    /// Saves JPEG data to the photo library. `completion` is called on the main queue.
    static func save(jpegData data: Data, completion: @escaping (Error?) -> Void) {
        PHPhotoLibrary.requestAuthorization { status in
            guard status == .authorized else {
                DispatchQueue.main.async {
                    completion(NSError(domain: "FilmCam", code: 1,
                                       userInfo: [NSLocalizedDescriptionKey: "Photo library access denied"]))
                }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }, completionHandler: { _, error in
                DispatchQueue.main.async { completion(error) }
            })
        }
    }
}
