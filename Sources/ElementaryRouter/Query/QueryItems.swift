#if ExperimentalRouter

/// The query of a location (without the leading `?`), as written.
///
/// Lookups scan the text in place; keys and values are percent-decoded (`+` as space) when compared or read.
public struct QueryItems: Equatable, CustomStringConvertible {
    /// The text that contains the query, such as a whole URL.
    let storage: String
    /// The byte range of the query in `storage`.
    let range: Range<Int>

    init(storage: String, range: Range<Int>) {
        self.storage = storage
        self.range = range
    }

    /// Creates query items from a query string, with or without the leading `?`.
    public init(_ query: String) {
        let count = query.utf8Span.count
        self.init(storage: query, range: (query.firstByte == UInt8(ascii: "?") ? 1 : 0)..<count)
    }

    /// An empty query.
    public static var empty: QueryItems { QueryItems(storage: "", range: 0..<0) }

    /// Whether the query has no items.
    public var isEmpty: Bool { range.isEmpty }

    /// The query, without the leading `?`.
    public var description: String {
        let storage = storage
        return String(utf8: storage.utf8Span.span.extracting(range))
    }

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
        let lhsText = lhs.storage
        let rhsText = rhs.storage
        return bytesEqual(lhsText.utf8Span.span.extracting(lhs.range), rhsText.utf8Span.span.extracting(rhs.range))
    }

    /// Calls `body` with each item's raw key and value until it returns `false`.
    func forEachItem(_ body: (_ key: Span<UInt8>, _ value: Span<UInt8>) -> Bool) {
        let storage = storage
        var scanner = QueryScanner(storage.utf8Span.span.extracting(range))
        while let item = scanner.next() {
            guard body(scanner.bytes.extracting(item.key), scanner.bytes.extracting(item.value)) else { return }
        }
    }

    /// Calls `body` with each raw value of `key` until it returns `false`.
    func forEachValue(of key: String, _ body: (_ value: Span<UInt8>) -> Bool) {
        let key = key.utf8Span
        forEachItem { itemKey, value in
            URLComponent.query.decodes(itemKey, to: key.span) ? body(value) : true
        }
    }
}

#endif
