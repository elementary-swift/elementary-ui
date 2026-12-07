#if ExperimentalRouter

import _UTF8Internals

/// The remaining path in a ``PathReader``, matched with string patterns.
///
/// Patterns use the same syntax as ``Path(_:)``: `/users/:id`, `/files/*path`, `/docs/*`.
public struct PathMatcher {
    final class Recorder {
        var tailStart: Int?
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
        return start < bytes.count ? String(utf8: bytes.extracting(start...)) : "/"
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
        var captures: [(name: String, value: String)] = []
        var tailStart: Int?
        var parser = RouteParser(fullPath.utf8Span.span, from: start)
        var segments = PathScanner(pattern.utf8Span.span)
        while let range = segments.nextSegment() {
            let segment = segments.bytes.extracting(range)
            switch segment[0] {
            case UInt8(ascii: "*"):
                guard segments.isAtEnd else { return nil }
                tailStart = parser.scanner.position
                let name = String(utf8: segment.extracting(1...))
                guard let value = parser.rest(String.self) else { return nil }
                if !name.isEmpty { captures.append((name, value)) }
            case UInt8(ascii: ":"):
                guard let value = parser.segment(String.self) else { return nil }
                captures.append((String(utf8: segment.extracting(1...)), value))
            default:
                guard parser.segment(literal: segment) else { return nil }
            }
        }
        guard parser.isAtEnd else { return nil }
        if let tailStart { recorder.tailStart = tailStart }
        return RouteMatch(captures: captures)
    }
}

/// The decoded captures of a successful ``PathMatcher/match(_:)``.
public struct RouteMatch {
    let captures: [(name: String, value: String)]

    /// The capture named `name`.
    public subscript(name: String) -> String? {
        for capture in captures where capture.name.utf8Equals(name) {
            return capture.value
        }
        return nil
    }

    /// The capture named `name`, parsed as `Value`.
    public subscript<Value: RouteParameter>(name: String, as _: Value.Type) -> Value? {
        guard let value = self[name] else { return nil }
        return Value(routeParameter: value.utf8Span)
    }
}

#endif
