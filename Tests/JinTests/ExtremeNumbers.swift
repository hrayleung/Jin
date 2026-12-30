import Foundation

/// Copies of a JSON object, each with one of its numbers replaced by one that doesn't belong there.
///
/// Swift stops the app on a bad array size, index or conversion, and `try?` can't catch that. A test only has to read
/// every copy to show that none of them does.
enum ExtremeNumbers {
    private static let values: [Any] = [-1, 0, 7, 1 << 31, 1 << 40, Int.max, Int.min, 1e30]

    static func variants(of object: [String: Any]) -> [[String: Any]] {
        copies(of: object).compactMap { $0 as? [String: Any] }
    }

    private static func copies(of value: Any) -> [Any] {
        switch value {
        case let object as [String: Any]:
            return object.keys.sorted().flatMap { key -> [Any] in
                copies(of: object[key]!).map { object.merging([key: $0]) { $1 } }
            }
        case let list as [Any]:
            return list.indices.flatMap { index -> [Any] in
                copies(of: list[index]).map { replacement in
                    var copy = list
                    copy[index] = replacement
                    return copy
                }
            }
        case is NSNumber:
            return values
        default:
            return []
        }
    }
}
