import ElementaryRouter
import ElementaryUI

/// A page heading plus the page-wide controls.
@View
struct DemoPage<Controls: View, Content: View> {
    @Environment(#Key(\.router)) var router

    let title: String
    let controls: Controls
    let content: Content

    init(_ title: String, @ContentBuilder controls: () -> Controls, @ContentBuilder content: () -> Content) {
        self.title = title
        self.controls = controls()
        self.content = content()
    }

    var body: some View {
        h1 { title }
        if let id = router.query(CaseQuery.self).id {
            // also the way back when `id` matches no case on this page
            p(.class("isolated")) {
                "Showing only \"\(id)\". "
                RouterAnchor(to: .query(CaseQuery(id: nil))) { "Show all" }
            }
        }
        div(.class("controls")) { controls }
        content
    }
}

extension DemoPage where Controls == EmptyContent {
    init(_ title: String, @ContentBuilder content: () -> Content) {
        self.init(title, controls: {}, content: content)
    }
}

@View
struct CaseGrid<Content: View> {
    let content: Content

    init(@ContentBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        div(.class("case-grid")) { content }
    }
}

/// `?case=<id>` shows only that case on its page.
struct CaseQuery: QueryParams {
    var id: String?

    init(id: String?) {
        self.id = id
    }

    init(query: QueryItems) {
        query.read("case", into: &id)
        if id?.isEmpty == true { id = nil }
    }

    func write(to query: inout QueryWriter) {
        query.write("case", id)
    }

    // the synthesized `==` would compare `String?` with Unicode normalization
    static func == (lhs: Self, rhs: Self) -> Bool {
        __routeValuesEqual(lhs.id, rhs.id)
    }
}

/// One variation. `id` is the stable handle tests use (`[data-case="<id>"]`).
@View
struct DemoCase<Content: View> {
    @Environment(#Key(\.router)) var router

    let id: String
    let label: String
    let content: Content

    init(_ id: String, label: String? = nil, @ContentBuilder content: () -> Content) {
        self.id = id
        self.label = label ?? id
        self.content = content()
    }

    var body: some View {
        let isolated = router.query(CaseQuery.self).id
        if isolated.map({ $0.utf8.elementsEqual(id.utf8) }) ?? true {
            div(.class("case"), .custom(name: "data-case", value: id)) {
                div(.class("stage")) { content }
                div(.class("case-label")) {
                    small { label }
                    RouterAnchor(to: .query(CaseQuery(id: isolated == nil ? id : nil))) {
                        isolated == nil ? "isolate" : "show all"
                    }
                    .attributes(.class("isolate"))
                }
            }
        }
    }
}

/// A page-level button tests address as `[data-control="<id>"]`.
func controlButton(_ id: String, _ title: String, action: @escaping () -> Void) -> some View<HTMLTag.button> {
    button(.custom(name: "data-control", value: id)) { title }
        .onClick { _ in action() }
}

/// Append-only text log that tests read as `pre.log`.
@View
struct LogView {
    // a plain String property diffs without Unicode tables; [String] would need them
    let text: String

    init(lines: [String]) {
        text = lines.joined(separator: "\n")
    }

    var body: some View {
        pre(.class("log")) { text }
    }
}
