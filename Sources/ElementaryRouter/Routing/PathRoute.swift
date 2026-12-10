#if ExperimentalRouter

import BasicContainers
import _UTF8Internals

/// The path as a route, matched with string patterns. Meant for quick samples; prefer a ``Route()`` enum for real
/// apps.
///
/// ```swift
/// RouteReader(PathRoute.self) { path in
///     if path.matches("/") { Home() }
///     else if let m = path.match("/users/:id"), let id = m["id", as: Int.self] { UserPage(id: id) }
///     else { NotFound() }
/// }
/// ```
///
/// Patterns use the same syntax as ``Path(_:)``; `*` and `*name` match any rest.
public struct PathRoute: CatchAllRoute {
    /// The path, still percent-encoded.
    public let path: String
    private let captures: [(name: String, value: String)]

    private init(path: String, captures: [(name: String, value: String)]) {
        self.path = path
        self.captures = captures
    }

    public static func parse(catchingAll path: inout RouteParser) -> PathRoute {
        let range = path.scanner.rest()
        guard !range.isEmpty else { return PathRoute(path: "/", captures: []) }
        // a non-empty rest follows a "/"
        let bytes = path.scanner.bytes.extracting((range.lowerBound - 1)..<range.upperBound)
        return PathRoute(path: String(utf8: bytes), captures: [])
    }

    public func write(to writer: inout RouteWriter) {
        let path = path
        let bytes = path.utf8Span.span
        if bytes.count > 1 { writer.bytes.append(copying: bytes) }
    }

    public static func == (lhs: PathRoute, rhs: PathRoute) -> Bool {
        guard lhs.path.utf8Equals(rhs.path), lhs.captures.count == rhs.captures.count else { return false }
        for i in lhs.captures.indices {
            let l = lhs.captures[i]
            let r = rhs.captures[i]
            guard l.name.utf8Equals(r.name), l.value.utf8Equals(r.value) else { return false }
        }
        return true
    }

    /// Whether the path matches `pattern`.
    public func matches(_ pattern: String) -> Bool {
        match(pattern) != nil
    }

    /// Matches the path against `pattern`, returning it with the captures of the pattern.
    public func match(_ pattern: String) -> PathRoute? {
        var captures: [(name: String, value: String)] = []
        let path = path
        var parser = RouteParser(path.utf8Span.span, from: 0)
        var segments = PathScanner(pattern.utf8Span.span)
        while let range = segments.nextSegment() {
            let segment = segments.bytes.extracting(range)
            switch segment[0] {
            case UInt8(ascii: "*"):
                guard segments.isAtEnd, let value = parser.rest(String.self) else { return nil }
                if segment.count > 1 { captures.append((String(utf8: segment.extracting(1...)), value)) }
            case UInt8(ascii: ":"):
                guard let value = parser.segment(String.self) else { return nil }
                captures.append((String(utf8: segment.extracting(1...)), value))
            default:
                guard parser.segment(literal: segment) else { return nil }
            }
        }
        guard parser.isAtEnd else { return nil }
        return PathRoute(path: path, captures: captures)
    }

    /// The decoded capture named `name`.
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
