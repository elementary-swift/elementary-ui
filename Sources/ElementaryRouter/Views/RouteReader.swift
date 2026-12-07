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
/// A `RouteReader` parses the path that remains after its enclosing mount: after an outer route
/// that embeds `R`, or after an opaque `*` tail of an outer route, or the whole path at the root.
/// Content below it sees a ``Router`` that knows these mounts, so `.relative(_:)` targets resolve correctly.
@View
public struct RouteReader<R: Route, Content: View, NotFound: View> {
    @Environment(#Key(\.router)) var router

    @ViewEquatableIgnored let content: (R) -> Content
    @ViewEquatableIgnored let notFound: () -> NotFound

    /// Creates a view that switches on the current route of type `R`.
    public init(
        _ type: R.Type,
        @ContentBuilder content: @escaping (R) -> Content,
        @ContentBuilder notFound: @escaping () -> NotFound
    ) {
        self.content = content
        self.notFound = notFound
    }

    public var body: some View {
        let path = router.state.store.path
        let start = router.start(of: R.self, in: path, orNearestMount: true)
        let matched = start.flatMap { R.match(path, from: $0, below: router.mount) }
        let childRouter = router.mounted(
            matched?.mount
                ?? Mount(parent: router.mount, type: ObjectIdentifier(R.self), path: path.utf8Span.span, end: start ?? 0)
        )
        let route = matched?.route

        if let route {
            content(route)
                .environment(#Key(\.router), childRouter)
        } else {
            notFound()
                .environment(#Key(\.router), childRouter)
        }
    }
}

#endif
