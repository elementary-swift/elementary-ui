#if ExperimentalRouter

import _UTF8Internals

/// A navigation that has not been committed yet, passed to ``navigationGuard(_:)`` handlers.
///
/// ```swift
/// ProfileForm()
///     .navigationGuard { attempt in
///         if hasUnsavedChanges { attempt.cancel() }
///     }
/// ```
public struct NavigationAttempt {
    /// The current location.
    public let source: Location
    /// Where the navigation is going.
    public let destination: Location
    /// How the navigation was started.
    public let kind: NavigationKind

    var isCancelled = false
    var redirectTarget: Location?
    /// The router of the view that registered the running handler, for relative redirects.
    var router: Router

    init(from source: Location, to destination: Location, kind: NavigationKind, router: Router) {
        self.source = source
        self.destination = destination
        self.kind = kind
        self.router = router
    }

    /// Whether the destination is a different path (as opposed to a query or hash change only).
    public var changesPath: Bool {
        !source.path.utf8Equals(destination.path)
    }

    /// Stops the navigation. For back and forward, the browser is moved back to where it was.
    public mutating func cancel() {
        isCancelled = true
    }

    /// Navigates to `target` instead. Relative targets resolve against the mounts of the view that registered the guard.
    ///
    /// ```swift
    /// if case .admin? = AppRoute(path: attempt.destination.path) { attempt.redirect(to: AppRoute.home) }
    /// ```
    public mutating func redirect(to target: some NavigationTarget) {
        redirectTarget = target.navigationDestination.resolve(in: router)
    }
}

#endif
