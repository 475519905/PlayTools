import Foundation
import XCTest
@testable import WishHUDCore

final class WishAPIClientTests: XCTestCase {
    func testPercentEncodesAuthKeyPlusSlashAndEqualsCharacters() async throws {
        let session = RecordingHTTPSession(responses: fixtureResponses())
        let client = WishAPIClient(session: session, pageDelayNanoseconds: 0)
        let auth = WishAuth(
            authKey: "a+b/c=",
            region: "cn_gf01",
            language: "zh-cn"
        )

        _ = try await client.fetch(auth: auth, existingIDs: [])

        let url = try XCTUnwrap(session.recordedRequests().first?.url)
        let query = try XCTUnwrap(
            URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery
        )
        XCTAssertTrue(query.contains("authkey=a%2Bb%2Fc%3D"))
        XCTAssertFalse(query.contains("authkey=a+b/c="))
    }

    func testUsesCurrentChinesePublicOperationEndpoint() async throws {
        let session = RecordingHTTPSession(responses: fixtureResponses())
        let client = WishAPIClient(session: session, pageDelayNanoseconds: 0)

        _ = try await client.fetch(auth: fixtureAuth(), existingIDs: [])

        let firstURL = try XCTUnwrap(session.recordedRequests().first?.url)
        XCTAssertEqual(firstURL.host, "public-operation-hk4e.mihoyo.com")
        XCTAssertEqual(firstURL.path, "/gacha_info/api/getGachaLog")
        let firstRequest = try XCTUnwrap(session.recordedRequests().first)
        let query = Dictionary(
            URLComponents(url: firstURL, resolvingAgainstBaseURL: false)?.queryItems?
                .map { ($0.name, $0.value ?? "") } ?? [],
            uniquingKeysWith: { _, newest in newest }
        )
        XCTAssertEqual(query["gacha_id"], "test-gacha-id")
        XCTAssertEqual(query["game_version"], "CNRELiOS7.0.0_TEST")
        XCTAssertEqual(query["page"], "1")
        XCTAssertEqual(firstRequest.value(forHTTPHeaderField: "Origin"), "https://webstatic.mihoyo.com")
        XCTAssertEqual(firstRequest.value(forHTTPHeaderField: "Referer"), "https://webstatic.mihoyo.com/")
        XCTAssertTrue(firstRequest.value(forHTTPHeaderField: "User-Agent")?.contains("miHoYo/hk4e") == true)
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
        let secondCharacterRequest = session.recordedRequests()[1]
        let secondQuery = URLComponents(
            url: secondCharacterRequest.url!,
            resolvingAgainstBaseURL: false
        )?.queryItems
        XCTAssertTrue(secondQuery?.contains(URLQueryItem(name: "page", value: "2")) == true)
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
            XCTAssertEqual(error as? WishAPIError, .authentication(retcode: -101))
        }
    }
}
