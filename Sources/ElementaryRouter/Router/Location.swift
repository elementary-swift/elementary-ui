#if ExperimentalRouter

import BasicContainers
import _UTF8Internals

/// A URL within the app: path, query, and hash, in one string.
///
/// Paths are kept in normal form: they start with `/`, and have no empty segments and no trailing slash, so
/// `/users//1/` is `/users/1`. Query and hash are kept as written; an empty `?` or `#` is dropped.
public struct Location: Equatable {
    /// The URL: path, `?query`, and `#hash`.
    public let url: String
    /// The byte offsets where the path, and the query with its `?`, end.
    let pathEnd: Int
    let queryEnd: Int

    /// Parses an app-relative URL like `/users/1?tab=a#top`.
    ///
    /// The URL must start with `/`; URLs with a scheme or host, and `.` or `..` segments, are not supported.
    public init(_ url: String) {
        assert(url.firstByte == UInt8(ascii: "/"), "Location URLs must start with \"/\": \(url)")
        self.init(url, below: Span())
    }

    /// Parses `url` below the prefix of `match`, or below `/`.
    init(_ url: String, below match: RouteMatch?) {
        let base = match?.url ?? ""
        self.init(url, below: base.utf8Span.span.extracting(..<(match?.prefixEnd ?? 0)))
    }

    /// A URL that is already in normal form.
    init(normalized url: String) {
        (pathEnd, queryEnd) = Self.offsets(url.utf8Span.span)
        self.url = url
    }

    private init(_ url: String, below prefix: Span<UInt8>) {
        let bytes = url.utf8Span.span
        let (pathEnd, queryEnd) = Self.offsets(bytes)
        if prefix.isEmpty, Self.isNormal(bytes, pathEnd: pathEnd, queryEnd: queryEnd) {
            self.init(url: url, pathEnd: pathEnd, queryEnd: queryEnd)
        } else {
            self = Self.compose(
                prefix: prefix,
                path: bytes.extracting(..<pathEnd),
                query: bytes.extracting(min(pathEnd + 1, queryEnd)..<queryEnd),
                hash: bytes.extracting(min(queryEnd + 1, bytes.count)...)
            )
        }
    }

    private init(url: String, pathEnd: Int, queryEnd: Int) {
        self.url = url
        self.pathEnd = pathEnd
        self.queryEnd = queryEnd
    }

    /// The percent-encoded path.
    public var path: String {
        String(utf8: bytes(pathRange))
    }

    /// The query items.
    public var query: QueryItems {
        QueryItems(storage: url, range: queryRange)
    }

    /// The hash without the leading `#`, or `""`.
    public var hash: String {
        String(utf8: bytes(hashRange))
    }

    var pathRange: Range<Int> { 0..<pathEnd }
    private var queryRange: Range<Int> { min(pathEnd + 1, queryEnd)..<queryEnd }
    private var hashRange: Range<Int> { min(queryEnd + 1, url.utf8.count)..<url.utf8.count }

    @_lifetime(borrow self)
    private func bytes(_ range: Range<Int>) -> Span<UInt8> {
        url.utf8Span.span.extracting(range)
    }

    /// This location with `query` as its query.
    func replacingQuery(_ query: QueryItems) -> Location {
        let storage = query.storage
        return Location.compose(
            prefix: Span(),
            path: bytes(pathRange),
            query: storage.utf8Span.span.extracting(query.range),
            hash: bytes(hashRange)
        )
    }

    func hasSamePath(as other: Location) -> Bool {
        bytesEqual(bytes(pathRange), other.bytes(other.pathRange))
    }

    func hasSameHash(as other: Location) -> Bool {
        bytesEqual(bytes(hashRange), other.bytes(other.hashRange))
    }

    /// Whether the path is `other`'s path or, unless `exact`, below it.
    func pathMatches(_ other: Location, exact: Bool) -> Bool {
        let path = bytes(pathRange)
        let prefix = other.bytes(other.pathRange)
        if bytesEqual(path, prefix) { return true }
        if exact { return false }
        if prefix.count == 1 { return true }  // "/" contains everything
        // `&&` would capture the spans in an autoclosure
        guard path.count > prefix.count, path[prefix.count] == UInt8(ascii: "/") else { return false }
        return bytesEqual(path.extracting(..<prefix.count), prefix)
    }

    public static func == (lhs: Location, rhs: Location) -> Bool {
        lhs.url.utf8Equals(rhs.url)
    }

    private func slice(_ range: Range<Int>) -> String {
        let url = url
        return String(utf8: url.utf8Span.span.extracting(range))
    }

    /// Writes `prefix`, the segments of `path` without empty ones, then a non-empty `query` and `hash`.
    private static func compose(
        prefix: Span<UInt8>,
        path: Span<UInt8>,
        query: Span<UInt8>,
        hash: Span<UInt8>
    ) -> Location {
        var bytes = UniqueArray<UInt8>()
        bytes.append(copying: prefix)
        var scanner = PathScanner(path)
        while let range = scanner.nextSegment() {
            let segment = path.extracting(range)
            assert(!isDotSegment(segment), "Paths with \".\" or \"..\" segments are not supported")
            bytes.append(UInt8(ascii: "/"))
            bytes.append(copying: segment)
        }
        if bytes.isEmpty { bytes.append(UInt8(ascii: "/")) }
        let pathEnd = bytes.count
        if !query.isEmpty {
            bytes.append(UInt8(ascii: "?"))
            bytes.append(copying: query)
        }
        let queryEnd = bytes.count
        if !hash.isEmpty {
            bytes.append(UInt8(ascii: "#"))
            bytes.append(copying: hash)
        }
        return Location(url: String(utf8: bytes.span), pathEnd: pathEnd, queryEnd: queryEnd)
    }

    private static func offsets(_ bytes: Span<UInt8>) -> (pathEnd: Int, queryEnd: Int) {
        var pathEnd = 0
        while pathEnd < bytes.count, bytes[pathEnd] != UInt8(ascii: "?"), bytes[pathEnd] != UInt8(ascii: "#") {
            pathEnd += 1
        }
        var queryEnd = pathEnd
        while queryEnd < bytes.count, bytes[queryEnd] != UInt8(ascii: "#") {
            queryEnd += 1
        }
        return (pathEnd, queryEnd)
    }

    /// Whether `compose` would write `bytes` unchanged, so the URL can be kept as is.
    private static func isNormal(_ bytes: Span<UInt8>, pathEnd: Int, queryEnd: Int) -> Bool {
        guard pathEnd > 0, bytes[0] == UInt8(ascii: "/") else { return false }
        if pathEnd > 1 {
            var start = 1
            for end in 1...pathEnd where end == pathEnd || bytes[end] == UInt8(ascii: "/") {
                guard end > start, !isDotSegment(bytes.extracting(start..<end)) else { return false }
                start = end + 1
            }
        }
        return queryEnd != pathEnd + 1 && bytes.count != queryEnd + 1
    }

    private static func isDotSegment(_ segment: Span<UInt8>) -> Bool {
        segment.count <= 2 && segment[0] == UInt8(ascii: ".") && segment[segment.count - 1] == UInt8(ascii: ".")
    }
}

#endif
