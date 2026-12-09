#if ExperimentalRouter

import ElementaryUI

/// An `<a>` element linking to a navigation target, resolved by the router in the environment.
///
/// ```swift
/// RouterAnchor(to: AppRoute.user(id: 42)) { "Alice" }                          // absolute
/// RouterAnchor(to: .relative(SettingsRoute.profile)) { "Profile" }             // relative to SettingsRoute's mount
/// RouterAnchor(to: AppRoute.search.query(SearchQuery(q: "swift"))) { "Search" }
/// RouterAnchor(to: .query(TabQuery(tab: .images))) { "Images" }                // current path, new query
/// RouterAnchor(to: AppRoute.settings(.index), activeMatch: .prefix) { "Settings" }
///     .attributes(.class("nav"))
/// ```
///
/// It renders a real `<a href>`; add attributes as on any `a` (the router sets `href`). Clicks are handled by the
/// router's link interception (see ``View/interceptsLinks(_:)``), so the link also works for middle clicks, "open in
/// new tab", and server-rendered HTML.
@View
public struct RouterAnchor<Content: View> {
    @Environment(#Key(\.router)) var router

    let destination: Destination
    let activeMatch: ActiveMatch?
    let content: Content

    /// An `<a>` linking to `target`.
    ///
    /// With `activeMatch`, the link sets `aria-current` while it is active (see ``Router/isActive(_:match:)``):
    /// `"page"` for `.exact`, `"true"` for `.prefix`. Style it with CSS: `a[aria-current] { ... }`. Without it, the
    /// link does not track the current location.
    public init(
        to target: some NavigationTarget,
        activeMatch: ActiveMatch? = nil,
        @ContentBuilder content: () -> Content
    ) {
        destination = target.navigationDestination
        self.activeMatch = activeMatch
        self.content = content()
    }

    public var body: some View<HTMLTag.a> {
        let resolved = destination.resolve(in: router)
        let isActive = activeMatch.map { router.isActive(destination, resolved: resolved, match: $0) } ?? false
        a(.href(router.state.base.url(for: resolved))) { content }
            .attributes(.custom(name: "aria-current", value: activeMatch == .prefix ? "true" : "page"), when: isActive)
    }
}

#endif
