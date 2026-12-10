#if ExperimentalRouter

import BasicContainers

/// A typed route: a value that parses from, and writes to, a URL path.
///
/// Declare routes with the ``Route()`` macro, or conform by hand:
///
/// ```swift
/// enum AppRoute: Route {
///     case home
///     case user(id: Int)
///     case settings(SettingsRoute)
///
///     static func parse(from path: inout RouteParser) -> AppRoute? {
///         path.attempt { $0.isAtEnd ? .home : nil }
///             ?? path.attempt { path in
///                 guard path.segment("users"), let id = path.segment(Int.self) else { return nil }
///                 return .user(id: id)
///             }
///             ?? path.attempt { path in
///                 guard path.segment("settings"), let sub = path.route(SettingsRoute.self) else { return nil }
///                 return .settings(sub)
///             }
///     }
///
///     func write(to path: inout RouteWriter) {
///         switch self {
///         case .home: break
///         case .user(let id): path.segment("users"); path.segment(id)
///         case .settings(let sub): path.segment("settings"); path.route(sub)
///         }
///     }
/// }
/// ```
///
/// A route value is an absolute ``NavigationTarget``: `router.push(AppRoute.home)`. `@Route` generates `==`; a
/// hand-written route should compare strings with `__routeValuesEqual(_:_:)`, as `String.==` pulls Unicode
/// normalization into Embedded builds.
public protocol Route: NavigationTarget {
    /// Parses a route from the remaining path. The whole path must be consumed for the route to match.
    static func parse(from path: inout RouteParser) -> Self?
    /// Writes the route's path.
    func write(to path: inout RouteWriter)
}

/// A route that every path parses as, like ``PathRoute``. A ``RouteReader`` of it needs no `notFound` content.
public protocol CatchAllRoute: Route {
    /// Parses a route from the remaining path, consuming all of it.
    static func parse(catchingAll path: inout RouteParser) -> Self
}

public extension CatchAllRoute {
    static func parse(from path: inout RouteParser) -> Self? {
        parse(catchingAll: &path)
    }
}

public extension Route {
    /// Parses a route from an app-relative path starting with `/`, as if the route type were mounted at `/`.
    ///
    /// Anything after `?` or `#` is ignored.
    init?(path: some StringProtocol) {
        guard let route = Self.match(Location(String(path)), from: 0, below: nil)?.route else { return nil }
        self = route
    }

    func resolve(in router: Router) -> Location {
        writtenLocation
    }
}

extension Route {

    var writtenLocation: Location {
        var writer = RouteWriter()
        write(to: &writer)
        return writer.location
    }

    /// Parses the path of `location` from the byte offset `start`, returning the route and the innermost match it leaves for
    /// content below it.
    static func match(_ location: Location, from start: Int, below parent: RouteMatch?) -> (route: Self, match: RouteMatch)? {
        let url = location.url
        let bytes = url.utf8Span.span
        var parser = RouteParser(bytes.extracting(location.pathRange), from: start)
        guard let route = parse(from: &parser), parser.isAtEnd else { return nil }
        var match = RouteMatch(parent: parent, type: ObjectIdentifier(Self.self), url: url, prefixEnd: start)
        for i in parser.matches.indices {
            match = RouteMatch(parent: match, type: parser.matches[i].type, url: url, prefixEnd: parser.matches[i].prefixEnd)
        }
        return (route, match)
    }
}

#endif
