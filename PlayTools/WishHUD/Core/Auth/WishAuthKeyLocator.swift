import Foundation

public struct WishAuthKeyLocator: Sendable {
    public init() {}

    public func locate(in rootURL: URL, modifiedAfter: Date) throws -> WishAuth {
        let keys: [URLResourceKey] = [.isRegularFileKey, .contentModificationDateKey]
        guard let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            throw WishAuthError.notFound
        }

        var candidates: [(url: URL, date: Date)] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard Self.shouldIncludeCandidate(
                path: url.path,
                isRegularFile: values?.isRegularFile,
                modificationDate: values?.contentModificationDate,
                modifiedAfter: modifiedAfter
            ) else {
                continue
            }
            candidates.append((url, values?.contentModificationDate ?? .distantPast))
        }

        for candidate in candidates.sorted(by: { $0.date > $1.date }).prefix(500) {
            guard let data = try? Data(contentsOf: candidate.url, options: .mappedIfSafe) else {
                continue
            }
            if let auth = try? Self.extract(from: data) {
                return auth
            }
        }
        throw WishAuthError.notFound
    }

    static func shouldIncludeCandidate(
        path: String,
        isRegularFile: Bool?,
        modificationDate: Date?,
        modifiedAfter: Date
    ) -> Bool {
        guard path.contains("/Records/"), isRegularFile != false else {
            return false
        }
        if modifiedAfter == .distantPast {
            return true
        }
        guard let modificationDate else {
            return false
        }
        return modificationDate > modifiedAfter
    }

    public static func extract(from data: Data) throws -> WishAuth {
        for run in PrintableASCII.runs(in: data) {
            for candidate in urls(in: run) {
                if let auth = try? parse(candidate) {
                    return auth
                }
            }
        }
        throw WishAuthError.invalidCandidate
    }

    private static func urls(in run: String) -> [String] {
        let pattern = #"https://[A-Za-z0-9._~:/?#\[\]@!$&'()*+,;=%-]+"#
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(run.startIndex..<run.endIndex, in: run)
        return expression.matches(in: run, range: range).compactMap { match in
            guard let swiftRange = Range(match.range, in: run) else { return nil }
            return String(run[swiftRange])
        }
    }

    private static func parse(_ rawCandidate: String) throws -> WishAuth {
        let normalized = rawCandidate.replacingOccurrences(of: "&amp;", with: "&")
        guard let components = URLComponents(string: normalized),
              components.scheme == "https",
              let host = components.host?.lowercased(),
              host == "mihoyo.com" || host.hasSuffix(".mihoyo.com") else {
            throw WishAuthError.invalidCandidate
        }

        let values = Dictionary(
            components.queryItems?.map { ($0.name, $0.value ?? "") } ?? [],
            uniquingKeysWith: { _, newest in newest }
        )
        guard values["game_biz"] == "hk4e_cn" else {
            throw WishAuthError.unsupportedRegion
        }
        guard let authKey = values["authkey"], !authKey.isEmpty,
              let region = values["region"], region.hasPrefix("cn_") else {
            throw WishAuthError.invalidCandidate
        }

        let allowedSourceKeys: Set<String> = [
            "win_mode", "no_joypad_close", "authkey_ver", "sign_type",
            "auth_appid", "gacha_id", "timestamp", "lang", "device_type",
            "game_version", "plat_type", "region", "game_biz"
        ]
        let sourceQueryItems = values.filter { allowedSourceKeys.contains($0.key) }

        return WishAuth(
            authKey: authKey,
            region: region,
            language: values["lang"].flatMap { $0.isEmpty ? nil : $0 } ?? "zh-cn",
            sourceQueryItems: sourceQueryItems
        )
    }
}
