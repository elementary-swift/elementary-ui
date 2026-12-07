#if ExperimentalRouter

/// Walks the segments of a path. Segments are separated by one or more slashes, so `/a//b/` reads as `a`, `b`.
struct PathScanner: ~Escapable {
    let bytes: Span<UInt8>
    /// A byte offset; everything before it is consumed.
    var position: Int

    @_lifetime(copy bytes)
    init(_ bytes: Span<UInt8>, from position: Int = 0) {
        self.bytes = bytes
        self.position = position
    }

    /// Whether only slashes (or nothing) remain.
    var isAtEnd: Bool {
        skippingSlashes(from: position) == bytes.count
    }

    /// Consumes the next segment.
    mutating func nextSegment() -> Range<Int>? {
        let start = skippingSlashes(from: position)
        guard start < bytes.count else { return nil }
        var end = start
        while end < bytes.count, bytes[end] != UInt8(ascii: "/") {
            end += 1
        }
        position = end
        return start..<end
    }

    /// Consumes everything that is left, returning it without leading or trailing slashes.
    mutating func rest() -> Range<Int> {
        let start = skippingSlashes(from: position)
        var end = bytes.count
        while end > start, bytes[end - 1] == UInt8(ascii: "/") {
            end -= 1
        }
        position = bytes.count
        return start..<end
    }

    private func skippingSlashes(from index: Int) -> Int {
        var i = index
        while i < bytes.count, bytes[i] == UInt8(ascii: "/") {
            i += 1
        }
        return i
    }
}

/// Whether `path` has all segments of `prefix` (or exactly them, if `exact`), compared as written.
func pathMatches(_ path: String, prefix: String, exact: Bool) -> Bool {
    var path = PathScanner(path.utf8Span.span)
    var prefix = PathScanner(prefix.utf8Span.span)
    while let expected = prefix.nextSegment() {
        guard let actual = path.nextSegment(),
            bytesEqual(path.bytes.extracting(actual), prefix.bytes.extracting(expected))
        else { return false }
    }
    return !exact || path.isAtEnd
}

/// Walks the `key=value` items of a query (without the leading `?`), skipping items with an empty key.
struct QueryScanner: ~Escapable {
    let bytes: Span<UInt8>
    private var position = 0

    @_lifetime(copy bytes)
    init(_ bytes: Span<UInt8>) {
        self.bytes = bytes
    }

    /// The next item; a key without `=` has an empty value.
    mutating func next() -> (key: Range<Int>, value: Range<Int>)? {
        while position < bytes.count {
            let keyStart = position
            var keyEnd = keyStart
            while keyEnd < bytes.count, bytes[keyEnd] != UInt8(ascii: "&"), bytes[keyEnd] != UInt8(ascii: "=") {
                keyEnd += 1
            }
            var valueEnd = keyEnd
            var valueStart = keyEnd
            if keyEnd < bytes.count, bytes[keyEnd] == UInt8(ascii: "=") {
                valueStart = keyEnd + 1
                valueEnd = valueStart
                while valueEnd < bytes.count, bytes[valueEnd] != UInt8(ascii: "&") {
                    valueEnd += 1
                }
            }
            position = valueEnd + 1
            if keyEnd > keyStart { return (keyStart..<keyEnd, valueStart..<valueEnd) }
        }
        return nil
    }
}

#endif
