#if ExperimentalRouter

import _UTF8Internals

/// A point in the path where a route type, or an opaque tail, starts. Mounts link to the mounts above them.
///
/// Readers parse from their mount; relative targets resolve against the nearest mount of their type.
final class Mount {
    /// A mount found while parsing, before it is linked.
    struct Record {
        /// `nil` for opaque tails and string patterns.
        var type: ObjectIdentifier?
        /// The byte offset where the mount starts.
        var end: Int
    }

    let parent: Mount?
    let type: ObjectIdentifier?
    /// The path before the mount, e.g. `/settings`.
    let prefix: String

    /// A mount of `type` at the byte offset `end` of `url`.
    init(parent: Mount?, type: ObjectIdentifier?, url: String, end: Int) {
        self.parent = parent
        self.type = type
        prefix = String(utf8: url.utf8Span.span.extracting(..<end))
    }

    /// This mount or the nearest one above it of `type`.
    func nearest(_ type: ObjectIdentifier) -> Mount? {
        var mount: Mount? = self
        while let current = mount {
            if current.type == type { return current }
            mount = current.parent
        }
        return nil
    }

    /// Where the mounted content starts in the path of `location`, or `nil` if it is no longer below this mount.
    func start(in location: Location) -> Int? {
        let prefixText = prefix
        let url = location.url
        let path = url.utf8Span.span.extracting(location.pathRange)
        let prefix = prefixText.utf8Span.span
        let end = prefix.count
        guard path.count >= end, bytesEqual(path.extracting(..<end), prefix),
            path.count == end || path[end] == UInt8(ascii: "/")
        else { return nil }
        return end
    }

    /// Whether two mount chains have the same types and prefixes.
    static func chainsEqual(_ lhs: Mount?, _ rhs: Mount?) -> Bool {
        var lhs = lhs
        var rhs = rhs
        while let l = lhs, let r = rhs {
            if l === r { return true }
            guard l.type == r.type, l.prefix.utf8Equals(r.prefix) else { return false }
            lhs = l.parent
            rhs = r.parent
        }
        return lhs == nil && rhs == nil
    }
}

#endif
