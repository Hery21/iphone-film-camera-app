import Foundation
import XCTest

/// A missing permission text does not fail the build: iOS kills the app when it reaches for the data.
final class InfoPlistTests: XCTestCase {

    func testEveryPermissionHasItsText() throws {
        let file = URL(fileURLWithPath: #file).deletingLastPathComponent()
            .appendingPathComponent("../../../../Resources/Info.plist").standardized
        let data = try Data(contentsOf: file)
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        // iOS 12 wants the library text even from an app that only adds photos.
        for key in ["NSCameraUsageDescription", "NSPhotoLibraryUsageDescription", "NSPhotoLibraryAddUsageDescription"] {
            XCTAssertNotNil(plist[key] as? String, key)
        }
    }
}
