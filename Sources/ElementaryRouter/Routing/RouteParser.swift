#if ExperimentalRouter

import BasicContainers

/// Reads the segments of a path for ``Route/parse(from:)``.
///
/// Every read consumes what it matched. Wrap the reads of one alternative in ``attempt(_:)``, so a failed
/// alternative leaves the path as it was for the next one.
public struct RouteParser: ~Copyable, ~Escapable {
    var scanner: PathScanner
    /// Where nested route types and opaque tails start, recorded while parsing.
    var matches = UniqueArray<RouteMatch.Record>()

    @_lifetime(copy path)
    init(_ path: Span<UInt8>, from start: Int) {
        scanner = PathScanner(path, from: start)
    }

    /// Whether the whole path has been consumed.
    public var isAtEnd: Bool {
        scanner.isAtEnd
    }

    /// Consumes the next segment if it is `literal`.
    public mutating func segment(_ literal: String) -> Bool {
        segment(literal: literal.utf8Span.span)
    }

    mutating func segment(literal: Span<UInt8>) -> Bool {
        let start = scanner.position
        guard let range = scanner.nextSegment(),
            URLComponent.segment.decode(
                scanner.bytes.extracting(range),
                { text in
                    guard let text else { return false }
                    return bytesEqual(text.span, literal)
                }
            )
        else {
            scanner.position = start
            return false
        }
        return true
    }

    /// Consumes the next segment as a `Value`.
    public mutating func segment<Value: RouteParameter>(_: Value.Type) -> Value? {
        let start = scanner.position
        guard let range = scanner.nextSegment(), let value = Self.value(Value.self, scanner.bytes.extracting(range)) else {
            scanner.position = start
            return nil
        }
        return value
    }

    /// Consumes the rest of the path as a `Value`, without leading or trailing slashes.
    public mutating func rest<Value: RouteParameter>(_: Value.Type) -> Value? {
        let start = scanner.position
        guard let value = Self.value(Value.self, scanner.bytes.extracting(scanner.rest())) else {
            scanner.position = start
            return nil
        }
        return value
    }

    /// Consumes the rest of the path as a nested route. Relative links to `Nested` resolve against this point.
    public mutating func route<Nested: Route>(_: Nested.Type) -> Nested? {
        matches.append(RouteMatch.Record(type: ObjectIdentifier(Nested.self), prefixEnd: scanner.position))
        guard let route = attempt({ Nested.parse(from: &$0) }) else {
            _ = matches.removeLast()
            return nil
        }
        return route
    }

    /// Leaves the rest of the path to a nested ``RouteReader``.
    public mutating func tail() {
        matches.append(RouteMatch.Record(type: nil, prefixEnd: scanner.position))
        scanner.position = scanner.bytes.count
    }

    /// Runs `body`, and undoes everything it consumed if it returns `nil`.
    public mutating func attempt<Result>(_ body: (inout RouteParser) -> Result?) -> Result? {
        let position = scanner.position
        let matchCount = matches.count
        guard let result = body(&self) else {
            scanner.position = position
            matches.removeLast(matches.count - matchCount)
            return nil
        }
        return result
    }

    private static func value<Value: RouteParameter>(_: Value.Type, _ raw: Span<UInt8>) -> Value? {
        URLComponent.segment.decode(raw) { text in
            guard let text else { return nil }
            return Value(routeParameter: text)
        }
    }
}

#endif
