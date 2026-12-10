#if ExperimentalRouter

import BasicContainers
import _UTF8Internals

/// Typed query parameters: a value that reads from, and writes to, the query of a URL.
///
/// Declare them with the ``QueryParams()`` macro, or conform by hand:
///
/// ```swift
/// struct SearchQuery: QueryParams {
///     var q: String? = nil
///     var page: Int = 1
///
///     init(query: QueryItems) {
///         query.read("q", into: &q)
///         query.read("page", into: &page)
///     }
///
///     func write(to query: inout QueryWriter) {
///         query.write("q", q)
///         query.write("page", page, default: 1)
///     }
/// }
/// ```
///
/// Missing or malformed values keep their defaults. When a router merges parameters into a query, it keeps the
/// items whose keys the parameters do not write.
public protocol QueryParams: Equatable {
    /// Reads the parameters from `query`.
    init(query: QueryItems)
    /// Writes every parameter.
    func write(to query: inout QueryWriter)
}

public extension QueryParams {
    /// The written query, without the leading `?`.
    var queryItems: QueryItems {
        var writer = QueryWriter(keeping: .empty)
        write(to: &writer)
        return writer.finish()
    }

    /// A copy changed by `update`.
    ///
    /// ```swift
    /// RouterAnchor(to: .query(query.updating { $0.page += 1 })) { "Next" }
    /// ```
    func updating(_ update: (inout Self) -> Void) -> Self {
        var copy = self
        update(&copy)
        return copy
    }
}

extension QueryParams {
    /// The path of `location` with these parameters written over its query, keeping the items whose keys they do
    /// not write. The hash is dropped.
    func merged(into location: Location) -> Location {
        var writer = QueryWriter(below: location)
        write(to: &writer)
        return writer.finishLocation()
    }
}

/// A type that a query parameter can have: any ``RouteParameter``, an optional, or an array of one.
public protocol QueryValue {
    /// Reads the value for `key`. Returns `nil` if the key is missing or its value does not parse.
    init?(query: QueryItems, key: String)
    /// Appends the value for `key`.
    func write(to query: inout QueryWriter, key: String)
    /// Whether two values are equal. Strings compare their UTF-8 bytes, which keeps Unicode normalization out of
    /// Embedded builds; the generated `==` of routes and query parameters uses this.
    static func _routeValuesEqual(_ lhs: Self, _ rhs: Self) -> Bool
}

/// Used by the `==` that `@Route` and `@QueryParams` generate.
@inlinable
public func __routeValuesEqual<Value: QueryValue>(_ lhs: Value, _ rhs: Value) -> Bool {
    Value._routeValuesEqual(lhs, rhs)
}

public extension RouteParameter {
    /// Reads the first value for `key`.
    init?(query: QueryItems, key: String) {
        var result: Self?
        query.forEachValue(of: key) { value in
            result = Self(queryValue: value)
            return false
        }
        guard let result else { return nil }
        self = result
    }

    func write(to query: inout QueryWriter, key: String) {
        query.append(key, routeParameter)
    }

    @inlinable
    static func _routeValuesEqual(_ lhs: Self, _ rhs: Self) -> Bool {
        lhs == rhs
    }
}

extension RouteParameter {
    init?(queryValue raw: Span<UInt8>) {
        guard
            let value = URLComponent.query.decode(
                raw,
                { text -> Self? in
                    guard let text else { return nil }
                    return Self(routeParameter: text)
                }
            )
        else { return nil }
        self = value
    }
}

extension Optional: QueryValue where Wrapped: RouteParameter {
    public init?(query: QueryItems, key: String) {
        guard let value = Wrapped(query: query, key: key) else { return nil }
        self = value
    }

    public func write(to query: inout QueryWriter, key: String) {
        self?.write(to: &query, key: key)
    }

    @inlinable
    public static func _routeValuesEqual(_ lhs: Self, _ rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil): true
        case let (lhs?, rhs?): Wrapped._routeValuesEqual(lhs, rhs)
        default: false
        }
    }
}

extension Array: QueryValue where Element: RouteParameter {
    /// Reads every value for `key` that parses.
    public init?(query: QueryItems, key: String) {
        var result: [Element]?
        query.forEachValue(of: key) { value in
            if result == nil { result = [] }
            if let element = Element(queryValue: value) { result?.append(element) }
            return true
        }
        guard let result else { return nil }
        self = result
    }

    public func write(to query: inout QueryWriter, key: String) {
        for element in self {
            element.write(to: &query, key: key)
        }
    }

    @inlinable
    public static func _routeValuesEqual(_ lhs: Self, _ rhs: Self) -> Bool {
        guard lhs.count == rhs.count else { return false }
        for i in lhs.indices where !Element._routeValuesEqual(lhs[i], rhs[i]) {
            return false
        }
        return true
    }
}

/// Writes query items for ``QueryParams/write(to:)``. Keys and values are percent-encoded as needed.
public struct QueryWriter: ~Copyable {
    /// A path and `?` when writing a location, then the query.
    var bytes = UniqueArray<UInt8>()
    /// Where the query starts in `bytes`.
    private let queryStart: Int
    private let kept: QueryItems
    private var writtenKeys = UniqueArray<String>()

    init(keeping kept: QueryItems) {
        self.kept = kept
        queryStart = 0
    }

    /// A writer for a location with the path of `location`, keeping its query items whose keys are not written.
    init(below location: Location) {
        let url = location.url
        bytes.append(copying: url.utf8Span.span.extracting(location.pathRange))
        bytes.append(UInt8(ascii: "?"))
        queryStart = bytes.count
        kept = location.query
    }

    /// Writes `value` for `key`.
    public mutating func write(_ key: String, _ value: some QueryValue) {
        markWritten(key)
        value.write(to: &self, key: key)
    }

    /// Writes `value` for `key`, unless it writes the same as `defaultValue`.
    ///
    /// A value that writes nothing (like `nil`) reads back as the default, so optionals should default to `nil`.
    public mutating func write<Value: QueryValue>(_ key: String, _ value: Value, default defaultValue: Value) {
        markWritten(key)
        let start = bytes.count
        value.write(to: &self, key: key)
        let middle = bytes.count
        defaultValue.write(to: &self, key: key)
        let isDefault = bytesEqual(written(start..<middle), written(middle..<bytes.count))
        bytes.removeLast(bytes.count - (isDefault ? start : middle))
    }

    /// Appends one `key=value` item. An empty value writes a bare key (`?debug`), never `?debug=`.
    public mutating func append(_ key: String, _ value: String) {
        markWritten(key)
        appendSeparator()
        URLComponent.query.encode(key, into: &bytes)
        if !value.isEmpty {
            bytes.append(UInt8(ascii: "="))
            URLComponent.query.encode(value, into: &bytes)
        }
    }

    /// The written items, followed by the kept items whose keys were not written.
    consuming func finish() -> QueryItems {
        appendKept()
        return QueryItems(storage: String(utf8: bytes.span), range: queryStart..<bytes.count)
    }

    /// The location of a writer created with ``init(below:)``.
    consuming func finishLocation() -> Location {
        appendKept()
        if bytes.count == queryStart { bytes.removeLast() }
        return Location(normalized: String(utf8: bytes.span))
    }

    private mutating func appendKept() {
        kept.forEachItem { key, value in
            if !wasWritten(key) {
                appendSeparator()
                bytes.append(copying: key)
                if !value.isEmpty {
                    bytes.append(UInt8(ascii: "="))
                    bytes.append(copying: value)
                }
            }
            return true
        }
    }

    private func wasWritten(_ rawKey: Span<UInt8>) -> Bool {
        for i in writtenKeys.indices {
            let written = writtenKeys[i]
            if URLComponent.query.decodes(rawKey, to: written.utf8Span.span) { return true }
        }
        return false
    }

    /// Marks `key` so that merging drops the kept items with that key.
    private mutating func markWritten(_ key: String) {
        if !writtenKeys.isEmpty, writtenKeys[writtenKeys.count - 1].utf8Equals(key) { return }
        writtenKeys.append(key)
    }

    /// The bytes written in `range`, without their leading separator.
    @_lifetime(borrow self)
    private func written(_ range: Range<Int>) -> Span<UInt8> {
        let separator = range.lowerBound > queryStart && !range.isEmpty ? 1 : 0
        return bytes.span.extracting((range.lowerBound + separator)..<range.upperBound)
    }

    private mutating func appendSeparator() {
        if bytes.count > queryStart { bytes.append(UInt8(ascii: "&")) }
    }
}

#endif
