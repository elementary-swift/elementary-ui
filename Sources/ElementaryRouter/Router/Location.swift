/// A URL location within the app: path, query, and hash as raw UTF-8 bytes.
public struct Location: Equatable {
    var pathBytes: [UInt8]
    /// The query items (without the leading `?`).
    public var query: QueryItems
    var hashBytes: [UInt8]

    init(pathBytes: [UInt8], query: QueryItems = .empty, hashBytes: [UInt8] = []) {
        self.pathBytes = pathBytes.first == ._slash ? pathBytes : [._slash] + pathBytes
        self.query = query
        self.hashBytes = hashBytes
    }

    /// Parses a location from a URL string like `/users/1?tab=a#top`.
    ///
    /// Scheme and host, if present, are ignored.
    public init(_ url: String) {
        var url = url
        self = url.withUTF8 { Location(url: $0.span) }
    }

    init(url bytes: Span<UInt8>) {
        var start = 0
        if let schemeEnd = Self.schemeEnd(bytes) {
            start = bytes._firstIndex(from: schemeEnd) { $0 == ._slash || $0 == ._question || $0 == ._hash }
        }
        let pathEnd = bytes._firstIndex(from: start) { $0 == ._question || $0 == ._hash }
        var queryEnd = pathEnd
        if pathEnd < bytes.count, bytes[pathEnd] == ._question {
            queryEnd = bytes._firstIndex(from: pathEnd + 1) { $0 == ._hash }
        }
        self.init(
            pathBytes: bytes.extracting(start..<pathEnd)._array,
            query: QueryItems(bytes: pathEnd < queryEnd ? bytes.extracting((pathEnd + 1)..<queryEnd)._array : []),
            hashBytes: queryEnd < bytes.count ? bytes.extracting((queryEnd + 1)...)._array : []
        )
    }

    /// The end of `scheme://` if the URL starts with one.
    private static func schemeEnd(_ bytes: Span<UInt8>) -> Int? {
        var i = 0
        while i + 2 < bytes.count {
            if bytes[i] == ._slash { return nil }
            if bytes[i] == UInt8(ascii: ":"), bytes[i + 1] == ._slash, bytes[i + 2] == ._slash {
                return i + 3
            }
            i += 1
        }
        return nil
    }

    /// The (still percent-encoded) path, always starting with `/`.
    public var path: String { String(decoding: pathBytes, as: UTF8.self) }

    /// The hash without the leading `#`, or `""`.
    public var hash: String { String(decoding: hashBytes, as: UTF8.self) }

    /// The full URL string: path, `?query` and `#hash`.
    public var url: String { String(decoding: urlBytes, as: UTF8.self) }

    var urlBytes: [UInt8] {
        var bytes = pathBytes
        if !query.isEmpty {
            bytes.append(._question)
            bytes.append(contentsOf: query.bytes)
        }
        if !hashBytes.isEmpty {
            bytes.append(._hash)
            bytes.append(contentsOf: hashBytes)
        }
        return bytes
    }

    /// Parses the path as a route type mounted at `/`.
    public func route<R: Routes>(_: R.Type) -> R? {
        var parser = RouteParser(pathBytes.span)
        return R._parse(&parser)
    }
}

/// Compares paths ignoring trailing slashes.
func _pathsEqual(_ a: Span<UInt8>, _ b: Span<UInt8>) -> Bool {
    a.extracting(..<a._trimmedSlashEnd)._equals(b.extracting(..<b._trimmedSlashEnd))
}

/// Whether `path` is `prefix` or lies below it (segment-wise), ignoring trailing slashes.
func _pathHasPrefix(_ path: Span<UInt8>, _ prefix: Span<UInt8>) -> Bool {
    let prefixEnd = prefix._trimmedSlashEnd
    if prefixEnd == 0 { return true }  // "/" contains everything
    let pathEnd = path._trimmedSlashEnd
    guard pathEnd >= prefixEnd, path.extracting(..<prefixEnd)._equals(prefix.extracting(..<prefixEnd)) else { return false }
    return pathEnd == prefixEnd || path[prefixEnd] == ._slash
}
