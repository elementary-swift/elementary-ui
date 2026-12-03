import ElementaryUI
import Reactivity

/// Navigation and route state, read from the environment.
///
/// ```swift
/// @View struct ProfileForm {
///     @Environment(#Key(\.router)) var router
///
///     var body: some View {
///         button { "Done" }.onClick {
///             router.push(AppRoute.home)                       // absolute
///             router.replace(relative: SettingsRoute.index)    // relative to SettingsRoute's mount
///         }
///     }
/// }
/// ```
///
/// Calls without a label are absolute: routes print from `/`. Calls with `relative:` resolve against the
/// nearest enclosing mount of the route's type (a ``RouteReader`` for that type, or a parent route that embeds it);
/// using one where the type is not mounted is a programmer error. Relative strings resolve against the nearest mount
/// of any type, or `/`.
///
/// Reads (``location``, ``query``, ``route(_:)``, ``isActive(_:match:)``) are reactive: views that read them update
/// when the location changes. Path and query are tracked separately.
public struct Router: Equatable {
    let state: RouterState
    var mounts: [RouteMount]

    init(state: RouterState, mounts: [RouteMount] = []) {
        self.state = state
        self.mounts = mounts
    }

    public static func == (lhs: Router, rhs: Router) -> Bool {
        lhs.state === rhs.state && lhs.mounts == rhs.mounts
    }

    // MARK: creating routers

    /// A router with an in-memory history, starting at `url`. Useful for tests and previews.
    public static func memory(url: String = "/") -> Router {
        Router(state: RouterState(location: Location(url), backend: .memory))
    }

    /// A router for server-side rendering a single URL. Navigation is not possible;
    /// a ``Redirect`` (or any navigation) during rendering is recorded in ``redirectTarget``.
    ///
    /// ```swift
    /// let router = Router.static(url: request.uri.description)
    /// let html = App().environment(#Key(\.router), router).render()
    /// if let redirect = router.redirectTarget { /* respond with 302 */ }
    /// ```
    public static func `static`(url: String) -> Router {
        Router(state: RouterState(location: Location(url), backend: .static))
    }

    /// The default router: backed by the browser history in the browser, an in-memory history elsewhere.
    public static var shared: Router {
        Router(state: RouterState.shared)
    }

    /// On a static router, the location that rendering tried to navigate to (e.g. through ``Redirect``).
    public var redirectTarget: Location? {
        state.redirectTarget
    }

    // MARK: reading

    /// The current location. Reading it subscribes to path, query, and hash changes.
    public var location: Location {
        state.store.location
    }

    /// The current query items. Reading it subscribes to query changes only.
    public var query: QueryItems {
        state.store.query
    }

    /// The current query, read as typed parameters. Missing or malformed values keep their defaults.
    public func query<Q: QueryParams>(_ type: Q.Type) -> Q {
        Q(state.store.query)
    }

    /// The current route of type `R`, parsed after `R`'s mount (or from `/` if `R` is not mounted).
    ///
    /// Use it with pattern matching:
    ///
    /// ```swift
    /// if case .settings(.profile)? = router.route(AppRoute.self) { ... }
    /// ```
    public func route<R: Routes>(_ type: R.Type) -> R? {
        let path = state.store.path
        guard let start = parseStart(for: R.self, in: path.span, orNearestMount: false) else { return nil }
        var parser = RouteParser(path.span, start: start)
        return R._parse(&parser)
    }

    /// Whether `route` (absolute) is the current path.
    public func isActive<R: Routes>(_ route: R, match: ActiveMatch = .exact) -> Bool {
        isActive(.route(route), match: match)
    }

    /// Whether `route` (relative to `R`'s mount) is the current path.
    public func isActive<R: Routes>(relative route: R, match: ActiveMatch = .exact) -> Bool {
        isActive(.route(relative: route), match: match)
    }

    /// Whether the absolute path `path` is the current path.
    public func isActive(_ path: String, match: ActiveMatch = .exact) -> Bool {
        isActive(.location(Location(path)), match: match)
    }

    func isActive(_ destination: Destination, match: ActiveMatch) -> Bool {
        let current = state.store.path
        let target = destination.resolve(in: self).pathBytes
        return switch match {
        case .exact: _pathsEqual(current.span, target.span)
        case .prefix: _pathHasPrefix(current.span, target.span)
        }
    }

    // MARK: URLs

    /// The URL of `route` (absolute).
    public func href<R: Routes>(_ route: R) -> String {
        route.path
    }

    /// The URL of `route` with query parameters (absolute).
    public func href<R: Routes, Q: QueryParams>(_ route: R, query: Q) -> String {
        href(.route(route, query: query.queryItems))
    }

    /// The URL of `route`, relative to `R`'s mount.
    public func href<R: Routes>(relative route: R) -> String {
        href(.route(relative: route))
    }

    /// The URL of `route` with query parameters, relative to `R`'s mount.
    public func href<R: Routes, Q: QueryParams>(relative route: R, query: Q) -> String {
        href(.route(relative: route, query: query.queryItems))
    }

    /// Resolves a relative URL string (e.g. `"profile?tab=a"`) against the nearest mount.
    public func href(relative url: String) -> String {
        href(.relativeURL(url))
    }

    func href(_ destination: Destination) -> String {
        destination.resolve(in: self).url
    }

    // MARK: navigating

    /// Navigates to `route` (absolute), adding a history entry.
    public func push<R: Routes>(_ route: R) {
        navigate(to: .route(route), kind: .push)
    }

    /// Navigates to `route` with query parameters (absolute), adding a history entry.
    public func push<R: Routes, Q: QueryParams>(_ route: R, query: Q) {
        navigate(to: .route(route, query: query.queryItems), kind: .push)
    }

    /// Navigates to `route` relative to `R`'s mount, adding a history entry.
    public func push<R: Routes>(relative route: R) {
        navigate(to: .route(relative: route), kind: .push)
    }

    /// Navigates to `route` with query parameters relative to `R`'s mount, adding a history entry.
    public func push<R: Routes, Q: QueryParams>(relative route: R, query: Q) {
        navigate(to: .route(relative: route, query: query.queryItems), kind: .push)
    }

    /// Navigates to an absolute URL like `/users/1?tab=a`, adding a history entry.
    public func push(_ url: String) {
        navigate(to: .location(Location(url)), kind: .push)
    }

    /// Navigates to a URL relative to the nearest mount, adding a history entry.
    public func push(relative url: String) {
        navigate(to: .relativeURL(url), kind: .push)
    }

    /// Like ``push(_:)-(R)``, but replaces the current history entry.
    public func replace<R: Routes>(_ route: R) {
        navigate(to: .route(route), kind: .replace)
    }

    /// Like ``push(_:query:)``, but replaces the current history entry.
    public func replace<R: Routes, Q: QueryParams>(_ route: R, query: Q) {
        navigate(to: .route(route, query: query.queryItems), kind: .replace)
    }

    /// Like ``push(relative:)-(R)``, but replaces the current history entry.
    public func replace<R: Routes>(relative route: R) {
        navigate(to: .route(relative: route), kind: .replace)
    }

    /// Like ``push(relative:query:)``, but replaces the current history entry.
    public func replace<R: Routes, Q: QueryParams>(relative route: R, query: Q) {
        navigate(to: .route(relative: route, query: query.queryItems), kind: .replace)
    }

    /// Like ``push(_:)-(String)``, but replaces the current history entry.
    public func replace(_ url: String) {
        navigate(to: .location(Location(url)), kind: .replace)
    }

    /// Like ``push(relative:)-(String)``, but replaces the current history entry.
    public func replace(relative url: String) {
        navigate(to: .relativeURL(url), kind: .replace)
    }

    func navigate(to destination: Destination, kind: NavigationKind) {
        state.navigate(to: destination.resolve(in: self), kind: kind)
    }

    /// Goes back one entry in the history.
    public func back() {
        state.traverse(by: -1)
    }

    /// Goes forward one entry in the history.
    public func forward() {
        state.traverse(by: 1)
    }

    // MARK: query updates

    /// Replaces the query with `query`, keeping keys that `Q` does not own. The path stays the same.
    public func setQuery<Q: QueryParams>(_ query: Q, mode: HistoryMode = .replace) {
        var destination = state.store.location
        destination.query = query.merged(into: destination.query)
        state.navigate(to: destination, kind: mode == .push ? .push : .replace)
    }

    /// Updates the typed query in place, keeping keys that `Q` does not own. The path stays the same.
    ///
    /// ```swift
    /// router.updateQuery(SearchQuery.self) { $0.page += 1 }
    /// ```
    public func updateQuery<Q: QueryParams>(_ type: Q.Type, mode: HistoryMode = .replace, _ update: (inout Q) -> Void) {
        setQuery(query(Q.self).updating(update), mode: mode)
    }

    // MARK: mount resolution

    /// The prefix for relative navigation to a route type: its nearest mount.
    func relativePrefix(for type: ObjectIdentifier) -> ArraySlice<UInt8> {
        guard let mount = mounts.last(where: { $0.type == type }) else {
            assertionFailure("Relative navigation to a route type that is not mounted here; use an absolute route.")
            return []
        }
        return mount.prefix
    }

    func relativeLocation(_ url: String) -> Location {
        var bytes = Array(mounts.last?.prefix ?? [])
        if let first = url.utf8.first, first != ._slash, first != ._question, first != ._hash {
            bytes.append(._slash)
        }
        bytes.append(contentsOf: url.utf8)
        return Location(url: bytes.span)
    }

    /// Where parsing `R` starts: after `R`'s nearest mount, optionally falling back to the nearest mount of any type,
    /// else at `/`. `nil` if the mount is stale (the path no longer starts with its prefix).
    func parseStart<R: Routes>(for _: R.Type, in path: Span<UInt8>, orNearestMount: Bool) -> Int? {
        let id = ObjectIdentifier(R.self)
        guard let mount = mounts.last(where: { $0.type == id }) ?? (orNearestMount ? mounts.last : nil) else { return 0 }
        return mount.offset(in: path)
    }

    /// The router for content below a ``RouteReader`` that parsed from `start`.
    func mounting(type: ObjectIdentifier?, at start: Int, nested: [RouteMountRecord], in path: [UInt8]) -> Router {
        var router = self
        router.mounts.append(RouteMount(type: type, prefix: path[0..<start]))
        for record in nested {
            router.mounts.append(RouteMount(type: record.type, prefix: path[0..<record.prefixEnd]))
        }
        return router
    }
}

/// How a link or ``Router/isActive(_:match:)`` compares a target with the current path.
public enum ActiveMatch: Equatable {
    /// The current path is the target.
    case exact
    /// The current path is the target or below it (segment-wise).
    case prefix
}

/// A point in the path where a route type (or an opaque tail) starts.
struct RouteMount: Equatable {
    /// `nil` for opaque tails and string-matched mounts.
    var type: ObjectIdentifier?
    /// The consumed path before the mount, e.g. `/settings`. Shares storage with the location buffer.
    var prefix: ArraySlice<UInt8>

    func offset(in path: Span<UInt8>) -> Int? {
        guard path.count >= prefix.count, path.extracting(..<prefix.count)._equals(prefix.span) else { return nil }
        return prefix.count
    }
}

extension EnvironmentValues {
    /// The router for this part of the view tree.
    @Entry public var router: Router = .shared
}
