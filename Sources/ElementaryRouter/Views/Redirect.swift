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
public struct Redirect<Target: NavigationTarget> {
    @Environment(#Key(\.router)) var router

    let target: Target

    /// Redirects to `target`.
    public init(to target: Target) {
        self.target = target
    }

    public var body: some View {
        let router = router
        let target = target
        if router.state.isStatic {
            meta(
                .custom(name: "http-equiv", value: "refresh"),
                .custom(name: "content", value: "0; url=\(router.href(target))")
            )
        } else {
            EmptyHTML()
                .onAppear {
                    router.replace(target)
                }
        }
    }
}

#endif
