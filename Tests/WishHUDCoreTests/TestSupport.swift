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
    WishAuth(
        authKey: "secret-value",
        region: "cn_gf01",
        language: "zh-cn",
        sourceQueryItems: [
            "gacha_id": "test-gacha-id",
            "timestamp": "1786492325",
            "device_type": "mobile",
            "game_version": "CNRELiOS7.0.0_TEST",
            "plat_type": "ios",
            "win_mode": "fullscreen"
        ]
    )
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
    guard let data = try? JSONSerialization.data(withJSONObject: object) else {
        preconditionFailure("The API fixture must be valid JSON")
    }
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

actor StateRecorder {
    private var states: [WishHUDState] = []

    func append(_ state: WishHUDState) {
        states.append(state)
    }

    func lastState() -> WishHUDState? {
        states.last
    }
}

actor InMemoryWishStore: WishHistoryStoring {
    private var archive: WishArchive
    private var recoveryWarning: Bool

    init(archive: WishArchive, recoveryWarning: Bool = false) {
        self.archive = archive
        self.recoveryWarning = recoveryWarning
    }

    func load() -> WishArchive { archive }

    func snapshot() -> WishArchive { archive }

    func merge(records: [WishRecord], region: String) {
        guard let uid = records.first?.uid else { return }
        let existing = archive.accounts[uid]?.records ?? []
        archive.accounts[uid] = WishAccountArchive(
            uid: uid,
            region: region,
            records: WishHistoryMerger.merge(existing: existing, incoming: records)
        )
        archive.activeUID = uid
    }

    func consumeRecoveryWarning() -> Bool {
        defer { recoveryWarning = false }
        return recoveryWarning
    }
}

struct StubAuthLocator: WishAuthLocating, @unchecked Sendable {
    var error: Error?

    init(error: Error? = nil) {
        self.error = error
    }

    func locate() async throws -> WishAuth {
        if let error { throw error }
        return fixtureAuth()
    }
}

actor StubWishAPI: WishSyncing {
    private let batch: WishSyncBatch
    private let error: Error?

    init(batch: WishSyncBatch = WishSyncBatch(records: [], region: "cn_gf01"), error: Error? = nil) {
        self.batch = batch
        self.error = error
    }

    func fetch(auth: WishAuth, existingIDs: Set<String>) throws -> WishSyncBatch {
        if let error { throw error }
        return batch
    }
}

actor SuspendedWishAPI: WishSyncing {
    private(set) var totalCalls = 0
    private(set) var maximumConcurrentCalls = 0
    private var activeCalls = 0
    private var firstContinuation: CheckedContinuation<Void, Never>?
    private var startedContinuation: CheckedContinuation<Void, Never>?

    func fetch(auth: WishAuth, existingIDs: Set<String>) async -> WishSyncBatch {
        totalCalls += 1
        activeCalls += 1
        maximumConcurrentCalls = max(maximumConcurrentCalls, activeCalls)
        if totalCalls == 1 {
            startedContinuation?.resume()
            startedContinuation = nil
            await withCheckedContinuation { firstContinuation = $0 }
        }
        activeCalls -= 1
        return WishSyncBatch(records: [], region: auth.region)
    }

    func waitUntilFirstCallStarts() async {
        if totalCalls > 0 { return }
        await withCheckedContinuation { startedContinuation = $0 }
    }

    func releaseFirst() {
        firstContinuation?.resume()
        firstContinuation = nil
    }
}

func archiveWithCounts(character: Int, weapon: Int) -> WishArchive {
    var records: [WishRecord] = []
    for index in 0..<character {
        records.append(.fixture(id: "\(1_000 - index)", rank: 3))
    }
    records.append(.fixture(id: "\(1_000 - character)", rank: 5))
    for index in 0..<weapon {
        records.append(.fixture(id: "\(500 - index)", rank: 3, pool: .weapon))
    }
    records.append(.fixture(id: "\(500 - weapon)", rank: 5, pool: .weapon))
    let account = WishAccountArchive(uid: "100000001", region: "cn_gf01", records: records)
    return WishArchive(activeUID: account.uid, accounts: [account.uid: account])
}

func makeService(api: any WishSyncing) -> WishRefreshService {
    WishRefreshService(
        authLocator: StubAuthLocator(),
        api: api,
        store: InMemoryWishStore(archive: WishArchive()),
        publish: { _ in }
    )
}
