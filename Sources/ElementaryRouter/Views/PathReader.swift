#if ExperimentalRouter

import ElementaryUI

/// Renders content for the current path, matched with string patterns.
///
/// Meant for quick samples; prefer a typed ``Route()`` enum for real apps.
///
/// ```swift
/// PathReader { path in
///     if path.matches("/") { Home() }
///     else if let m = path.match("/users/:id"), let id = m["id", as: Int.self] { UserPage(id: id) }
///     else if let docs = path.match("/docs/*") { docs.mount { DocsSection() } }
///     else { NotFound() }
/// }
/// ```
///
/// Content of a `*` match that should resolve nested readers and relative links below the match goes in
/// ``RouteMatch/mount(_:)``.
@View
public struct PathReader<Content: View> {
    @Environment(#Key(\.router)) var router

    @ViewEquatableIgnored let content: (PathMatcher) -> Content

    /// Creates a view that matches the current path with string patterns.
    public init(@ContentBuilder content: @escaping (PathMatcher) -> Content) {
        self.content = content
    }

    public var body: some View {
        content(PathMatcher(router: router))
    }
}

#endif
