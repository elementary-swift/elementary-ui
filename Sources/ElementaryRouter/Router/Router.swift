#if ExperimentalRouter

import ElementaryUI
import Reactivity
import _UTF8Internals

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
    let mount: RouteMount?

    init(state: RouterState, mount: RouteMount? = nil) {
        self.state = state
        self.mount = mount
    }

    public static func == (lhs: Router, rhs: Router) -> Bool {
        lhs.state === rhs.state && RouteMount.equal(lhs.mount, rhs.mount)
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
    /// ```swift
    /// if case .settings(.profile)? = router.route(AppRoute.self) { ... }
    /// ```
    public func route<R: Routes>(_ type: R.Type) -> R? {
        let path = state.store.path
        guard let start = parseStart(for: R.self, in: path, orNearestMount: false) else { return nil }
        return R.parse(path, from: start)
    }

    /// Whether `target` is the current path. For `.query(_:)` targets, whether the current query reads the same.
    public func isActive(_ target: some NavigationTarget, match: ActiveMatch = .exact) -> Bool {
        let destination = target._destination
        let resolved = destination.resolve(in: self)
        if case let .query(update) = destination.kind {
            return update.canonical(resolved.query) == update.canonical(state.store.query)
        }
        return switch match {
        case .exact: pathsEqual(state.store.path, resolved.path)
        case .prefix: pathHasPrefix(state.store.path, resolved.path)
        }
    }

    /// The URL of `target`.
    public func href(_ target: some NavigationTarget) -> String {
        target._destination.resolve(in: self).url
    }

    // MARK: navigating

    /// Navigates to `target`, adding a history entry.
    public func push(_ target: some NavigationTarget) {
        state.navigate(to: target._destination.resolve(in: self), kind: .push)
    }

    /// Navigates to `target`, replacing the current history entry.
    public func replace(_ target: some NavigationTarget) {
        state.navigate(to: target._destination.resolve(in: self), kind: .replace)
    }

    /// Goes back one entry in the history.
    public func back() {
        state.traverse(by: -1)
    }

    /// Goes forward one entry in the history.
    public func forward() {
        state.traverse(by: 1)
    }

    /// Updates the typed query in place, replacing the current history entry. Keys that `Q` does not own are kept.
    ///
    /// ```swift
    /// router.updateQuery(SearchQuery.self) { $0.page += 1 }
    /// ```
    public func updateQuery<Q: QueryParams>(_ type: Q.Type, _ update: (inout Q) -> Void) {
        replace(.query(query(Q.self).updating(update)))
    }

    // MARK: mount resolution

    /// The prefix for relative navigation to a route type: its nearest mount.
    func relativePrefix(for type: ObjectIdentifier) -> String {
        guard let mount = mount?.nearest(type) else {
            assertionFailure("Relative navigation to a route type that is not mounted here; use an absolute route.")
            return ""
        }
        return mount.prefix
    }

    func relativeLocation(_ url: String) -> Location {
        var text = mount?.prefix ?? ""
        if let first = firstByte(url), first != ASCII.slash, first != ASCII.question, first != ASCII.hash {
            text += "/"
        }
        text += url
        return Location(text)
    }

    /// Where parsing `R` starts: after `R`'s nearest mount, optionally falling back to the nearest mount of any type,
    /// else at `/`. `nil` if the mount is stale (the path no longer starts with its prefix).
    func parseStart<R: Routes>(for _: R.Type, in path: String, orNearestMount: Bool) -> Int? {
        guard let mount = mount?.nearest(ObjectIdentifier(R.self)) ?? (orNearestMount ? mount : nil) else { return 0 }
        return mount.offset(in: path)
    }

    /// The router below a ``PathReader`` that matched from `start`, with a `*` tail ending at `tailEnd`.
    func mounting(_ path: String, at start: Int, tailEnd: Int?) -> Router {
        let bytes = path.utf8Span.span
        var mount = RouteMount(parent: mount, type: nil, path: bytes, end: start)
        if let tailEnd {
            mount = RouteMount(parent: mount, type: nil, path: bytes, end: tailEnd)
        }
        return Router(state: state, mount: mount)
    }
}

/// How a link or ``Router/isActive(_:match:)`` compares a target with the current path.
public enum ActiveMatch: Equatable {
    /// The current path is the target.
    case exact
    /// The current path is the target or below it (segment-wise).
    case prefix
}

/// A point in the path where a route type (or an opaque tail) starts, linked to the mounts above it.
final class RouteMount {
    let parent: RouteMount?
    /// `nil` for opaque tails and string-matched mounts.
    let type: ObjectIdentifier?
    /// The consumed path before the mount, e.g. `/settings`.
    let prefix: String

    init(parent: RouteMount?, type: ObjectIdentifier?, path: Span<UInt8>, end: Int) {
        self.parent = parent
        self.type = type
        prefix = string(path.extracting(..<end))
    }

    func nearest(_ type: ObjectIdentifier) -> RouteMount? {
        var mount: RouteMount? = self
        while let current = mount {
            if current.type == type { return current }
            mount = current.parent
        }
        return nil
    }

    /// Where the mounted content starts in `path`, in UTF-8 bytes.
    func offset(in path: String) -> Int? {
        let path = path.utf8Span.span
        let prefix = prefix.utf8Span.span
        guard path.count >= prefix.count, utf8Equal(path.extracting(..<prefix.count), prefix) else { return nil }
        return prefix.count
    }

    static func equal(_ lhs: RouteMount?, _ rhs: RouteMount?) -> Bool {
        var lhs = lhs
        var rhs = rhs
        while let l = lhs, let r = rhs {
            if l === r { return true }
            guard l.type == r.type, l.prefix.utf8Equals(r.prefix) else { return false }
            lhs = l.parent
            rhs = r.parent
        }
        return lhs == nil && rhs == nil
    }
}

extension EnvironmentValues {
    /// The router for this part of the view tree.
    @Entry public var router: Router = .shared
}

#endif
