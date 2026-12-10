#if ExperimentalRouter

import ElementaryRouter
import Reactivity
import Testing

@testable @_spi(Benchmarking) import ElementaryUI

extension TestDOM.NodeRef {
    var html: String {
        switch kind {
        case let .text(text):
            return text
        case let .element(data):
            let attributes = data.attributes.keys.sorted().map { key in
                if let value = data.attributes[key] ?? nil { " \(key)=\"\(value)\"" } else { " \(key)" }
            }.joined()
            return "<\(data.tag)\(attributes)>\(children.map(\.html).joined())</\(data.tag)>"
        }
    }
}

@View
private struct DOMApp {
    var body: some View {
        RouteReader(AppRoute.self) { route in
            switch route {
            case .home: h1 { "home" }
            case .user(let id): p { "user \(id)" }
            case .docs: DocsSection()
            default: h1 { "other" }
            }
        } notFound: {
            h1 { "not found" }
        }
    }
}

@Reactive
private final class LabelModel {
    var name = "Alice"
}

@View
private struct LabelHost {
    let model: LabelModel

    var body: some View {
        AnchorLabel(name: model.name)
    }
}

@View
private struct AnchorLabel {
    let name: String

    var body: some View {
        RouterAnchor(to: AppRoute.user(id: 1)) { name }
        RouteReader(AppRoute.self) { _ in
            p { name }
        } notFound: {
            p { "not found" }
        }
        QueryReader(SearchQuery.self) { _ in p { name } }
    }
}

private func html(_ dom: TestDOM) -> String {
    (dom.root.ref as! TestDOM.NodeRef).children.map(\.html).joined()
}

@Suite
struct RouterDOMTests {
    @Test
    func contentUpdatesWithItsParent() {
        let model = LabelModel()
        let dom = TestDOM()
        dom.mount { LabelHost(model: model).environment(#Key(\.router), Router.memory(url: "/")) }
        dom.runNextFrame()
        #expect(
            html(dom) == #"<a href="/users/1">Alice</a><p>Alice</p><p>Alice</p>"#
        )

        model.name = "Bob"
        dom.runNextFrame()
        #expect(html(dom) == #"<a href="/users/1">Bob</a><p>Bob</p><p>Bob</p>"#)
    }

    @Test
    func leavingNestedRouteReaderRemovesIt() {
        let router = Router.memory(url: "/docs/intro")
        let dom = TestDOM()
        dom.mount { DOMApp().environment(#Key(\.router), router) }
        dom.runNextFrame()
        #expect(html(dom) == #"<p>docs intro</p><a href="/docs">Docs home</a>"#)

        router.push(AppRoute.home)
        dom.runNextFrame()
        #expect(html(dom) == "<h1>home</h1>")
    }

    @Test
    func captureChangeUpdatesInPlace() {
        let router = Router.memory(url: "/users/1")
        let dom = TestDOM()
        dom.mount { DOMApp().environment(#Key(\.router), router) }
        dom.runNextFrame()
        let node = (dom.root.ref as! TestDOM.NodeRef).children[0]

        router.push(AppRoute.user(id: 2))
        dom.runNextFrame()
        #expect(html(dom) == "<p>user 2</p>")
        #expect((dom.root.ref as! TestDOM.NodeRef).children[0] === node)
    }
}

#endif
