public enum WishCounterResult: Codable, Equatable, Sendable {
    case exact(Int)
    case lowerBound(Int)
}

