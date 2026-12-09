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
/// A route value is an absolute ``NavigationTarget``: `router.push(AppRoute.home)`.
public protocol Route: NavigationTarget {
    /// Parses a route from the remaining path. The whole path must be consumed for the route to match.
    static func parse(from path: inout RouteParser) -> Self?
    /// Writes the route's path.
    func write(to path: inout RouteWriter)
}

public extension Route {
    /// Parses a route from an app-relative path starting with `/`, as if the route type were mounted at `/`.
    ///
    /// Anything after `?` or `#` is ignored.
    init?(path: some StringProtocol) {
        guard let route = Self.match(Location(String(path)), from: 0, below: nil)?.route else { return nil }
        self = route
    }

    /// The route's path, as if the route type were mounted at `/`.
    var path: String {
        location.url
    }

    var navigationDestination: Destination {
        Destination(.absolute(location))
    }
}

extension Route {
    var location: Location {
        var writer = RouteWriter()
        write(to: &writer)
        return writer.location
    }

    /// Parses the path of `location` from the byte offset `start`, returning the route and the innermost mount it leaves for
    /// content below it.
    static func match(_ location: Location, from start: Int, below parent: Mount?) -> (route: Self, mount: Mount)? {
        let url = location.url
        let bytes = url.utf8Span.span
        var parser = RouteParser(bytes.extracting(location.pathRange), from: start)
        guard let route = parse(from: &parser), parser.isAtEnd else { return nil }
        var mount = Mount(parent: parent, type: ObjectIdentifier(Self.self), path: bytes, end: start)
        for i in parser.mounts.indices {
            mount = Mount(parent: mount, record: parser.mounts[i], path: bytes)
        }
        return (route, mount)
    }
}

#endif
