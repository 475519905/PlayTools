import Foundation
import XCTest
@testable import WishHUDCore

final class WishRefreshServiceTests: XCTestCase {
    func testLoadPersistedPublishesCountsWithoutNetwork() async throws {
        let recorder = StateRecorder()
        let service = WishRefreshService(
            authLocator: StubAuthLocator(),
            api: StubWishAPI(),
            store: InMemoryWishStore(archive: archiveWithCounts(character: 2, weapon: 1)),
            publish: { await recorder.append($0) }
        )

        await service.loadPersisted()

        let state = await recorder.lastState()
        XCTAssertEqual(state?.counts?.character, .exact(2))
        XCTAssertEqual(state?.counts?.weapon, .exact(1))
        XCTAssertEqual(state?.status, .idle)
    }

    func testConcurrentRefreshesRunOneActiveAndOnePendingOperation() async {
        let api = SuspendedWishAPI()
        let service = makeService(api: api)

        async let first: Void = service.refresh()
        await api.waitUntilFirstCallStarts()
        async let second: Void = service.refresh()
        await api.releaseFirst()
        _ = await (first, second)

        let maximumConcurrentCalls = await api.maximumConcurrentCalls
        let totalCalls = await api.totalCalls
        XCTAssertEqual(maximumConcurrentCalls, 1)
        XCTAssertEqual(totalCalls, 2)
    }

    func testOfflineRefreshPreservesPersistedCounts() async {
        let recorder = StateRecorder()
        let service = WishRefreshService(
            authLocator: StubAuthLocator(),
            api: StubWishAPI(error: URLError(.notConnectedToInternet)),
            store: InMemoryWishStore(archive: archiveWithCounts(character: 3, weapon: 2)),
            publish: { await recorder.append($0) }
        )

        await service.loadPersisted()
        await service.refresh()

        let state = await recorder.lastState()
        XCTAssertEqual(state?.status, .offline)
        XCTAssertEqual(state?.counts?.character, .exact(3))
        XCTAssertEqual(state?.counts?.weapon, .exact(2))
    }

    func testStorageRecoveryPublishesSanitizedFailure() async {
        let recorder = StateRecorder()
        let store = InMemoryWishStore(archive: WishArchive(), recoveryWarning: true)
        let service = WishRefreshService(
            authLocator: StubAuthLocator(),
            api: StubWishAPI(),
            store: store,
            publish: { await recorder.append($0) }
        )

        await service.loadPersisted()

        let state = await recorder.lastState()
        XCTAssertEqual(state?.status, .failed("本地记录已重置"))
    }
}

