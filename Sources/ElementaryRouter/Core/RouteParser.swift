/// A cursor over the path bytes of a location, used by generated ``Routes`` parsers.
///
/// Generated code copies the parser per candidate case and assigns it back on success.
/// Captures are borrowed views into the path, never copies.
public struct RouteParser: ~Escapable {
    @usableFromInline
    let path: Span<UInt8>
    @usableFromInline
    var position: Int
    /// Mounts of nested route types and opaque tails, recorded while parsing.
    @usableFromInline
    var mounts: [RouteMountRecord] = []

    /// Creates a parser over a path without query or hash.
    @inlinable
    @_lifetime(copy path)
    init(_ path: Span<UInt8>, start: Int = 0) {
        self.path = path
        self.position = start
    }

    @inlinable
    func afterSlashes(_ index: Int) -> Int {
        path._firstIndex(from: index) { $0 != ._slash }
    }

    @inlinable
    func segmentEnd(_ index: Int) -> Int {
        path._firstIndex(from: index) { $0 == ._slash }
    }

    /// Whether only slashes (or nothing) remain.
    @inlinable
    public var _isAtEnd: Bool {
        afterSlashes(position) == path.count
    }

    /// Consumes a static segment.
    @inlinable
    public mutating func _literal(_ segment: StaticString) -> Bool {
        segment.withUTF8Buffer { literal($0.span) }
    }

    @inlinable
    mutating func literal(_ segment: Span<UInt8>) -> Bool {
        let start = afterSlashes(position)
        let end = segmentEnd(start)
        guard end > start, path.extracting(start..<end)._equals(segment) else { return false }
        position = end
        return true
    }

    /// Consumes one non-empty segment.
    @inlinable
    @_lifetime(copy self)
    public mutating func _segment() -> RouteComponent? {
        guard let range = segmentRange() else { return nil }
        return RouteComponent(path.extracting(range))
    }

    /// Consumes everything that is left, without leading or trailing slashes.
    @inlinable
    @_lifetime(copy self)
    public mutating func _rest() -> RouteComponent {
        RouteComponent(path.extracting(restRange()))
    }

    @inlinable
    mutating func segmentRange() -> Range<Int>? {
        let start = afterSlashes(position)
        guard start < path.count else { return nil }
        position = segmentEnd(start)
        return start..<position
    }

    @inlinable
    mutating func restRange() -> Range<Int> {
        let start = afterSlashes(position)
        position = path.count
        return start..<max(start, path._trimmedSlashEnd)
    }

    /// Leaves the rest of the path to a nested ``RouteReader``.
    @inlinable
    public mutating func _tail() -> Bool {
        mounts.append(RouteMountRecord(type: nil, prefixEnd: position))
        position = path.count
        return true
    }

    /// Records the current position as the mount point of a nested route type.
    @inlinable
    public mutating func _mount<R: Routes>(_: R.Type) -> Bool {
        mounts.append(RouteMountRecord(type: ObjectIdentifier(R.self), prefixEnd: position))
        return true
    }
}

@usableFromInline
struct RouteMountRecord: Equatable {
    /// `nil` for opaque tails.
    @usableFromInline
    var type: ObjectIdentifier?
    @usableFromInline
    var prefixEnd: Int

    @inlinable
    init(type: ObjectIdentifier?, prefixEnd: Int) {
        self.type = type
        self.prefixEnd = prefixEnd
    }
}
