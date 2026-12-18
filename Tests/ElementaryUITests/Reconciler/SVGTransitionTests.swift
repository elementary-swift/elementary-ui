import Reactivity
import Testing

@testable import ElementaryUI

@Suite(.serialized)
struct SVGTransitionTests {
    @Test
    func fadesSVGElementsIn() {
        let ops = opsOfEntering { SVG.rect().transition(.opacity) }

        #expect(ops.contains(.setStyle(node: "<rect>", name: "opacity", value: "0.0")))
    }

    @Test
    func playsComposedTransitionsWithTheirOwnAnimation() {
        let state = SVGVisibility(false)
        let ops = patchOps {
            SVG.svg {
                if state.isVisible {
                    SVG.rect().transition(.opacity.combined(with: .scale).animation(.linear(duration: 0.35)))
                }
            }
        } toggle: {
            state.isVisible = true
        }

        #expect(ops.contains(.setStyle(node: "<rect>", name: "opacity", value: "0.0")))
        #expect(ops.contains(.setStyle(node: "<rect>", name: "transform-box", value: "fill-box")))
    }

    @Test
    func keepsLeavingSVGElementsUntilTheAnimationEnds() {
        let state = SVGVisibility(true)
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                SVG.circle()
                if state.isVisible { SVG.rect().transition(.opacity) }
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
    func leavingSVGElementsLetClicksThrough() {
        let state = SVGVisibility(true)
        let ops = patchOps {
            SVG.svg {
                if state.isVisible {
                    SVG.circle()
                    SVG.rect().transition(.opacity)
                }
            }
        } toggle: {
            withAnimation(.linear(duration: 0.35)) { state.isVisible = false }
        }

        #expect(ops.contains(.setStyle(node: "<circle>", name: "pointer-events", value: "none")))
        #expect(ops.contains(.setStyle(node: "<rect>", name: "pointer-events", value: "none")))
    }

    @Test
    func reenteringSVGElementsTakeClicksAgain() {
        let state = SVGVisibility(true)
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                if state.isVisible { SVG.rect().transition(.opacity) }
            }
        }
        dom.runNextFrame()
        withAnimation(.linear(duration: 0.35)) { state.isVisible = false }
        dom.runNextFrame()
        dom.clearOps()

        withAnimation(.linear(duration: 0.35)) { state.isVisible = true }
        dom.runNextFrame()

        #expect(dom.ops.contains(.removeStyle(node: "<rect>", name: "pointer-events")))
        #expect(!dom.ops.contains(.removeChild(parent: "<svg>", child: "<rect>")))
    }

    @Test
    func removesSVGElementsAtOnceWithoutAnAnimation() {
        let state = SVGVisibility(true)
        let ops = patchOps {
            SVG.svg {
                SVG.circle()
                if state.isVisible { SVG.rect().transition(.opacity) }
            }
        } toggle: {
            state.isVisible = false
        }

        #expect(ops.contains(.removeChild(parent: "<svg>", child: "<rect>")))
    }

    @Test
    func pivotsScalingTransitionsOnTheShape() {
        let ops = opsOfEntering { SVG.rect().transition(.scale) }

        #expect(ops.filter { $0 == .setStyle(node: "<rect>", name: "transform-box", value: "fill-box") }.count == 1)
        #expect(ops.filter { $0 == .setStyle(node: "<rect>", name: "transform-origin", value: "50% 50%") }.count == 1)
    }

    @Test
    func leavesThePivotAloneWhenNothingTurnsOrScales() {
        let fade = opsOfEntering { SVG.rect().transition(.opacity) }
        let offset = opsOfEntering { SVG.rect().transition(.offset(x: 20)) }

        #expect(!fade.contains { $0.setsTransformBox })
        #expect(!offset.contains { $0.setsTransformBox })
    }

    @Test
    func movesByTheShapesOwnSize() {
        let move = opsOfEntering { SVG.rect().transition(.move(edge: .leading)) }
        let slide = opsOfEntering { SVG.rect().transition(.slide) }

        #expect(move.contains(.setStyle(node: "<rect>", name: "transform-box", value: "fill-box")))
        #expect(move.contains(.setStyle(node: "<rect>", name: "transform", value: "translate(-100.0%, 0.0%)")))
        #expect(slide.contains(.setStyle(node: "<rect>", name: "transform-box", value: "fill-box")))
    }

    @Test
    func pushesByTheShapesOwnSize() {
        let push = opsOfEntering { SVG.rect().transition(.push(from: .top)) }

        #expect(push.contains(.setStyle(node: "<rect>", name: "transform-box", value: "fill-box")))
        #expect(push.contains { $0.setsTransform(containing: "-100.0%") })
    }

    @Test
    func pivotsAnchoredScalingOnTheShape() {
        let ops = opsOfEntering { SVG.rect().transition(.scale(0.5, anchor: .topLeading)) }

        #expect(ops.contains(.setStyle(node: "<rect>", name: "transform-box", value: "fill-box")))
        #expect(ops.contains { $0.setsTransform(containing: "scale(0.5, 0.5)") })
    }

    @Test
    func entersAndLeavesAsymmetrically() {
        let state = SVGVisibility(false)
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                if state.isVisible {
                    SVG.rect().transition(.asymmetric(insertion: .opacity, removal: .scale))
                }
            }
        }
        dom.runNextFrame()
        withAnimation(.linear(duration: 0.35)) { state.isVisible = true }
        dom.runNextFrame()
        #expect(dom.ops.contains(.setStyle(node: "<rect>", name: "opacity", value: "0.0")))
        #expect(!dom.ops.contains { $0.setsTransform(containing: "scale(0.0") })
        dom.finishAnimations()
        dom.runNextFrame()
        dom.clearOps()

        withAnimation(.linear(duration: 0.35)) { state.isVisible = false }
        dom.runNextFrame()
        dom.finishAnimations()
        dom.runNextFrame()

        #expect(dom.ops.contains { $0.setsTransform(containing: "scale(0.0") })
        #expect(!dom.ops.contains(.setStyle(node: "<rect>", name: "opacity", value: "0.0")))
    }

    @Test
    func leavesThePivotOfHTMLElementsAlone() {
        let state = SVGVisibility(false)
        let ops = patchOps {
            div {
                if state.isVisible { p {}.transition(.scale) }
            }
        } toggle: {
            withAnimation(.linear(duration: 0.35)) { state.isVisible = true }
        }

        #expect(!ops.contains { $0.setsTransformBox })
    }

    private func opsOfEntering<Content: SVGView>(@ContentBuilder _ content: @escaping () -> Content) -> [TestDOM.Op] {
        let state = SVGVisibility(false)
        return patchOps {
            SVG.svg {
                if state.isVisible { content() }
            }
        } toggle: {
            withAnimation(.linear(duration: 0.35)) { state.isVisible = true }
        }
    }
}

private extension TestDOM.Op {
    var setsTransformBox: Bool {
        if case .setStyle(_, name: "transform-box", _) = self { true } else { false }
    }

    func setsTransform(containing part: String) -> Bool {
        if case .setStyle(_, name: "transform", let value) = self { value.contains(part) } else { false }
    }
}

@Reactive
private final class SVGVisibility {
    var isVisible: Bool

    init(_ isVisible: Bool) {
        self.isVisible = isVisible
    }
}
