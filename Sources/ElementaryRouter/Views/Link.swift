import ElementaryUI

/// A link to a route: a real `<a href>` that navigates client-side on plain left clicks.
///
/// ```swift
/// Link(to: AppRoute.user(id: 42)) { "Alice" }                 // absolute
/// Link(relative: SettingsRoute.profile) { "Profile" }          // relative to SettingsRoute's mount
/// Link(to: AppRoute.search, query: SearchQuery(q: "swift")) { "Search" }
/// Link(to: "/about") { "About" }
/// ```
///
/// Clicks are handled by the router's link interception (see ``View/linkInterception(_:)``), so the link
/// also works for middle clicks, "open in new tab", and server-rendered HTML.
///
/// When the link's path is the current path, it gets `aria-current="page"`. With `.activeMatch(.prefix)`,
/// paths below it count too (with `aria-current="true"`). Style it with CSS: `a[aria-current] { ... }`.
@View
public struct Link<Content: View> {
    @Environment(#Key(\.router)) var router

    let destination: Destination
    var activeMatch: ActiveMatch = .exact
    @ViewEquatableIgnored let content: () -> Content

    init(_ destination: Destination, content: @escaping () -> Content) {
        self.destination = destination
        self.content = content
    }

    public var body: some View {
        let location = destination.resolve(in: router)
        let isActive =
            if case let .query(update) = destination {
                update.canonical(location.query) == update.canonical(router.state.store.query)
            } else {
                router.isActive(.location(location), match: activeMatch)
            }
        a(.href(location.url)) {
            content()
        }
        .attributes(.custom(name: "aria-current", value: activeMatch == .exact ? "page" : "true"), when: isActive)
    }

    /// How the link decides that it is active. `.exact` by default; `.prefix` for section navigation.
    public consuming func activeMatch(_ match: ActiveMatch) -> Self {
        activeMatch = match
        return self
    }
}

public extension Link {
    /// A link to `route` (absolute).
    init<R: Routes>(to route: R, @ContentBuilder content: @escaping () -> Content) {
        self.init(.route(route), content: content)
    }

    /// A link to `route` with query parameters (absolute).
    init<R: Routes, Q: QueryParams>(to route: R, query: Q, @ContentBuilder content: @escaping () -> Content) {
        self.init(.route(route, query: query.queryItems), content: content)
    }

    /// A link to an absolute URL like `/users/42?tab=a`.
    init(to url: String, @ContentBuilder content: @escaping () -> Content) {
        self.init(.location(Location(url)), content: content)
    }

    /// A link to `route`, relative to the nearest mount of `R`.
    init<R: Routes>(relative route: R, @ContentBuilder content: @escaping () -> Content) {
        self.init(.route(relative: route), content: content)
    }

    /// A link to `route` with query parameters, relative to the nearest mount of `R`.
    init<R: Routes, Q: QueryParams>(relative route: R, query: Q, @ContentBuilder content: @escaping () -> Content) {
        self.init(.route(relative: route, query: query.queryItems), content: content)
    }

    /// A link to a URL relative to the nearest mount, like `"profile"`.
    init(relative url: String, @ContentBuilder content: @escaping () -> Content) {
        self.init(.relativeURL(url), content: content)
    }

    /// A link to the current path with `query`, keeping query keys that `Q` does not own.
    ///
    /// It is active when the current query reads as `query`.
    ///
    /// ```swift
    /// Link(query: TabQuery(tab: .images)) { "Images" }
    /// Link(query: query.updating { $0.page += 1 }) { "Next" }   // inside a QueryReader
    /// ```
    init<Q: QueryParams>(query: Q, @ContentBuilder content: @escaping () -> Content) {
        self.init(.query(QueryUpdate(query)), content: content)
    }
}
