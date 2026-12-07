#if ExperimentalRouter

import ElementaryUI

/// Renders content for the current query, read as typed parameters.
///
/// ```swift
/// case .search:
///     QueryReader(SearchQuery.self) { query in
///         Results(q: query.q, page: query.page)
///         switch query.tab {
///         case .all: AllResults()
///         case .images: ImageGrid()
///         }
///     }
/// ```
///
/// Missing or malformed values keep their defaults, so there is always a value to render.
/// Only query changes update the content; path changes do not.
@View
public struct QueryReader<Q: QueryParams, Content: View> {
    @Environment(#Key(\.router)) var router

    @ViewEquatableIgnored let content: (Q) -> Content

    /// Creates a view that renders the current query of type `Q`.
    public init(_ type: Q.Type, @ContentBuilder content: @escaping (Q) -> Content) {
        self.content = content
    }

    public var body: some View {
        content(router.query(Q.self))
    }
}

#endif
