#if ExperimentalRouter

import BasicContainers
import _UTF8Internals

/// A URL within the app: path, query, and hash, in one string.
///
/// Paths are kept in normal form: they start with `/`, and have no empty segments and no trailing slash, so
/// `/users//1/` is `/users/1`. Query and hash are kept as written.
public struct Location: Equatable {
    /// The URL: path, `?query`, and `#hash`.
    public let url: String
    /// The byte offset where the path ends.
    let pathEnd: Int
    /// The byte offset where the query (including its `?`) ends.
    let queryEnd: Int

    /// Parses an app-relative URL like `/users/1?tab=a#top`.
    ///
    /// The URL must start with `/`; URLs with a scheme or host, and `.` or `..` segments, are not supported.
    public init(_ url: String) {
        assert(url.firstByte == UInt8(ascii: "/"), "Location URLs must start with \"/\": \(url)")
        self.init(parsing: url, below: "")
    }

    /// Parses `url` as a URL below the path `prefix`, which must be in normal form.
    init(parsing url: String, below prefix: String) {
        let text = url
        let bytes = text.utf8Span.span
        var pathEnd = 0
        while pathEnd < bytes.count, bytes[pathEnd] != UInt8(ascii: "?"), bytes[pathEnd] != UInt8(ascii: "#") {
            pathEnd += 1
        }
        var queryEnd = pathEnd
        while queryEnd < bytes.count, bytes[queryEnd] != UInt8(ascii: "#") {
            queryEnd += 1
        }

        let prefixText = prefix
        var builder = LocationBuilder()
        builder.appendPath(prefixText.utf8Span.span)
        builder.appendPath(normalizing: bytes.extracting(0..<pathEnd))
        builder.endPath()
        builder.appendQuery(bytes.extracting(min(pathEnd + 1, queryEnd)..<queryEnd))
        builder.appendHash(bytes.extracting(min(queryEnd + 1, bytes.count)...))
        self = builder.finish()
    }

    init(url: String, pathEnd: Int, queryEnd: Int) {
        self.url = url
        self.pathEnd = pathEnd
        self.queryEnd = queryEnd
    }

    /// The percent-encoded path.
    public var path: String {
        let url = url
        return String(utf8: url.utf8Span.span.extracting(pathRange))
    }

    /// The query items.
    public var query: QueryItems {
        QueryItems(storage: url, range: queryRange)
    }

    /// The hash without the leading `#`, or `""`.
    public var hash: String {
        let url = url
        return String(utf8: url.utf8Span.span.extracting(hashRange))
    }

    var pathRange: Range<Int> { 0..<pathEnd }
    var queryRange: Range<Int> { min(pathEnd + 1, queryEnd)..<queryEnd }
    var hashRange: Range<Int> {
        let count = url.utf8Span.count
        return min(queryEnd + 1, count)..<count
    }

    /// This location with `query` as its query.
    func replacingQuery(_ query: QueryItems) -> Location {
        let url = url
        let bytes = url.utf8Span.span
        let storage = query.storage
        var builder = LocationBuilder()
        builder.appendPath(bytes.extracting(pathRange))
        builder.endPath()
        builder.appendQuery(storage.utf8Span.span.extracting(query.range))
        builder.appendHash(bytes.extracting(hashRange))
        return builder.finish()
    }

    func hasSamePath(as other: Location) -> Bool {
        let lhs = url
        let rhs = other.url
        return bytesEqual(lhs.utf8Span.span.extracting(pathRange), rhs.utf8Span.span.extracting(other.pathRange))
    }

    func hasSameHash(as other: Location) -> Bool {
        let lhs = url
        let rhs = other.url
        return bytesEqual(lhs.utf8Span.span.extracting(hashRange), rhs.utf8Span.span.extracting(other.hashRange))
    }

    /// Whether the path is `prefix`'s path or, unless `exact`, below it.
    func pathMatches(_ prefix: Location, exact: Bool) -> Bool {
        let pathText = url
        let prefixText = prefix.url
        let path = pathText.utf8Span.span.extracting(pathRange)
        let prefix = prefixText.utf8Span.span.extracting(prefix.pathRange)
        if bytesEqual(path, prefix) { return true }
        guard !exact else { return false }
        if prefix.count == 1 { return true }  // "/" contains everything
        return path.count > prefix.count && path[prefix.count] == UInt8(ascii: "/")
            && bytesEqual(path.extracting(..<prefix.count), prefix)
    }

    public static func == (lhs: Location, rhs: Location) -> Bool {
        lhs.url.utf8Equals(rhs.url)
    }
}

/// Builds a ``Location``: path first, then query, then hash.
struct LocationBuilder: ~Copyable {
    private var bytes = UniqueArray<UInt8>()
    private var pathEnd = 0
    private var queryEnd: Int?

    /// Appends a path in normal form: `""` or `/segment…`.
    mutating func appendPath(_ path: Span<UInt8>) {
        bytes.append(copying: path)
    }

    /// Appends the segments of `path`, dropping empty ones.
    mutating func appendPath(normalizing path: Span<UInt8>) {
        var scanner = PathScanner(path)
        while let segment = scanner.nextSegment() {
            assert(!isDotSegment(path.extracting(segment)), "Paths with \".\" or \"..\" segments are not supported")
            bytes.append(UInt8(ascii: "/"))
            bytes.append(copying: path.extracting(segment))
        }
    }

    private func isDotSegment(_ segment: Span<UInt8>) -> Bool {
        segment.count <= 2 && segment[0] == UInt8(ascii: ".") && segment[segment.count - 1] == UInt8(ascii: ".")
    }

    mutating func endPath() {
        if bytes.isEmpty { bytes.append(UInt8(ascii: "/")) }
        pathEnd = bytes.count
    }

    /// Appends `?query`, or nothing for an empty query.
    mutating func appendQuery(_ query: Span<UInt8>) {
        guard !query.isEmpty else { return }
        bytes.append(UInt8(ascii: "?"))
        bytes.append(copying: query)
    }

    /// Ends the query and appends `#hash`, or nothing for an empty hash.
    mutating func appendHash(_ hash: Span<UInt8>) {
        queryEnd = bytes.count
        guard !hash.isEmpty else { return }
        bytes.append(UInt8(ascii: "#"))
        bytes.append(copying: hash)
    }

    consuming func finish() -> Location {
        Location(url: String(utf8: bytes.span), pathEnd: pathEnd, queryEnd: queryEnd ?? bytes.count)
    }
}

#endif
