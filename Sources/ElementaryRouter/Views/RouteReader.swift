#if ExperimentalRouter

import ElementaryUI

/// Renders content for the current route of type `R`.
///
/// ```swift
/// RouteReader(AppRoute.self) { route in
///     switch route {
///     case .home: HomePage()
///     case .user(let id): UserPage(id: id)
///     case .settings(let sub):
///         SettingsLayout {
///             switch sub {
///             case .index: SettingsIndex()
///             case .profile: ProfileForm()
///             }
///         }
///     }
/// } notFound: {
///     NotFound()
/// }
/// ```
///
/// A `RouteReader` parses the path that remains after its enclosing match: after an outer route
/// that embeds `R`, or after an opaque `*` tail of an outer route, or the whole path at the root.
/// Content below it sees a ``Router`` that knows these matches, so `.relative(_:)` targets resolve correctly.
@View
public struct RouteReader<R: Route, Content: View, NotFound: View> {
    @Environment(#Key(\.router)) var router

    let content: (R) -> Content
    let notFound: () -> NotFound

    /// Creates a view that switches on the current route of type `R`.
    public init(
        _ type: R.Type,
        @ContentBuilder content: @escaping (R) -> Content,
        @ContentBuilder notFound: @escaping () -> NotFound
    ) {
        self.content = content
        self.notFound = notFound
    }

    /// Creates a view that switches on the current route of a type that every path parses as.
    public init(_ type: R.Type, @ContentBuilder content: @escaping (R) -> Content) where R: CatchAllRoute, NotFound == EmptyHTML {
        self.content = content
        // unreachable unless `R` breaks the CatchAllRoute contract or a stale router is injected
        self.notFound = {
            assertionFailure("CatchAllRoute must match every path below its enclosing match")
            return EmptyHTML()
        }
    }

    public var body: some View {
        let location = router.state.store.pathLocation
        let start = router.start(of: R.self, in: location, orNearestMatch: true)
        let matched = start.flatMap { R.match(location, from: $0, below: router.routeMatch) }
        let childRouter = Router(
            state: router.state,
            // without a route, not-found content still resolves relative targets from where `R` starts
            routeMatch: matched?.match
                ?? RouteMatch(parent: router.routeMatch, type: ObjectIdentifier(R.self), url: location.url, prefixEnd: start ?? 0)
        )
        let route = matched?.route

        switchContent(route)
            .environment(#Key(\.router), childRouter)
    }

    @ContentBuilder
    private func switchContent(_ route: R?) -> some View {
        if let route {
            content(route)
        } else {
            notFound()
        }
    }
}

#endif
