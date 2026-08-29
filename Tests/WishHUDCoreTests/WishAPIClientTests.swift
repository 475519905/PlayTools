import Foundation
import XCTest
@testable import WishHUDCore

final class WishAPIClientTests: XCTestCase {
    func testUsesCurrentChinesePublicOperationEndpoint() async throws {
        let session = RecordingHTTPSession(responses: fixtureResponses())
        let client = WishAPIClient(session: session, pageDelayNanoseconds: 0)

        _ = try await client.fetch(auth: fixtureAuth(), existingIDs: [])

        let firstURL = try XCTUnwrap(session.recordedRequests().first?.url)
        XCTAssertEqual(firstURL.host, "public-operation-hk4e.mihoyo.com")
        XCTAssertEqual(firstURL.path, "/gacha_info/api/getGachaLog")
    }

    func testFetchesCharacterAndWeaponPoolsAndAdvancesEndID() async throws {
        let session = RecordingHTTPSession(responses: fixtureResponses())
        let client = WishAPIClient(session: session, pageDelayNanoseconds: 0)

        let batch = try await client.fetch(auth: fixtureAuth(), existingIDs: [])

        XCTAssertEqual(Set(batch.records.map(\.pool)), [.limitedCharacter, .weapon])
        XCTAssertTrue(session.recordedRequests().contains { request in
            URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?
                .queryItems?.contains(URLQueryItem(name: "end_id", value: "900")) == true
        })
    }

    func testStopsPoolWhenStoredRecordIsEncountered() async throws {
        let session = RecordingHTTPSession(responses: fixtureResponsesContaining(id: "800"))
        let client = WishAPIClient(session: session, pageDelayNanoseconds: 0)

        _ = try await client.fetch(auth: fixtureAuth(), existingIDs: ["800"])

        XCTAssertEqual(session.recordedRequests().count, 3)
    }

    func testRetriesTwoTransientFailuresThenSucceeds() async throws {
        let session = RecordingHTTPSession(responses: [
            .failure(URLError(.timedOut)),
            .failure(URLError(.networkConnectionLost)),
            apiResponse(ids: [], type: "301"),
            apiResponse(ids: [], type: "400"),
            apiResponse(ids: [], type: "302")
        ])
        let client = WishAPIClient(
            session: session,
            pageDelayNanoseconds: 0,
            retryDelaysNanoseconds: [0, 0]
        )

        _ = try await client.fetch(auth: fixtureAuth(), existingIDs: [])

        XCTAssertEqual(session.recordedRequests().count, 5)
    }

    func testAuthenticationErrorNeverIncludesSecret() async {
        let session = RecordingHTTPSession(responses: [
            apiResponse(ids: [], type: "301", retcode: -101)
        ])
        let client = WishAPIClient(session: session, pageDelayNanoseconds: 0)

        do {
            _ = try await client.fetch(auth: fixtureAuth(), existingIDs: [])
            XCTFail("Expected authentication failure")
        } catch {
            XCTAssertFalse(error.localizedDescription.contains("secret-value"))
            XCTAssertEqual(error as? WishAPIError, .authentication)
        }
    }
}
