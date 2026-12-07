#if ExperimentalRouter

import _UTF8Internals

/// Where navigation goes: a ``Routes`` value (absolute), or a ``Destination`` such as `.path("/about")`,
/// `.relative(SettingsRoute.profile)`, or `.query(SearchQuery(q: "swift"))`.
///
/// ```swift
/// router.push(AppRoute.user(id: 1))
/// router.push(AppRoute.search.query(SearchQuery(q: "swift")))
/// Link(to: .relative(SettingsRoute.profile)) { "Profile" }
/// ```
public protocol NavigationTarget {
    var _destination: Destination { get }
}

/// A navigation target that is not a plain route value. Create one with `.path(_:)`, `.relative(_:)`, or `.query(_:)`.
///
/// Relative targets resolve against the mounts of the router that uses them: a route type against the nearest
/// mount of that type (using one where the type is not mounted is a programmer error), a string against the
/// nearest mount of any type, or `/`.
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
    /// Replaces the query of an absolute or relative target.
    var replacementQuery: QueryItems?

    init(_ kind: Kind) {
        self.kind = kind
    }

    public var _destination: Destination { self }

    func resolve(in router: Router) -> Location {
        let location =
            switch kind {
            case let .absolute(location):
                location
            case let .relativeRoute(type, path):
                Location(path: router.relativePrefix(for: type) + path)
            case let .relativeURL(url):
                router.relativeLocation(url)
            case let .query(update):
                Location(path: router.state.store.path, query: update.apply(router.state.store.query))
            }
        guard let replacementQuery else { return location }
        return Location(path: location.path, query: replacementQuery)
    }
}

public extension NavigationTarget where Self == Destination {
    /// An absolute URL like `/users/1?tab=a`. A missing leading `/` is added.
    static func path(_ url: String) -> Destination {
        Destination(.absolute(Location(url)))
    }

    /// `route`, relative to the nearest mount of `R`.
    static func relative<R: Routes>(_ route: R) -> Destination {
        Destination(.relativeRoute(type: ObjectIdentifier(R.self), path: route.printedPath))
    }

    /// A URL like `"profile?tab=a"`, relative to the nearest mount.
    static func relative(_ url: String) -> Destination {
        Destination(.relativeURL(url))
    }

    /// The current path with `query`, keeping query keys that `Q` does not own.
    ///
    /// A link to it is active when the current query reads as `query`.
    static func query<Q: QueryParams>(_ query: Q) -> Destination {
        Destination(.query(QueryUpdate(query)))
    }
}

public extension NavigationTarget {
    /// This target with `query` as its query.
    func query<Q: QueryParams>(_ query: Q) -> Destination {
        var destination = _destination
        if case .query = destination.kind { return .query(query) }
        destination.replacementQuery = query.queryItems
        return destination
    }
}

/// A typed query on the current path, merged into the current query when the destination resolves.
struct QueryUpdate: Equatable {
    let type: ObjectIdentifier
    let value: QueryItems
    let apply: (QueryItems) -> QueryItems
    /// The query as the type reads it, so keys it does not own do not affect the active state.
    let canonical: (QueryItems) -> QueryItems

    init<Q: QueryParams>(_ query: Q) {
        type = ObjectIdentifier(Q.self)
        value = query.queryItems
        apply = { query.merged(into: $0) }
        canonical = { Q($0).queryItems }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.type == rhs.type && lhs.value == rhs.value
    }
}

#endif
