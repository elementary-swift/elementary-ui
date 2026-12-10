#if false  // RouterLink and its styles are on hold

import ElementaryUI

/// A link to a navigation target, drawn by the ``RouterLinkStyle`` in the environment.
///
/// ```swift
/// RouterLink(to: AppRoute.user(id: 42)) { "Alice" }                       // absolute
/// RouterLink(to: .relative(SettingsRoute.profile)) { "Profile" }          // relative to where SettingsRoute matched
/// RouterLink(to: AppRoute.search.query(SearchQuery(q: "swift"))) { "Search" }
/// RouterLink(to: .query(TabQuery(tab: .images))) { "Images" }             // current path, new query
/// RouterLink(to: .path("/about")) { "About" }
/// ```
///
/// The default style renders a plain `<a href>`. Clicks are handled by the router's link interception
/// (see ``View/interceptsLinks(_:)``), so the link also works for middle clicks, "open in new tab", and
/// server-rendered HTML.
///
/// Opt into the active state with ``activeMatch(_:)``; only then does the link update when the location changes.
@View
public struct RouterLink<Label: View> {
    @Environment(#Key(\.router)) var router
    @Environment(#Key(\.routerLinkStyle)) var style

    let destination: Destination
    var activeMatch: ActiveMatch?
    @ViewEquatableIgnored let label: () -> Label

    /// A link to `target`.
    public init(to target: some NavigationTarget, @ContentBuilder label: @escaping () -> Label) {
        destination = target.navigationDestination
        self.label = label
    }

    public var body: some View {
        let resolved = destination.resolve(in: router)
        let isActive = activeMatch.map { router.isActive(destination, resolved: resolved, match: $0) } ?? false
        style.makeBody(
            RouterLinkStyleConfiguration(
                href: router.state.base.url(for: resolved),
                activeMatch: activeMatch,
                isActive: isActive,
                label: AnyView(label())
            )
        )
    }

    /// Tracks whether the link is active (see ``Router/isActive(_:match:)``): `.exact`, or `.prefix` for section
    /// navigation.
    public consuming func activeMatch(_ match: ActiveMatch) -> Self {
        activeMatch = match
        return self
    }
}

/// Draws a ``RouterLink``. Set it for a part of the view tree with ``View/routerLinkStyle(_:)``.
///
/// ```swift
/// struct NavLinkStyle: RouterLinkStyle {
///     func makeBody(configuration: Configuration) -> some View {
///         a(.href(configuration.href), .class(configuration.isActive ? "nav-link active" : "nav-link")) {
///             configuration.label
///         }
///     }
/// }
/// ```
///
/// Render an `<a>` with the configuration's `href` so that the link works without JavaScript and is
/// intercepted by the router.
public protocol RouterLinkStyle {
    associatedtype Body: View
    typealias Configuration = RouterLinkStyleConfiguration

    @ContentBuilder func makeBody(configuration: Configuration) -> Body
}

/// What a ``RouterLinkStyle`` draws.
public struct RouterLinkStyleConfiguration {
    /// The resolved URL of the link.
    public let href: String
    /// How the link decides that it is active, or `nil` if it did not opt in.
    public let activeMatch: ActiveMatch?
    /// Whether the current location matches the link. Always `false` without ``activeMatch``.
    public let isActive: Bool
    /// The content of the link.
    public let label: AnyView

    /// The `aria-current` value for an active link: `"page"`, or `"true"` for a `.prefix` match.
    public var ariaCurrent: String? {
        guard isActive else { return nil }
        return activeMatch == .prefix ? "true" : "page"
    }
}

/// A plain `<a href>`, with `aria-current` when active. Style it with CSS: `a[aria-current] { ... }`.
public struct PlainRouterLinkStyle: RouterLinkStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        a(.href(configuration.href)) {
            configuration.label
        }
        .attributes(.custom(name: "aria-current", value: configuration.ariaCurrent ?? ""), when: configuration.isActive)
    }
}

extension RouterLinkStyle where Self == PlainRouterLinkStyle {
    /// A plain `<a href>`.
    public static var plain: Self { PlainRouterLinkStyle() }
}

public extension View {
    /// Sets the style of the ``RouterLink``s in this view.
    consuming func routerLinkStyle(_ style: some RouterLinkStyle) -> some View<Tag> {
        environment(#Key(\.routerLinkStyle), AnyRouterLinkStyle(style))
    }
}

struct AnyRouterLinkStyle {
    let makeBody: (RouterLinkStyleConfiguration) -> AnyView

    init<Style: RouterLinkStyle>(_ style: Style) {
        makeBody = { AnyView(style.makeBody(configuration: $0)) }
    }
}

extension EnvironmentValues {
    @Entry var routerLinkStyle = AnyRouterLinkStyle(.plain)
}

#endif
