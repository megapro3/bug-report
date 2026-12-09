import XCTest
@testable import BugReportShared

final class MarkerTests: XCTestCase {
    func testCRC32() {
        XCTAssertEqual(BugReportMarker.crc32(Array("123456789".utf8)), 0xCBF4_3926)
    }

    func testMarkerCellsRoundTrip() {
        let tag = BugReportMarker.tag(for: "com.example.app")
        XCTAssertEqual(BugReportMarker.decode(cells: BugReportMarker.encode(tag: tag)), tag)
        var broken = BugReportMarker.encode(tag: tag); broken[20].toggle()
        XCTAssertNil(BugReportMarker.decode(cells: broken))
    }
}
