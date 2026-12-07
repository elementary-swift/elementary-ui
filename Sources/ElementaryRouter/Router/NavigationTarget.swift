#if ExperimentalRouter

import _UTF8Internals

/// Where navigation goes: a ``Route`` value (absolute), or a ``Destination`` such as `.path("/about")`,
/// `.relative(SettingsRoute.profile)`, or `.query(SearchQuery(q: "swift"))`.
///
/// ```swift
/// router.push(AppRoute.user(id: 1))
/// router.push(AppRoute.search.query(SearchQuery(q: "swift")))
/// Link(to: .relative(SettingsRoute.profile)) { "Profile" }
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
        case relativeRoute(type: ObjectIdentifier, path: String)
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
        let location =
            switch kind {
            case let .absolute(location):
                location
            case let .relativeRoute(type, path):
                Location(joining: router.mountPrefix(for: type), path)
            case let .relativeURL(url):
                Location(joining: router.mount?.prefix ?? "", url)
            case let .query(update):
                Location(path: router.state.store.path, query: update.apply(router.state.store.query))
            }
        guard let query else { return location }
        return Location(path: location.path, query: query)
    }
}

public extension NavigationTarget where Self == Destination {
    /// An absolute URL like `/users/1?tab=a`. A missing leading `/` is added.
    static func path(_ url: String) -> Destination {
        Destination(.absolute(Location(url)))
    }

    /// `route`, relative to the nearest mount of `R`.
    static func relative<R: Route>(_ route: R) -> Destination {
        var writer = RouteWriter()
        route.write(to: &writer)
        return Destination(.relativeRoute(type: ObjectIdentifier(R.self), path: writer.relativePath))
    }

    /// A URL like `"profile?tab=a"`, relative to the nearest mount.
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
    let written: QueryItems
    let apply: (QueryItems) -> QueryItems
    /// Whether two queries read as the same parameters, ignoring items the parameters do not read.
    let readSame: (QueryItems, QueryItems) -> Bool

    init<Query: QueryParams>(_ query: Query) {
        type = ObjectIdentifier(Query.self)
        written = query.queryItems
        apply = { query.merged(into: $0) }
        readSame = { Query(query: $0).queryItems == Query(query: $1).queryItems }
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
