import Foundation

enum PrintableASCII {
    static func runs(in data: Data, minimumLength: Int = 32) -> [String] {
        var result: [String] = []
        var current: [UInt8] = []

        for byte in data {
            if (0x20...0x7e).contains(byte) {
                current.append(byte)
            } else {
                append(&current, to: &result, minimumLength: minimumLength)
            }
        }
        append(&current, to: &result, minimumLength: minimumLength)
        return result
    }

    private static func append(
        _ current: inout [UInt8],
        to result: inout [String],
        minimumLength: Int
    ) {
        if current.count >= minimumLength,
           let string = String(bytes: current, encoding: .utf8) {
            result.append(string)
        }
        current.removeAll(keepingCapacity: true)
    }
}
