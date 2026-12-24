import XCTest
@testable import FilmCamCore

final class OriginalsStoreTests: XCTestCase {

    private var directory: URL!

    override func setUp() {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    private func edit(_ seconds: TimeInterval, look: String = "Original") -> PhotoEdit {
        return PhotoEdit(lookName: look, strength: 1, aspect: .fourThree,
                         date: Date(timeIntervalSince1970: seconds))
    }

    func testNewestFirst() throws {
        let store = OriginalsStore(directory: directory, limit: 10)
        try store.add(Data([1]), edit: edit(100))
        try store.add(Data([2]), edit: edit(200, look: "Mono 400"))
        let photos = store.photos()
        XCTAssertEqual(photos.map { $0.edit.lookName }, ["Mono 400", "Original"])
        XCTAssertEqual(try store.original(of: photos[0]), Data([2]))
    }

    func testOldestOriginalsGoWhenTheLimitIsReached() throws {
        let store = OriginalsStore(directory: directory, limit: 2)
        for i in 1...3 { try store.add(Data([UInt8(i)]), edit: edit(TimeInterval(i))) }
        XCTAssertEqual(try store.photos().map { try store.original(of: $0) }, [Data([3]), Data([2])])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path).count, 4)
    }

    func testTwoPhotosInTheSameInstantAreBothKept() throws {
        let store = OriginalsStore(directory: directory, limit: 10)
        try store.add(Data([1]), edit: edit(5))
        try store.add(Data([2]), edit: edit(5))
        XCTAssertEqual(store.photos().count, 2)
    }

    func testChangingTheLookKeepsTheOriginal() throws {
        let store = OriginalsStore(directory: directory, limit: 10)
        try store.add(Data([1]), edit: edit(5))
        var photo = store.photos()[0]
        photo.edit.lookName = "Mono 400"
        try store.update(photo)
        XCTAssertEqual(store.photos()[0].edit.lookName, "Mono 400")
        XCTAssertEqual(try store.original(of: photo), Data([1]))
    }

    func testRemove() throws {
        let store = OriginalsStore(directory: directory, limit: 10)
        try store.add(Data([1]), edit: edit(5))
        try store.remove(store.photos()[0])
        XCTAssertTrue(store.photos().isEmpty)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [])
    }

    func testAnIncompletePhotoIsSkipped() throws {
        let store = OriginalsStore(directory: directory, limit: 10)
        try store.add(Data([1]), edit: edit(5))
        try Data("{}".utf8).write(to: directory.appendingPathComponent("broken.json"))
        XCTAssertEqual(store.photos().count, 1)
    }
}
