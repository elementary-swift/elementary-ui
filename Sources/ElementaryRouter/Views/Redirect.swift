import ElementaryUI

/// Replaces the current location as soon as it appears.
///
/// ```swift
/// case .admin where !session.isAdmin:
///     Redirect(to: AppRoute.home)
/// ```
///
/// During server-side rendering with ``Router/static(url:)``, the target is recorded in
/// ``Router/redirectTarget`` so the server can respond with a redirect status instead.
@View
public struct Redirect {
    @Environment(#Key(\.router)) var router

    let destination: Destination

    /// Redirects to `route` (absolute).
    public init<R: Routes>(to route: R) {
        destination = .route(route)
    }

    /// Redirects to `route` with query parameters (absolute).
    public init<R: Routes, Q: QueryParams>(to route: R, query: Q) {
        destination = .route(route, query: query.queryItems)
    }

    /// Redirects to an absolute URL.
    public init(to url: String) {
        destination = .location(Location(url))
    }

    /// Redirects to `route`, relative to the nearest mount of `R`.
    public init<R: Routes>(relative route: R) {
        destination = .route(relative: route)
    }

    /// Redirects to `route` with query parameters, relative to the nearest mount of `R`.
    public init<R: Routes, Q: QueryParams>(relative route: R, query: Q) {
        destination = .route(relative: route, query: query.queryItems)
    }

    /// Redirects to a URL relative to the nearest mount.
    public init(relative url: String) {
        destination = .relativeURL(url)
    }

    public var body: some View {
        let router = router
        let destination = destination
        if router.state.isStatic {
            // server render: record instead of navigating
            let _ = router.navigate(to: destination, kind: .replace)
        }
        EmptyHTML()
            .onAppear {
                router.navigate(to: destination, kind: .replace)
            }
    }
}
