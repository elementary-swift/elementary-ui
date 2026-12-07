#if ExperimentalRouter

import _UTF8Internals

/// The query of a location (without the leading `?`), as written.
///
/// Lookups scan the text in place; values are decoded only when read. Keys are compared as written.
public struct QueryItems: Equatable, CustomStringConvertible {
    let text: String

    init(text: String) {
        self.text = text
    }

    /// Creates query items from a query string, with or without the leading `?`.
    public init(_ query: String) {
        text = query.firstByte == UInt8(ascii: "?") ? String(utf8: query.utf8Span.span.extracting(1...)) : query
    }

    /// An empty query.
    public static var empty: QueryItems { QueryItems(text: "") }

    /// Whether the query has no items.
    public var isEmpty: Bool { text.isEmpty }

    /// The query, without the leading `?`.
    public var description: String { text }

    /// The first decoded value for `key`, or `nil` if the key is missing. A key without `=` has the value `""`.
    public subscript(key: String) -> String? {
        var result: String?
        forEachValue(of: key) { value in
            result = URLComponent.query.decodedString(value)
            return false
        }
        return result
    }

    /// All decoded values for `key`, in order.
    public func values(for key: String) -> [String] {
        var result: [String] = []
        forEachValue(of: key) { value in
            result.append(URLComponent.query.decodedString(value))
            return true
        }
        return result
    }

    /// Reads `key` into `value` if it is present and parses; otherwise leaves `value` as it is.
    public func read<Value: QueryValue>(_ key: String, into value: inout Value) {
        if let read = Value(query: self, key: key) { value = read }
    }

    public static func == (lhs: QueryItems, rhs: QueryItems) -> Bool {
        lhs.text.utf8Equals(rhs.text)
    }

    /// Calls `body` with each item's raw key and value until it returns `false`.
    func forEachItem(_ body: (_ key: Span<UInt8>, _ value: Span<UInt8>) -> Bool) {
        var scanner = QueryScanner(text.utf8Span.span)
        while let item = scanner.next() {
            guard body(scanner.bytes.extracting(item.key), scanner.bytes.extracting(item.value)) else { return }
        }
    }

    /// Calls `body` with each raw value of `key` until it returns `false`.
    func forEachValue(of key: String, _ body: (_ value: Span<UInt8>) -> Bool) {
        let key = key.utf8Span
        forEachItem { itemKey, value in
            bytesEqual(itemKey, key.span) ? body(value) : true
        }
    }
}

#endif
