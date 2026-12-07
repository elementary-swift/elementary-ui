#if ExperimentalRouter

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

    /// Redirects to `target`.
    public init(to target: some NavigationTarget) {
        destination = target.navigationDestination
    }

    public var body: some View {
        let router = router
        let destination = destination
        if router.state.isStatic {
            // server render: record instead of navigating
            let _ = router.replace(destination)
        }
        EmptyHTML()
            .onAppear {
                router.replace(destination)
            }
    }
}

#endif
