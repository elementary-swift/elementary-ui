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
        source.pathBytes != destination.pathBytes
    }

    /// Stops the navigation. For back and forward, the browser is moved back to where it was.
    public mutating func cancel() {
        isCancelled = true
    }

    /// Navigates to `route` (absolute) instead.
    public mutating func redirect<R: Routes>(to route: R) {
        redirect(.route(route))
    }

    /// Navigates to `route` with query parameters (absolute) instead.
    public mutating func redirect<R: Routes, Q: QueryParams>(to route: R, query: Q) {
        redirect(.route(route, query: query.queryItems))
    }

    /// Navigates to an absolute URL like `/login?next=%2Fa` instead.
    public mutating func redirect(to url: String) {
        redirect(.location(Location(url)))
    }

    /// Navigates to `route` instead, relative to the handler's mount of `R`.
    public mutating func redirect<R: Routes>(relative route: R) {
        redirect(.route(relative: route))
    }

    /// Navigates to `route` with query parameters instead, relative to the handler's mount of `R`.
    public mutating func redirect<R: Routes, Q: QueryParams>(relative route: R, query: Q) {
        redirect(.route(relative: route, query: query.queryItems))
    }

    /// Navigates to a URL relative to the handler's nearest mount instead.
    public mutating func redirect(relative url: String) {
        redirect(.relativeURL(url))
    }

    mutating func redirect(_ destination: Destination) {
        redirectTarget = destination.resolve(in: router)
    }

    /// Parses the destination path as a route type mounted at `/`.
    ///
    /// ```swift
    /// if case .admin? = attempt.route(AppRoute.self) { attempt.redirect(to: AppRoute.home) }
    /// ```
    public func route<R: Routes>(_ type: R.Type) -> R? {
        destination.route(type)
    }
}
