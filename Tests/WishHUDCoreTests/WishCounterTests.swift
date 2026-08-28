import XCTest
@testable import WishHUDCore

final class WishCounterTests: XCTestCase {
    func testCountsRecordsAfterNewestFiveStar() {
        let records = [
            WishRecord.fixture(id: "30", rank: 3),
            WishRecord.fixture(id: "20", rank: 4),
            WishRecord.fixture(id: "10", rank: 5)
        ]

        XCTAssertEqual(WishCounter.calculate(records: records), .exact(2))
    }

    func testMissingFiveStarReturnsLowerBound() {
        let records = [
            WishRecord.fixture(id: "2", rank: 3),
            WishRecord.fixture(id: "1", rank: 4)
        ]

        XCTAssertEqual(WishCounter.calculate(records: records), .lowerBound(2))
    }

    func testNewestFiveStarResetsCounterToZero() {
        XCTAssertEqual(
            WishCounter.calculate(records: [.fixture(id: "10", rank: 5)]),
            .exact(0)
        )
    }
}

