#if ExperimentalRouter

import ElementaryUI

/// Replaces the current location as soon as it appears.
///
/// ```swift
/// case .admin where !session.isAdmin:
///     Redirect(to: AppRoute.home)
/// ```
///
/// During server-side rendering it emits a `<meta http-equiv="refresh">` tag instead.
@View
public struct Redirect {
    @Environment(#Key(\.router)) var router

    let destination: Destination

    /// Redirects to `target`.
    public init(to target: some NavigationTarget) {
        destination = target.navigationDestination
    }

    public var body: some View {
        let router = router
        let destination = destination
        if router.state.isStatic {
            meta(
                .custom(name: "http-equiv", value: "refresh"),
                .custom(name: "content", value: "0; url=\(router.href(destination))")
            )
        } else {
            EmptyHTML()
                .onAppear {
                    router.replace(destination)
                }
        }
    }
}

#endif
