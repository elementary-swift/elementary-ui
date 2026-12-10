#if ExperimentalRouter

import _UTF8Internals

/// Where a route type, or an opaque tail, matched in the path. Matches link to the matches above them.
///
/// Readers parse after their match; relative targets resolve against the nearest match of their type.
final class RouteMatch {
    /// A match found while parsing, before it is linked.
    struct Record {
        /// `nil` for opaque tails.
        var type: ObjectIdentifier?
        /// The byte offset where the matched content starts.
        var prefixEnd: Int
    }

    let parent: RouteMatch?
    let type: ObjectIdentifier?
    /// The location URL whose first `prefixEnd` bytes are the path before the match, e.g. `/settings`.
    let url: String
    let prefixEnd: Int

    /// A match of `type` at the byte offset `prefixEnd` of `url`.
    init(parent: RouteMatch?, type: ObjectIdentifier?, url: String, prefixEnd: Int) {
        self.parent = parent
        self.type = type
        self.url = url
        self.prefixEnd = prefixEnd
    }

    /// This match or the nearest one above it of `type`.
    func nearest(_ type: ObjectIdentifier) -> RouteMatch? {
        var match: RouteMatch? = self
        while let current = match {
            if current.type == type { return current }
            match = current.parent
        }
        return nil
    }

    /// Where the matched content starts in the path of `location`, or `nil` if it is no longer below this match.
    func start(in location: Location) -> Int? {
        let url = location.url
        let path = url.utf8Span.span.extracting(location.pathRange)
        guard path.count >= prefixEnd, hasPrefix(path.extracting(..<prefixEnd)),
            path.count == prefixEnd || path[prefixEnd] == UInt8(ascii: "/")
        else { return nil }
        return prefixEnd
    }

    private func hasPrefix(_ bytes: Span<UInt8>) -> Bool {
        let url = url
        return bytesEqual(url.utf8Span.span.extracting(..<prefixEnd), bytes)
    }

    /// Whether two match chains have the same types and prefixes.
    static func chainsEqual(_ lhs: RouteMatch?, _ rhs: RouteMatch?) -> Bool {
        var lhs = lhs
        var rhs = rhs
        while let l = lhs, let r = rhs {
            if l === r { return true }
            let prefix = r.url
            guard l.type == r.type, l.prefixEnd == r.prefixEnd, l.hasPrefix(prefix.utf8Span.span.extracting(..<r.prefixEnd)) else {
                return false
            }
            lhs = l.parent
            rhs = r.parent
        }
        return lhs == nil && rhs == nil
    }
}

#endif
