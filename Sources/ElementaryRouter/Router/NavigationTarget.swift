#if ExperimentalRouter

import _UTF8Internals

/// Where navigation goes: a ``Route`` value (absolute), or a ``Destination`` such as `.path("/about")`,
/// `.relative(SettingsRoute.profile)`, or `.query(SearchQuery(q: "swift"))`.
///
/// ```swift
/// router.push(AppRoute.user(id: 1))
/// router.push(AppRoute.search.query(SearchQuery(q: "swift")))
/// RouterAnchor(to: .relative(SettingsRoute.profile)) { "Profile" }
/// ```
public protocol NavigationTarget {
    /// The destination this target navigates to.
    var navigationDestination: Destination { get }
}

/// A place to navigate to, resolved against the router that uses it.
///
/// Relative destinations resolve against the mounts of that router: a route type against the nearest mount of
/// that type (using one where the type is not mounted is a programmer error), a string against the nearest mount
/// of any type, or `/`.
public struct Destination: NavigationTarget, Equatable {
    enum Kind: Equatable {
        case absolute(Location)
        case relativeRoute(type: ObjectIdentifier, segments: String)
        case relativeURL(String)
        case query(QueryUpdate)

        static func == (lhs: Kind, rhs: Kind) -> Bool {
            switch (lhs, rhs) {
            case let (.absolute(l), .absolute(r)): l == r
            case let (.relativeRoute(lType, lPath), .relativeRoute(rType, rPath)): lType == rType && lPath.utf8Equals(rPath)
            case let (.relativeURL(l), .relativeURL(r)): l.utf8Equals(r)
            case let (.query(l), .query(r)): l == r
            default: false
            }
        }
    }

    let kind: Kind
    /// Replaces the query of an absolute or relative destination.
    var query: QueryItems?

    init(_ kind: Kind, query: QueryItems? = nil) {
        self.kind = kind
        self.query = query
    }

    public var navigationDestination: Destination { self }

    func resolve(in router: Router) -> Location {
        switch kind {
        case let .absolute(location):
            guard let query else { return location }
            return location.replacingQuery(query)
        case let .relativeRoute(type, segments):
            let prefix = router.mountPrefix(for: type)
            let query = query ?? .empty
            let queryText = query.storage
            var builder = LocationBuilder()
            builder.appendPath(prefix.utf8Span.span)
            builder.appendPath(segments.utf8Span.span)
            builder.endPath()
            builder.appendQuery(queryText.utf8Span.span.extracting(query.range))
            return builder.finish()
        case let .relativeURL(url):
            let location = Location(parsing: url, below: router.mount?.prefix ?? "")
            guard let query else { return location }
            return location.replacingQuery(query)
        case let .query(update):
            _ = router.state.store.query  // the result depends on the query, too
            return update.apply(router.state.store.pathLocation)
        }
    }
}

public extension NavigationTarget where Self == Destination {
    /// An app-relative URL like `/users/1?tab=a`. It must start with `/`.
    static func path(_ url: String) -> Destination {
        Destination(.absolute(Location(url)))
    }

    /// `route`, relative to the nearest mount of `R`.
    static func relative<R: Route>(_ route: R) -> Destination {
        var writer = RouteWriter()
        route.write(to: &writer)
        return Destination(.relativeRoute(type: ObjectIdentifier(R.self), segments: writer.segments))
    }

    /// A URL like `"profile?tab=a"`, appended to the path of the nearest mount. `.` and `..` segments are not
    /// supported.
    static func relative(_ url: String) -> Destination {
        Destination(.relativeURL(url))
    }

    /// The current path with `query`, keeping the query items that `Query` does not write.
    ///
    /// A link to it is active when the current query reads as `query`.
    static func query<Query: QueryParams>(_ query: Query) -> Destination {
        Destination(.query(QueryUpdate(query)))
    }
}

public extension NavigationTarget {
    /// This target with `query` as its query.
    func query<Query: QueryParams>(_ query: Query) -> Destination {
        let destination = navigationDestination
        if case .query = destination.kind { return .query(query) }
        return Destination(destination.kind, query: query.queryItems)
    }
}

/// Typed query parameters to merge into the current query.
struct QueryUpdate: Equatable {
    let type: ObjectIdentifier
    /// The parameters, as written.
    let written: QueryItems
    /// The path of a location with these parameters merged into its query.
    let apply: (Location) -> Location
    /// Whether a query reads as these parameters.
    let isCurrent: (QueryItems) -> Bool

    init<Query: QueryParams>(_ query: Query) {
        let written = query.queryItems
        type = ObjectIdentifier(Query.self)
        self.written = written
        apply = { query.merged(into: $0) }
        isCurrent = { Query(query: $0).queryItems == written }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.type == rhs.type && lhs.written == rhs.written
    }
}

extension Router {
    /// The path of the nearest mount of `type`, for relative navigation.
    func mountPrefix(for type: ObjectIdentifier) -> String {
        guard let mount = mount?.nearest(type) else {
            assertionFailure("Relative navigation to a route type that is not mounted here; use an absolute route.")
            return ""
        }
        return mount.prefix
    }
}

#endif
