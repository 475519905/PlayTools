public actor WishAuthBroker: WishAuthLocating {
    private var latest: WishAuth?

    public init() {}

    public func update(_ auth: WishAuth) {
        latest = auth
    }

    public func locate() throws -> WishAuth {
        guard let latest else {
            throw WishAuthError.notFound
        }
        return latest
    }
}
