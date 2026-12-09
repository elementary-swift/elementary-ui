#if ExperimentalRouter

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
///             router.push(AppRoute.home)                          // absolute
///             router.replace(.relative(SettingsRoute.index))      // relative to SettingsRoute's mount
///         }
///     }
/// }
/// ```
///
/// Every navigation API takes a ``NavigationTarget``: a route value (absolute) or a ``Destination``.
///
/// Reads (``location``, ``query``, ``route(_:)``, ``isActive(_:match:)``) are reactive: views that read them update
/// when the location changes. Path and query are tracked separately.
public struct Router: Equatable {
    let state: RouterState
    /// The innermost mount of the view reading this router.
    let mount: Mount?

    init(state: RouterState, mount: Mount? = nil) {
        self.state = state
        self.mount = mount
    }

    public static func == (lhs: Router, rhs: Router) -> Bool {
        lhs.state === rhs.state && Mount.chainsEqual(lhs.mount, rhs.mount)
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
    public func query<Query: QueryParams>(_: Query.Type) -> Query {
        Query(query: state.store.query)
    }

    /// The current route of type `R`, parsed after `R`'s mount (or from `/` if `R` is not mounted).
    ///
    /// ```swift
    /// if case .settings(.profile)? = router.route(AppRoute.self) { ... }
    /// ```
    public func route<R: Route>(_: R.Type) -> R? {
        let location = state.store.pathLocation
        guard let start = start(of: R.self, in: location, orNearestMount: false) else { return nil }
        return R.match(location, from: start, below: nil)?.route
    }

    /// Whether `target` is the current path. For `.query(_:)` targets, whether the current query reads the same.
    public func isActive(_ target: some NavigationTarget, match: ActiveMatch = .exact) -> Bool {
        let destination = target.navigationDestination
        return isActive(destination, resolved: destination.resolve(in: self), match: match)
    }

    func isActive(_ destination: Destination, resolved: Location, match: ActiveMatch) -> Bool {
        if case let .query(update) = destination.kind {
            return update.isCurrent(state.store.query)
        }
        return state.store.pathLocation.pathMatches(resolved, exact: match == .exact)
    }

    /// The URL of `target`.
    public func href(_ target: some NavigationTarget) -> String {
        target.navigationDestination.resolve(in: self).url
    }

    // MARK: navigating

    /// Navigates to `target`, adding a history entry.
    public func push(_ target: some NavigationTarget) {
        state.navigate(to: target.navigationDestination.resolve(in: self), kind: .push)
    }

    /// Navigates to `target`, replacing the current history entry.
    public func replace(_ target: some NavigationTarget) {
        state.navigate(to: target.navigationDestination.resolve(in: self), kind: .replace)
    }

    /// Goes back one entry in the history.
    public func back() {
        state.traverse(by: -1)
    }

    /// Goes forward one entry in the history.
    public func forward() {
        state.traverse(by: 1)
    }

    /// Updates the typed query in place, replacing the current history entry. Keys that `Query` does not write are
    /// kept.
    ///
    /// ```swift
    /// router.updateQuery(SearchQuery.self) { $0.page += 1 }
    /// ```
    public func updateQuery<Query: QueryParams>(_: Query.Type, _ update: (inout Query) -> Void) {
        replace(.query(query(Query.self).updating(update)))
    }

    // MARK: mounts

    /// Where content of `R` starts in the path of `location`: after `R`'s nearest mount, optionally falling back to the nearest
    /// mount of any type, else at `/`. `nil` if the path is no longer below that mount.
    func start<R: Route>(of _: R.Type, in location: Location, orNearestMount: Bool) -> Int? {
        guard let mount = mount?.nearest(ObjectIdentifier(R.self)) ?? (orNearestMount ? mount : nil) else { return 0 }
        return mount.start(in: location)
    }

    /// The router for content below `mount`.
    func mounted(_ mount: Mount) -> Router {
        Router(state: state, mount: mount)
    }
}

/// How a link or ``Router/isActive(_:match:)`` compares a target with the current path.
public enum ActiveMatch: Equatable {
    /// The current path is the target.
    case exact
    /// The current path is the target or below it (segment-wise).
    case prefix
}

extension EnvironmentValues {
    /// The router for this part of the view tree.
    @Entry public var router: Router = .shared
}

#endif
