#if ExperimentalRouter

import ElementaryRouter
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
            case .docs: DocsSection()
            default: h1 { "other" }
            }
        } notFound: {
            h1 { "not found" }
        }
    }
}

@Suite
struct RouterDOMTests {
    @Test
    func leavingNestedRouteReaderRemovesIt() {
        let router = Router.memory(url: "/docs/intro")
        let dom = TestDOM()
        dom.mount { DOMApp().environment(#Key(\.router), router) }
        dom.runNextFrame()
        #expect((dom.root.ref as! TestDOM.NodeRef).children.map(\.html).joined() == #"<p>docs intro</p><a href="/docs">Docs home</a>"#)

        router.push(AppRoute.home)
        dom.runNextFrame()
        #expect((dom.root.ref as! TestDOM.NodeRef).children.map(\.html).joined() == "<h1>home</h1>")
    }

}

#endif
