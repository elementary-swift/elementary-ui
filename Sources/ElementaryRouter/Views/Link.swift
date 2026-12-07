#if ExperimentalRouter

import ElementaryUI

/// A link: a real `<a href>` that navigates client-side on plain left clicks.
///
/// ```swift
/// Link(to: AppRoute.user(id: 42)) { "Alice" }                       // absolute
/// Link(to: .relative(SettingsRoute.profile)) { "Profile" }          // relative to SettingsRoute's mount
/// Link(to: AppRoute.search.query(SearchQuery(q: "swift"))) { "Search" }
/// Link(to: .query(TabQuery(tab: .images))) { "Images" }             // current path, new query
/// Link(to: .path("/about")) { "About" }
/// ```
///
/// Clicks are handled by the router's link interception (see ``View/interceptsLinks(_:)``), so the link
/// also works for middle clicks, "open in new tab", and server-rendered HTML.
///
/// When the link is active (see ``Router/isActive(_:match:)``), it gets `aria-current="page"`. With
/// `.activeMatch(.prefix)`, paths below it count too (with `aria-current="true"`). Style it with CSS: `a[aria-current] { ... }`.
@View
public struct Link<Content: View> {
    @Environment(#Key(\.router)) var router

    let destination: Destination
    var activeMatch: ActiveMatch = .exact
    @ViewEquatableIgnored let content: () -> Content

    /// A link to `target`.
    public init(to target: some NavigationTarget, @ContentBuilder content: @escaping () -> Content) {
        destination = target.navigationDestination
        self.content = content
    }

    public var body: some View {
        let resolved = destination.resolve(in: router)
        a(.href(resolved.url)) {
            content()
        }
        .attributes(
            .custom(name: "aria-current", value: activeMatch == .exact ? "page" : "true"),
            when: router.isActive(destination, resolved: resolved, match: activeMatch)
        )
    }

    /// How the link decides that it is active. `.exact` by default; `.prefix` for section navigation.
    public consuming func activeMatch(_ match: ActiveMatch) -> Self {
        activeMatch = match
        return self
    }
}

#endif
