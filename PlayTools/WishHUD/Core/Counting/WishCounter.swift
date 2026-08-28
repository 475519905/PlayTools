public enum WishCounter {
    public static func calculate(records: [WishRecord]) -> WishCounterResult {
        let sorted = records.sorted(by: WishRecord.newestFirst)
        var count = 0

        for record in sorted {
            if record.rank == 5 {
                return .exact(count)
            }
            count += 1
        }

        return .lowerBound(count)
    }
}

