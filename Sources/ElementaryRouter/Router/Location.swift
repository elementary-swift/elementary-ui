#if ExperimentalRouter

import _UTF8Internals

/// A URL location within the app: path, query, and hash.
public struct Location: Equatable {
    /// The (still percent-encoded) path, always starting with `/`.
    public let path: String
    /// The query items (without the leading `?`).
    public let query: QueryItems
    /// The hash without the leading `#`, or `""`.
    public let hash: String

    /// Parses a location from a URL string like `/users/1?tab=a#top`.
    ///
    /// Scheme and host, if present, are ignored. A missing leading `/` is added.
    public init(_ url: String) {
        let bytes = url.utf8Span.span
        let pathStart = Self.pathStart(bytes)
        let pathEnd = Self.index(of: UInt8(ascii: "?"), or: UInt8(ascii: "#"), in: bytes, from: pathStart)
        let queryEnd = Self.index(of: UInt8(ascii: "#"), or: UInt8(ascii: "#"), in: bytes, from: pathEnd)
        self.init(
            path: String(utf8: bytes.extracting(pathStart..<pathEnd)),
            query: QueryItems(text: pathEnd < queryEnd ? String(utf8: bytes.extracting((pathEnd + 1)..<queryEnd)) : ""),
            hash: queryEnd < bytes.count ? String(utf8: bytes.extracting((queryEnd + 1)...)) : ""
        )
    }

    init(path: String, query: QueryItems = .empty, hash: String = "") {
        self.path = path.firstByte == UInt8(ascii: "/") ? path : "/" + path
        self.query = query
        self.hash = hash
    }

    /// `url` below `prefix`, unless `url` is only a query or hash.
    init(joining prefix: String, _ url: String) {
        switch url.firstByte {
        case nil, UInt8(ascii: "/"), UInt8(ascii: "?"), UInt8(ascii: "#"): self.init(prefix + url)
        default: self.init(prefix + "/" + url)
        }
    }

    /// The full URL: path, `?query`, and `#hash`.
    public var url: String {
        var url = path
        if !query.isEmpty {
            url += "?"
            url += query.text
        }
        if !hash.isEmpty {
            url += "#"
            url += hash
        }
        return url
    }

    public static func == (lhs: Location, rhs: Location) -> Bool {
        lhs.path.utf8Equals(rhs.path) && lhs.query == rhs.query && lhs.hash.utf8Equals(rhs.hash)
    }

    /// Where the path starts: after `scheme://host` if the URL has one.
    private static func pathStart(_ bytes: Span<UInt8>) -> Int {
        var i = 0
        while i < bytes.count, isSchemeByte(bytes[i]) {
            i += 1
        }
        guard i > 0, i + 2 < bytes.count, bytes[i] == UInt8(ascii: ":"), bytes[i + 1] == UInt8(ascii: "/"),
            bytes[i + 2] == UInt8(ascii: "/")
        else { return 0 }
        i += 3
        while i < bytes.count, bytes[i] != UInt8(ascii: "/"), bytes[i] != UInt8(ascii: "?"), bytes[i] != UInt8(ascii: "#") {
            i += 1
        }
        return i
    }

    private static func isSchemeByte(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
            UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "+"), UInt8(ascii: "-"), UInt8(ascii: "."):
            true
        default: false
        }
    }

    private static func index(of byte: UInt8, or other: UInt8, in bytes: Span<UInt8>, from start: Int) -> Int {
        var i = start
        while i < bytes.count, bytes[i] != byte, bytes[i] != other {
            i += 1
        }
        return i
    }
}

#endif
