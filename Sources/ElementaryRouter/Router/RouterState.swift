#if ExperimentalRouter

import BasicContainers
import ElementaryUI
import Reactivity
import _UTF8Internals

/// The reactive part of the router: what views read.
///
/// Path and query are separate properties, so a query-only change does not re-run route switches.
@Reactive
final class LocationStore {
    var path: String
    var query: QueryItems
    var hash: String
    @ReactiveIgnored var current: Location

    init(_ location: Location) {
        path = location.path
        query = location.query
        hash = location.hash
        current = location
    }

    /// Reading it subscribes to path, query, and hash.
    var location: Location {
        _ = path
        _ = query
        _ = hash
        return current
    }

    func apply(_ location: Location) {
        current = location
        if !path.utf8Equals(location.path) { path = location.path }
        if query != location.query { query = location.query }
        if !hash.utf8Equals(location.hash) { hash = location.hash }
    }
}

/// How a navigation was started.
public enum NavigationKind: Equatable {
    /// A new history entry.
    case push
    /// Replaces the current history entry.
    case replace
    /// Back or forward through existing entries.
    case traverse
}

/// Platform hooks for a router backed by a real browser history.
struct BrowserHistoryDriver {
    var push: (_ url: String, _ index: Int) -> Void
    var replace: (_ url: String, _ index: Int) -> Void
    /// Moves through the history; `silent` moves are not reported back.
    var go: (_ delta: Int, _ silent: Bool) -> Void
    var setInterceptsLinks: (_ value: Bool) -> Void
    /// Called after a committed navigation, so the platform can save and restore scroll positions.
    var didNavigate: (_ kind: NavigationKind, _ index: Int, _ pathChanged: Bool, _ hash: String) -> Void
}

/// The shared, non-view state of one router.
final class RouterState {
    enum Backend {
        /// In-memory history (tests, previews, non-browser hosts).
        case memory
        /// Server-side rendering: navigation is not possible.
        case `static`
        /// The browser history.
        case browser(BrowserHistoryDriver)
    }

    let store: LocationStore
    var backend: Backend

    /// The in-memory history entries (only used by the memory backend).
    var entries = UniqueArray<Location>()
    /// The index of the current history entry.
    var index: Int = 0

    var guards: [NavigationGuard] = []
    var redirectTarget: Location?
    private var isNavigating = false

    init(location: Location, backend: Backend) {
        self.store = LocationStore(location)
        self.backend = backend
        entries.append(location)
    }

    var location: Location { store.location }

    var isStatic: Bool {
        if case .static = backend { true } else { false }
    }

    var linkInterceptionScopes: [LinkInterceptionScope] = [] {
        didSet { updateLinkInterception() }
    }

    /// Applies the most recently mounted scope's setting.
    func updateLinkInterception() {
        guard case let .browser(driver) = backend else { return }
        driver.setInterceptsLinks(linkInterceptionScopes.last?.interception != .off)
    }

    // MARK: navigation

    /// Runs guards and commits the navigation. Returns `false` if it was cancelled.
    @discardableResult
    /// `delta` is the distance of a traversal.
    func navigate(to destination: Location, kind: NavigationKind, delta: Int = 0, redirects: Int = 0) -> Bool {
        if case .static = backend {
            // the first navigation during a server render is recorded as a redirect
            if redirectTarget == nil { redirectTarget = destination }
            return false
        }

        guard !isNavigating else {
            assertionFailure("Navigating from within a navigation guard is not supported; use attempt.redirect(to:)")
            return false
        }

        isNavigating = true
        var attempt = NavigationAttempt(from: store.current, to: destination, kind: kind, router: Router(state: self))
        for navigationGuard in guards.reversed() {
            if let router = navigationGuard.router { attempt.router = router }
            navigationGuard.handler(&attempt)
            if attempt.isCancelled || attempt.redirectTarget != nil { break }
        }
        isNavigating = false

        if attempt.isCancelled { return false }

        if let redirect = attempt.redirectTarget {
            guard redirects < 10 else {
                assertionFailure("Too many navigation redirects")
                return false
            }
            if kind == .traverse {
                // the traversal happened; the redirect replaces the entry it arrived at
                index += delta
                return navigate(to: redirect, kind: .replace, redirects: redirects + 1)
            }
            return navigate(to: redirect, kind: kind, redirects: redirects + 1)
        }

        commit(destination, kind: kind, delta: delta)
        return true
    }

    /// Moves through the history.
    func traverse(by delta: Int) {
        guard delta != 0 else { return }

        switch backend {
        case .static:
            return
        case let .browser(driver):
            // the browser reports the move back through `browserDidTraverse`
            driver.go(delta, false)
        case .memory:
            let target = index + delta
            guard entries.indices.contains(target) else { return }
            navigate(to: entries[target], kind: .traverse, delta: delta)
        }
    }

    private func commit(_ destination: Location, kind: NavigationKind, delta: Int) {
        let pathChanged = !destination.path.utf8Equals(store.path)
        // like the browser, navigating to the current URL does not add an entry
        let kind = kind == .push && destination == store.current ? .replace : kind

        switch kind {
        case .push:
            if case .memory = backend {
                entries.removeLast(entries.count - index - 1)
                entries.append(destination)
            }
            index += 1
        case .replace:
            if case .memory = backend { entries[index] = destination }
        case .traverse:
            index += delta
        }

        if case let .browser(driver) = backend {
            switch kind {
            case .push: driver.push(destination.url, index)
            case .replace: driver.replace(destination.url, index)
            case .traverse: break  // the browser already moved
            }
        }

        store.apply(destination)

        if case let .browser(driver) = backend {
            driver.didNavigate(kind, index, pathChanged, destination.hash)
        }
    }

    /// Called by the browser backend on `popstate`.
    func browserDidTraverse(to location: Location, index newIndex: Int) {
        let delta = newIndex - index
        if !navigate(to: location, kind: .traverse, delta: delta) {
            // cancelled: move the browser back to where it was, without reporting it
            if case let .browser(driver) = backend, delta != 0 {
                driver.go(-delta, true)
            }
        }
    }
}

#endif
