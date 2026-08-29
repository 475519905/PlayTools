import Foundation

public actor WishRefreshService {
    private let authLocator: any WishAuthLocating
    private let api: any WishSyncing
    private let store: any WishHistoryStoring
    private let publish: @Sendable (WishHUDState) async -> Void
    private var lastCounts: WishHUDCounts?
    private var refreshing = false
    private var pending = false

    public init(
        authLocator: any WishAuthLocating,
        api: any WishSyncing,
        store: any WishHistoryStoring,
        publish: @escaping @Sendable (WishHUDState) async -> Void
    ) {
        self.authLocator = authLocator
        self.api = api
        self.store = store
        self.publish = publish
    }

    public func loadPersisted() async {
        do {
            let archive = try await store.load()
            lastCounts = counts(from: archive)
            if await store.consumeRecoveryWarning() {
                await publish(WishHUDState(
                    counts: lastCounts,
                    status: .failed("本地记录已重置")
                ))
            } else {
                await publish(WishHUDState(counts: lastCounts, status: .idle))
            }
        } catch {
            await publish(WishHUDState(counts: lastCounts, status: .failed("本地存储错误")))
        }
    }

    public func refresh() async {
        if refreshing {
            pending = true
            return
        }

        refreshing = true
        repeat {
            pending = false
            await performRefresh()
        } while pending
        refreshing = false
    }

    private func performRefresh() async {
        await publish(WishHUDState(counts: lastCounts, status: .loading))
        do {
            let auth = try await authLocator.locate()
            let current = try await store.load()
            let existingIDs = Set(
                current.accounts.values.flatMap { account in
                    account.records.map(\.id)
                }
            )
            let batch = try await api.fetch(auth: auth, existingIDs: existingIDs)
            if !batch.records.isEmpty {
                try await store.merge(records: batch.records, region: batch.region)
            }
            let updated = try await store.snapshot()
            lastCounts = counts(from: updated)
            await publish(WishHUDState(counts: lastCounts, status: .success))
        } catch {
            await publish(WishHUDState(counts: lastCounts, status: status(for: error)))
        }
    }

    private func counts(from archive: WishArchive) -> WishHUDCounts? {
        guard let activeUID = archive.activeUID,
              let account = archive.accounts[activeUID] else {
            return nil
        }
        return WishHUDCounts(
            character: WishCounter.calculate(records: account.records(for: .limitedCharacter)),
            weapon: WishCounter.calculate(records: account.records(for: .weapon))
        )
    }

    private func status(for error: Error) -> WishHUDStatus {
        if error is WishAuthError {
            return .needsWishHistory
        }
        if let apiError = error as? WishAPIError,
           case .authentication = apiError {
            return .needsWishHistory
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut,
                 .cannotConnectToHost, .cannotFindHost:
                return .offline
            default:
                break
            }
        }
        return .failed("刷新失败")
    }
}
