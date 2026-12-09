#if ExperimentalRouter

import ElementaryUI
import _UTF8Internals

/// The remaining path in a ``PathReader``, matched with string patterns.
///
/// Patterns use the same syntax as ``Path(_:)``: `/users/:id`, `/files/*path`, `/docs/*`.
public struct PathMatcher {
    let router: Router
    let location: Location
    /// `nil` once the location is no longer below the mount, e.g. while the content leaves.
    let start: Int?

    init(router: Router) {
        self.router = router
        let location = router.state.store.pathLocation
        self.location = location
        if let mount = router.mount {
            start = mount.start(in: location)
        } else {
            start = 0
        }
    }

    /// The remaining path (still percent-encoded), `/` if nothing remains, `""` if the location is no longer below
    /// the mount.
    public var path: String {
        guard let start else { return "" }
        let url = location.url
        return start < location.pathEnd ? String(utf8: url.utf8Span.span.extracting(start..<location.pathEnd)) : "/"
    }

    /// Whether the remaining path matches `pattern`.
    public func matches(_ pattern: String) -> Bool {
        match(pattern) != nil
    }

    /// Matches the remaining path against `pattern`.
    ///
    /// A pattern ending in `*` or `*name` matches any rest. Content passed to ``RouteMatch/mount(_:)`` then resolves
    /// nested readers and relative links against the matched prefix.
    public func match(_ pattern: String) -> RouteMatch? {
        guard let start else { return nil }
        var captures: [(name: String, value: String)] = []
        var tailStart: Int?
        let url = location.url
        var parser = RouteParser(url.utf8Span.span.extracting(location.pathRange), from: start)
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
        let mounted = tailStart.map {
            router.mounted(Mount(parent: router.mount, type: nil, location: location, end: $0))
        }
        return RouteMatch(captures: captures, router: mounted ?? router)
    }
}

/// The decoded captures of a successful ``PathMatcher/match(_:)``.
public struct RouteMatch {
    let captures: [(name: String, value: String)]
    /// The router for content below the match: mounted at the tail, if the pattern has one.
    let router: Router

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

    /// `content`, with nested readers and relative links resolving against the prefix matched before `*`.
    ///
    /// ```swift
    /// if let docs = path.match("/docs/*") {
    ///     docs.mount { DocsSection() }
    /// }
    /// ```
    public func mount<Content: View>(@ContentBuilder _ content: () -> Content) -> some View<Content.Tag> {
        content().environment(#Key(\.router), router)
    }
}

#endif
