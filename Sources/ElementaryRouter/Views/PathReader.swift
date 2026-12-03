import ElementaryUI

/// Renders content for the current path, matched with string patterns.
///
/// Meant for quick samples; prefer a typed ``Routes()`` enum for real apps.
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

    @ViewEquatableIgnored let content: (RoutePath) -> Content

    /// Creates a view that matches the current path with string patterns.
    public init(@ContentBuilder content: @escaping (RoutePath) -> Content) {
        self.content = content
    }

    public var body: some View {
        let path = router.state.store.path
        let start = router.mounts.last?.offset(in: path.span) ?? 0
        let routePath = RoutePath(bytes: path, start: start)
        let rendered = content(routePath)
        let tailEnd = routePath.recorder.tailEnd
        let nested = tailEnd.map { [RouteMountRecord(type: nil, prefixEnd: $0)] } ?? []
        rendered
            .environment(#Key(\.router), router.mounting(type: nil, at: start, nested: nested, in: path))
    }
}
