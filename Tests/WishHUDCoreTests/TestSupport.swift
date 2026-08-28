import Foundation
@testable import WishHUDCore

func makeTemporaryDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

extension WishRecord {
    static func fixture(
        id: String,
        rank: Int,
        pool: WishPool = .limitedCharacter,
        uid: String = "100000001"
    ) -> WishRecord {
        WishRecord(
            id: id,
            uid: uid,
            pool: pool,
            sourceGachaType: pool == .weapon ? "302" : "301",
            name: "Test Item",
            itemType: rank == 5 ? "角色" : "武器",
            rank: rank,
            time: "2026-08-28 12:00:00",
            language: "zh-cn"
        )
    }
}

func fixtureAuth() -> WishAuth {
    WishAuth(authKey: "secret-value", region: "cn_gf01", language: "zh-cn")
}

enum StubHTTPResponse: @unchecked Sendable {
    case success(Data, HTTPURLResponse)
    case failure(URLError)
}

final class RecordingHTTPSession: WishHTTPSession, @unchecked Sendable {
    private let lock = NSLock()
    private var queued: [StubHTTPResponse]
    private var requests: [URLRequest] = []

    init(responses: [StubHTTPResponse]) {
        self.queued = responses
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let next = lock.withLock { () -> StubHTTPResponse in
            requests.append(request)
            return queued.removeFirst()
        }
        switch next {
        case let .success(data, response):
            return (data, response)
        case let .failure(error):
            throw error
        }
    }

    func recordedRequests() -> [URLRequest] {
        lock.withLock { requests }
    }
}

func apiResponse(
    ids: [String],
    type: String,
    uid: String = "100000001",
    retcode: Int = 0,
    statusCode: Int = 200
) -> StubHTTPResponse {
    let list = ids.map { id in
        [
            "uid": uid,
            "gacha_type": type,
            "count": "1",
            "time": "2026-08-28 12:00:00",
            "name": "Test Item",
            "lang": "zh-cn",
            "item_type": "武器",
            "rank_type": "3",
            "id": id
        ]
    }
    let object: [String: Any] = [
        "retcode": retcode,
        "message": retcode == 0 ? "OK" : "authkey timeout",
        "data": ["list": list, "region": "cn_gf01"]
    ]
    let data = try! JSONSerialization.data(withJSONObject: object)
    let response = HTTPURLResponse(
        url: WishAuth.endpoint,
        statusCode: statusCode,
        httpVersion: nil,
        headerFields: nil
    )!
    return .success(data, response)
}

func fixtureResponses() -> [StubHTTPResponse] {
    [
        apiResponse(ids: ["900"], type: "301"),
        apiResponse(ids: [], type: "301"),
        apiResponse(ids: [], type: "400"),
        apiResponse(ids: ["700"], type: "302"),
        apiResponse(ids: [], type: "302")
    ]
}

func fixtureResponsesContaining(id: String) -> [StubHTTPResponse] {
    [
        apiResponse(ids: ["900", id], type: "301"),
        apiResponse(ids: [], type: "400"),
        apiResponse(ids: [], type: "302")
    ]
}

