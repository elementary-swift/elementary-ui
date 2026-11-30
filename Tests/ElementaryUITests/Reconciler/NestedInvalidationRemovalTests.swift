import Reactivity
import Testing

@testable @_spi(Benchmarking) import ElementaryUI

@Reactive
private final class Switch {
    var value = 0
}

@View
private struct OuterSwitch {
    let model: Switch

    var body: some View {
        if model.value == 0 {
            InnerSwitch(model: model)
        } else {
            h1 { "outer \(model.value)" }
        }
    }
}

@View
private struct InnerSwitch {
    let model: Switch

    var body: some View {
        if model.value == 0 {
            p { "inner a" }
        } else {
            p { "inner b" }
        }
    }
}

@Suite
struct NestedInvalidationRemovalTests {
    @Test
    func removesChildThatIsInvalidatedTogetherWithItsParent() {
        let model = Switch()
        let dom = TestDOM()
        dom.mount { OuterSwitch(model: model) }
        dom.runNextFrame()

        model.value = 1
        dom.runNextFrame()

        let root = dom.root.ref as! TestDOM.NodeRef
        #expect(root.children.count == 1)
        #expect(root.children.first?.tagName == "h1")
    }
}
