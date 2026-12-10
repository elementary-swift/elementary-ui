#if ExperimentalRouter

import _UTF8Internals

/// Where navigation goes: a ``Route`` value (absolute), or a target such as `.path("/about")`,
/// `.relative(SettingsRoute.profile)`, or `.query(SearchQuery(q: "swift"))`.
///
/// ```swift
/// router.push(AppRoute.user(id: 1))
/// router.push(AppRoute.search.query(SearchQuery(q: "swift")))
/// RouterAnchor(to: .relative(SettingsRoute.profile)) { "Profile" }
/// ```
///
/// Targets keep what they were created from and resolve to a ``Location`` only when used. A relative route resolves
/// against the nearest match of its type in the router that uses it; using one where the type is not matched is a
/// programmer error.
///
/// Conform your own types to link to places the built-in targets do not cover:
///
/// ```swift
/// struct UserTarget: NavigationTarget {
///     let user: User
///
///     func resolve(in router: Router) -> Location {
///         Location("/users/\(user.id)")
///     }
/// }
/// ```
public protocol NavigationTarget: Equatable {
    /// The location this target navigates to, from the place in the view tree that `router` belongs to.
    func resolve(in router: Router) -> Location

    /// Whether the current location of `router` is this target. Reads of `router` are reactive.
    ///
    /// The default compares the path of ``resolve(in:)``; see ``Location/isActive(in:match:)``.
    func isActive(in router: Router, match: ActiveMatch) -> Bool
}

public extension NavigationTarget {
    func isActive(in router: Router, match: ActiveMatch) -> Bool {
        resolve(in: router).isActive(in: router, match: match)
    }

    /// This target with its query replaced by `query`; on a `.query(_:)` target, that replaces the merged query, too.
    func query<Query: QueryParams>(_ query: Query) -> TargetWithQuery<Self, Query> {
        TargetWithQuery(base: self, query: query)
    }
}

extension Location: NavigationTarget {
    public func resolve(in router: Router) -> Location {
        self
    }

    /// Whether the current path of `router` is this path (`.exact`), or this path or below it (`.prefix`).
    public func isActive(in router: Router, match: ActiveMatch) -> Bool {
        router.state.store.pathLocation.pathMatches(self, exact: match == .exact)
    }
}

/// A route relative to the nearest match of its type; see ``NavigationTarget/relative(_:)``.
public struct RelativeRouteTarget<R: Route>: NavigationTarget {
    let route: R

    public func resolve(in router: Router) -> Location {
        var writer = RouteWriter()
        route.write(to: &writer)
        return Location(writer.segments, below: router.routeMatch(for: ObjectIdentifier(R.self)))
    }
}

/// The current path with typed query parameters merged in; see ``NavigationTarget/query(_:)``.
public struct QueryTarget<Query: QueryParams>: NavigationTarget {
    let query: Query

    public func resolve(in router: Router) -> Location {
        _ = router.state.store.query  // the result depends on the query, too
        return query.merged(into: router.state.store.pathLocation)
    }

    /// Active when the current query reads as `query`.
    public func isActive(in router: Router, match: ActiveMatch) -> Bool {
        Query(query: router.state.store.query) == query
    }
}

/// A target with its query replaced; see ``NavigationTarget/query(_:)-(Query)``.
public struct TargetWithQuery<Base: NavigationTarget, Query: QueryParams>: NavigationTarget {
    let base: Base
    let query: Query

    public func resolve(in router: Router) -> Location {
        base.resolve(in: router).replacingQuery(query.queryItems)
    }
}

public extension NavigationTarget where Self == Location {
    /// An app-relative URL like `/users/1?tab=a`. It must start with `/`.
    static func path(_ url: String) -> Location {
        Location(url)
    }
}

public extension NavigationTarget {
    /// `route`, relative to the nearest match of `R`.
    static func relative<R: Route>(_ route: R) -> Self where Self == RelativeRouteTarget<R> {
        RelativeRouteTarget(route: route)
    }

    /// The current path with `query`, keeping the query items that `Query` does not write.
    ///
    /// A link to it is active when the current query reads as `query`.
    static func query<Query: QueryParams>(_ query: Query) -> Self where Self == QueryTarget<Query> {
        QueryTarget(query: query)
    }
}

extension Router {
    /// The nearest match of `type`, for relative navigation.
    func routeMatch(for type: ObjectIdentifier) -> RouteMatch? {
        let match = routeMatch?.nearest(type)
        assert(match != nil, "Relative navigation to a route type that is not matched here; use an absolute route.")
        return match
    }
}

#endif
