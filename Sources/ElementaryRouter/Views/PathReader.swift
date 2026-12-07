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
///     else if path.match("/docs/*") != nil { DocsSection() }
///     else { NotFound() }
/// }
/// ```
///
/// A successful `match` with a trailing `*` becomes the mount for nested route readers and relative links.
@View
public struct PathReader<Content: View> {
    @Environment(#Key(\.router)) var router

    @ViewEquatableIgnored let content: (PathMatcher) -> Content

    /// Creates a view that matches the current path with string patterns.
    public init(@ContentBuilder content: @escaping (PathMatcher) -> Content) {
        self.content = content
    }

    public var body: some View {
        let path = router.state.store.path
        let matcher = PathMatcher(path: path, start: router.mount?.start(in: path) ?? 0)
        let rendered = content(matcher)
        let childRouter = matcher.recorder.tailStart.map {
            router.mounted(Mount(parent: router.mount, type: nil, path: path.utf8Span.span, end: $0))
        }
        rendered
            .environment(#Key(\.router), childRouter ?? router)
    }
}

#endif
