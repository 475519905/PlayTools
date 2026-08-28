public enum WishHistoryMerger {
    public static func merge(existing: [WishRecord], incoming: [WishRecord]) -> [WishRecord] {
        var recordsByID = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
        for record in incoming {
            recordsByID[record.id] = record
        }
        return recordsByID.values.sorted(by: WishRecord.newestFirst)
    }
}

