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
        var pathEnd = pathStart
        while pathEnd < bytes.count, bytes[pathEnd] != ASCII.question, bytes[pathEnd] != ASCII.hash {
            pathEnd += 1
        }
        var queryEnd = pathEnd
        while queryEnd < bytes.count, bytes[queryEnd] != ASCII.hash {
            queryEnd += 1
        }
        self.init(
            path: string(bytes.extracting(pathStart..<pathEnd)),
            query: QueryItems(text: pathEnd < queryEnd ? string(bytes.extracting((pathEnd + 1)..<queryEnd)) : ""),
            hash: queryEnd < bytes.count ? string(bytes.extracting((queryEnd + 1)...)) : ""
        )
    }

    init(path: String, query: QueryItems = .empty, hash: String = "") {
        self.path = firstByte(path) == ASCII.slash ? path : "/" + path
        self.query = query
        self.hash = hash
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
        while i < bytes.count, bytes[i] != ASCII.colon, bytes[i] != ASCII.slash, bytes[i] != ASCII.question,
            bytes[i] != ASCII.hash
        {
            i += 1
        }
        guard i + 2 < bytes.count, bytes[i] == ASCII.colon, bytes[i + 1] == ASCII.slash, bytes[i + 2] == ASCII.slash
        else { return 0 }
        i += 3
        while i < bytes.count, bytes[i] != ASCII.slash, bytes[i] != ASCII.question, bytes[i] != ASCII.hash {
            i += 1
        }
        return i
    }
}

/// Compares paths ignoring trailing slashes.
func pathsEqual(_ lhs: String, _ rhs: String) -> Bool {
    let lhs = lhs.utf8Span.span
    let rhs = rhs.utf8Span.span
    return utf8Equal(lhs.extracting(..<trimmedEnd(lhs)), rhs.extracting(..<trimmedEnd(rhs)))
}

/// Whether `path` is `prefix` or lies below it (segment-wise), ignoring trailing slashes.
func pathHasPrefix(_ path: String, _ prefix: String) -> Bool {
    let path = path.utf8Span.span
    let prefix = prefix.utf8Span.span
    let prefixEnd = trimmedEnd(prefix)
    if prefixEnd == 0 { return true }  // "/" contains everything
    let pathEnd = trimmedEnd(path)
    guard pathEnd >= prefixEnd, utf8Equal(path.extracting(..<prefixEnd), prefix.extracting(..<prefixEnd)) else {
        return false
    }
    return pathEnd == prefixEnd || path[prefixEnd] == ASCII.slash
}

/// The end of `path` without trailing slashes.
private func trimmedEnd(_ path: Span<UInt8>) -> Int {
    var end = path.count
    while end > 0, path[end - 1] == ASCII.slash {
        end -= 1
    }
    return end
}

#endif
