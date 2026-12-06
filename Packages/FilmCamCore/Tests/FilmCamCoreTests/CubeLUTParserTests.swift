import XCTest
@testable import FilmCamCore

final class CubeLUTParserTests: XCTestCase {

    private let identity2 = """
    # identity 2x2x2
    TITLE "Identity"
    LUT_3D_SIZE 2
    0 0 0
    1 0 0
    0 1 0
    1 1 0
    0 0 1
    1 0 1
    0 1 1
    1 1 1
    """

    func testParsesIdentityLUT() throws {
        let lut = try CubeLUTParser.parse(identity2)
        XCTAssertEqual(lut.size, 2)
        XCTAssertEqual(lut.data.count, 2 * 2 * 2 * 4)
        // second entry: red = 1, others 0, alpha 1
        XCTAssertEqual(Array(lut.data[4..<8]), [1, 0, 0, 1])
    }

    func testMissingSizeThrows() {
        XCTAssertThrowsError(try CubeLUTParser.parse("0 0 0\n1 1 1")) { error in
            XCTAssertEqual(error as? CubeLUTError, .missingSize)
        }
    }

    func testOneDimensionalLUTIsRejected() {
        XCTAssertThrowsError(try CubeLUTParser.parse("LUT_1D_SIZE 4\n0 0 0")) { error in
            XCTAssertEqual(error as? CubeLUTError, .unsupported1D)
        }
    }

    func testWrongEntryCountThrows() {
        let text = "LUT_3D_SIZE 2\n0 0 0\n1 1 1"
        XCTAssertThrowsError(try CubeLUTParser.parse(text)) { error in
            XCTAssertEqual(error as? CubeLUTError, .wrongEntryCount(expected: 8, got: 2))
        }
    }

    func testMalformedLineThrows() {
        let text = "LUT_3D_SIZE 2\n0 0\n"
        XCTAssertThrowsError(try CubeLUTParser.parse(text)) { error in
            XCTAssertEqual(error as? CubeLUTError, .malformedLine(2))
        }
    }
}
