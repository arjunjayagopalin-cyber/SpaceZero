import XCTest
import SQLite3
@testable import SpaceZeroKit

final class SmokeTests: XCTestCase {
    func testSQLiteAvailable() {
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(":memory:", &db), SQLITE_OK)
        sqlite3_close(db)
    }
}
