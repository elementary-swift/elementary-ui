/// The remaining path in a ``PathReader``, matched with string patterns.
///
/// Patterns use the same syntax as ``Path(_:)``: `/users/:id`, `/files/*path`, `/docs/*`.
public struct RoutePath {
    final class Recorder {
        var tailEnd: Int?
    }

    let bytes: [UInt8]
    let start: Int
    let recorder = Recorder()

    init(bytes: [UInt8], start: Int) {
        self.bytes = bytes
        self.start = start
    }

    /// The remaining path as a string (still percent-encoded).
    public var string: String {
        start < bytes.count ? bytes.span.extracting(start...)._string : "/"
    }

    /// Whether the remaining path matches `pattern`.
    public func matches(_ pattern: String) -> Bool {
        match(pattern) != nil
    }

    /// Matches the remaining path against `pattern`, returning its captures.
    ///
    /// A pattern ending in `*` or `*name` matches any rest; nested views and relative links then resolve
    /// against the matched prefix. If several such patterns match, the last match wins.
    public func match(_ pattern: String) -> RouteMatch? {
        var pattern = pattern
        return pattern.withUTF8 { pattern in
            match(pattern.span)
        }
    }

    private func match(_ pattern: Span<UInt8>) -> RouteMatch? {
        var parser = RouteParser(bytes.span, start: start)
        var patternParser = RouteParser(pattern)
        var captures: [RouteMatch.Capture] = []

        while let range = patternParser.segmentRange() {
            let segment = pattern.extracting(range)
            let isLast = patternParser._isAtEnd
            switch segment[0] {
            case UInt8(ascii: "*") where segment.count == 1:
                guard isLast else { return nil }
                recorder.tailEnd = parser.position
                return RouteMatch(bytes: bytes, captures: captures)
            case UInt8(ascii: "*"):
                guard isLast else { return nil }
                recorder.tailEnd = parser.position
                captures.append(.init(name: segment.extracting(1...)._string, range: parser.restRange()))
                return RouteMatch(bytes: bytes, captures: captures)
            case UInt8(ascii: ":"):
                guard let capture = parser.segmentRange() else { return nil }
                captures.append(.init(name: segment.extracting(1...)._string, range: capture))
            default:
                guard parser.literal(segment) else { return nil }
            }
        }

        guard parser._isAtEnd else { return nil }
        return RouteMatch(bytes: bytes, captures: captures)
    }
}

/// The captures of a successful ``RoutePath/match(_:)``.
public struct RouteMatch {
    struct Capture {
        let name: String
        let range: Range<Int>
    }

    let bytes: [UInt8]
    let captures: [Capture]

    /// The decoded capture named `name`.
    public subscript(name: String) -> String? {
        guard let range = range(of: name) else { return nil }
        return RouteComponent(bytes.span.extracting(range)).string
    }

    /// The capture named `name`, parsed as `T`.
    public subscript<T: RouteParameter>(name: String, as type: T.Type) -> T? {
        guard let range = range(of: name) else { return nil }
        return T(routeComponent: RouteComponent(bytes.span.extracting(range)))
    }

    private func range(of name: String) -> Range<Int>? {
        captures.first { $0.name == name }?.range
    }
}
