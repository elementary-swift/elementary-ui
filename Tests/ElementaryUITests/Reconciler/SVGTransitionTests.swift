import Reactivity
import Testing

@testable import ElementaryUI

@Suite(.serialized)
struct SVGTransitionTests {
    @Test
    func fadesSVGElementsIn() {
        let state = SVGVisibility(false)
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                if state.isVisible { SVG.rect().transition(.fade) }
            }
        }
        dom.runNextFrame()
        dom.clearOps()

        withAnimation(.linear(duration: 0.35)) { state.isVisible = true }
        dom.runNextFrame()

        #expect(dom.ops.contains(.setStyle(node: "<rect>", name: "opacity", value: "0.0")))
    }

    @Test
    func keepsLeavingSVGElementsUntilTheAnimationEnds() {
        let state = SVGVisibility(true)
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                SVG.circle()
                if state.isVisible { SVG.rect().transition(.fade) }
            }
        }
        dom.runNextFrame()
        dom.clearOps()

        withAnimation(.linear(duration: 0.35)) { state.isVisible = false }
        dom.runNextFrame()
        #expect(!dom.ops.contains(.removeChild(parent: "<svg>", child: "<rect>")))

        dom.finishAnimations()
        dom.runNextFrame()
        #expect(dom.ops.contains(.removeChild(parent: "<svg>", child: "<rect>")))
    }

    @Test
    func removesSVGElementsAtOnceWithoutAnAnimation() {
        let state = SVGVisibility(true)
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                SVG.circle()
                if state.isVisible { SVG.rect().transition(.fade) }
            }
        }
        dom.runNextFrame()
        dom.clearOps()

        state.isVisible = false
        dom.runNextFrame()

        #expect(dom.ops.contains(.removeChild(parent: "<svg>", child: "<rect>")))
    }

    @Test
    func pivotsScalingTransitionsOnTheShape() {
        let ops = opsOfEntering { SVG.rect().transition(ScaleTransition()) }

        #expect(ops.filter { $0 == .setStyle(node: "<rect>", name: "transform-box", value: "fill-box") }.count == 1)
        #expect(ops.filter { $0 == .setStyle(node: "<rect>", name: "transform-origin", value: "50% 50%") }.count == 1)
    }

    // A pivot would also move what the element's own transform attribute rotates.
    @Test
    func leavesThePivotAloneWhenNothingTurnsOrScales() {
        let fade = opsOfEntering { SVG.rect().transition(.fade) }
        let slide = opsOfEntering { SVG.rect().transition(SlideTransition()) }

        #expect(!fade.contains { $0.setsTransformBox })
        #expect(!slide.contains { $0.setsTransformBox })
    }

    @Test
    func leavesThePivotOfHTMLElementsAlone() {
        let state = SVGVisibility(false)
        let dom = TestDOM()
        dom.mount {
            div {
                if state.isVisible { p {}.transition(ScaleTransition()) }
            }
        }
        dom.runNextFrame()
        withAnimation(.linear(duration: 0.35)) { state.isVisible = true }
        dom.runNextFrame()

        #expect(!dom.ops.contains { $0.setsTransformBox })
    }

    private func opsOfEntering<Content: SVGView>(@ContentBuilder _ content: @escaping () -> Content) -> [TestDOM.Op] {
        let state = SVGVisibility(false)
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                if state.isVisible { content() }
            }
        }
        dom.runNextFrame()
        dom.clearOps()
        withAnimation(.linear(duration: 0.35)) { state.isVisible = true }
        dom.runNextFrame()
        return dom.ops
    }
}

private extension TestDOM.Op {
    var setsTransformBox: Bool {
        if case .setStyle(_, name: "transform-box", _) = self { true } else { false }
    }
}

private struct ScaleTransition: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.scaleEffect(phase.isIdentity ? 1 : 0.5)
    }
}

private struct SlideTransition: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.offset(x: phase.isIdentity ? 0 : 20)
    }
}

@Reactive
private final class SVGVisibility {
    var isVisible: Bool

    init(_ isVisible: Bool) {
        self.isVisible = isVisible
    }
}
