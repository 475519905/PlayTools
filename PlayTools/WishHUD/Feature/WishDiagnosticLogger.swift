import Foundation

final class WishDiagnosticLogger: @unchecked Sendable {
    private let fileURL: URL
    private let queue = DispatchQueue(label: "io.playcover.wishhud.diagnostics")

    init(userHomeDirectoryPath: String) {
        fileURL = URL(fileURLWithPath: userHomeDirectoryPath, isDirectory: true)
            .appendingPathComponent(
                "Library/Containers/com.miHoYo.Yuanshen/Data/Documents/WishHUD-diagnostic.log"
            )
    }

    func log(_ event: String) {
        queue.async { [fileURL] in
            let line = "\(ISO8601DateFormatter().string(from: Date())) \(event)\n"
            guard let data = line.data(using: .utf8) else { return }
            try? FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if FileManager.default.fileExists(atPath: fileURL.path),
               let handle = try? FileHandle(forWritingTo: fileURL) {
                defer { try? handle.close() }
                try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            } else {
                try? data.write(to: fileURL, options: .atomic)
            }
        }
    }
}

struct DiagnosticWishSyncer: WishSyncing {
    let client: WishAPIClient
    let logger: WishDiagnosticLogger

    func fetch(auth: WishAuth, existingIDs: Set<String>) async throws -> WishSyncBatch {
        logger.log(
            "api:begin source-fields=\(auth.sourceQueryItems.count) auth-length=\(auth.authKey.count)"
        )
        do {
            let batch = try await client.fetch(auth: auth, existingIDs: existingIDs)
            logger.log("api:success records=\(batch.records.count)")
            return batch
        } catch {
            if let apiError = error as? WishAPIError {
                switch apiError {
                case let .authentication(retcode):
                    logger.log("api:error authentication retcode=\(retcode)")
                case .invalidResponse:
                    logger.log("api:error invalid-response")
                case .rateLimited:
                    logger.log("api:error rate-limited")
                case let .server(status):
                    logger.log("api:error server status=\(status)")
                }
            } else {
                logger.log("api:error type=\(String(reflecting: type(of: error)))")
            }
            throw error
        }
    }
}

extension WishHUDStatus {
    var diagnosticName: String {
        switch self {
        case .idle: return "idle"
        case .loading: return "loading"
        case .success: return "success"
        case .needsWishHistory: return "needs-wish-history"
        case .offline: return "offline"
        case .failed: return "failed"
        }
    }
}
