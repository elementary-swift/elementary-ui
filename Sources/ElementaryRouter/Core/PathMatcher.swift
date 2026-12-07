#if ExperimentalRouter

/// The remaining path in a ``PathReader``, matched with string patterns.
///
/// Patterns use the same syntax as ``Path(_:)``: `/users/:id`, `/files/*path`, `/docs/*`.
public struct PathMatcher {
    final class Recorder {
        var tailEnd: Int?
    }

    let fullPath: String
    let start: Int
    let recorder = Recorder()

    init(path: String, start: Int) {
        fullPath = path
        self.start = start
    }

    /// The remaining path (still percent-encoded), `/` if nothing remains.
    public var path: String {
        let bytes = fullPath.utf8Span.span
        return start < bytes.count ? string(bytes.extracting(start...)) : "/"
    }

    /// Whether the remaining path matches `pattern`.
    public func matches(_ pattern: String) -> Bool {
        match(pattern) != nil
    }

    /// Matches the remaining path against `pattern`.
    ///
    /// A pattern ending in `*` or `*name` matches any rest; nested views and relative links then resolve
    /// against the matched prefix. If several such patterns match, the last match wins.
    public func match(_ pattern: String) -> RouteMatch? {
        switch matchPattern(pattern, path: fullPath, start: start, capture: { _, _ in }) {
        case .noMatch:
            return nil
        case let .tail(end):
            recorder.tailEnd = end
            return RouteMatch(path: fullPath, start: start, pattern: pattern)
        case .full:
            return RouteMatch(path: fullPath, start: start, pattern: pattern)
        }
    }
}

/// The captures of a successful ``PathMatcher/match(_:)``.
public struct RouteMatch {
    let path: String
    let start: Int
    let pattern: String

    /// The decoded capture named `name`.
    public subscript(name: String) -> String? {
        capture(name) { decodedString($0, plusAsSpace: false) }
    }

    /// The capture named `name`, parsed as `T`.
    public subscript<T: RouteParameter>(name: String, as type: T.Type) -> T? {
        capture(name) { raw in
            withDecodedText(raw, plusAsSpace: false) { text in
                guard let text else { return nil }
                return T(routeParameter: text)
            }
        } ?? nil
    }

    private func capture<Result>(_ name: String, _ body: (Span<UInt8>) -> Result) -> Result? {
        var result: Result?
        let name = name.utf8Span
        _ = matchPattern(pattern, path: path, start: start) { captureName, value in
            if result == nil, utf8Equal(captureName, name.span) { result = body(value) }
        }
        return result
    }
}

enum PatternMatch {
    case noMatch
    case full
    /// Matched a `*` or `*name` ending; the rest starts at this position.
    case tail(Int)
}

/// Matches `path` from `start` against a pattern, calling `capture` with each capture's name and raw value.
func matchPattern(
    _ pattern: String,
    path: String,
    start: Int,
    capture: (_ name: Span<UInt8>, _ value: Span<UInt8>) -> Void
) -> PatternMatch {
    let pathText = path.utf8Span
    let patternText = pattern.utf8Span
    var cursor = PathCursor(pathText.span, position: start)
    var patternCursor = PathCursor(patternText.span)

    while let range = patternCursor.segment() {
        let segment = patternText.span.extracting(range)
        let isLast = patternCursor.isAtEnd
        switch segment[0] {
        case UInt8(ascii: "*"):
            guard isLast else { return .noMatch }
            let end = cursor.position
            if segment.count > 1 {
                capture(segment.extracting(1...), pathText.span.extracting(cursor.rest()))
            }
            return .tail(end)
        case UInt8(ascii: ":"):
            guard let value = cursor.segment() else { return .noMatch }
            capture(segment.extracting(1...), pathText.span.extracting(value))
        default:
            guard cursor.literal(segment) else { return .noMatch }
        }
    }

    return cursor.isAtEnd ? .full : .noMatch
}

#endif
