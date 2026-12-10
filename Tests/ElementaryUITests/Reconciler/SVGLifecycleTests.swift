import Reactivity
import Testing

@testable import ElementaryUI

@Suite(.serialized)
struct SVGLifecycleTests {
    @Test
    func runsLifecycleHooksOnSVGElements() {
        let state = SVGTestState()
        var events: [String] = []
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                if state.isVisible {
                    SVG.rect()
                        .onAppear { events.append("appear") }
                        .onDisappear { events.append("disappear") }
                }
            }
        }
        dom.runNextFrame()
        #expect(events == ["appear"])

        state.isVisible = false
        dom.runNextFrame()
        #expect(events == ["appear", "disappear"])
    }

    @Test
    func reportsChangesOnSVGElements() {
        let state = SVGTestState()
        var changes: [[Double]] = []
        var count = 0
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                SVG.rect()
                    .onChange(of: state.opacity) { old, new in changes.append([old, new]) }
                    .onChange(of: state.opacity, initial: true) { count += 1 }
            }
        }
        dom.runNextFrame()
        state.opacity = 0.5
        dom.runNextFrame()

        #expect(changes == [[1, 0.5]])
        #expect(count == 2)
    }

    @Test
    func runsTasksOnSVGElements() async {
        let dom = TestDOM()
        await withCheckedContinuation { continuation in
            dom.mount {
                SVG.svg {
                    SVG.rect().task { continuation.resume() }
                }
            }
            dom.runNextFrame()
        }
    }

    @Test
    func restartsTasksOnSVGElementsWhenTheIDChanges() async {
        let state = SVGTestState()
        let (ids, continuation) = AsyncStream.makeStream(of: Double.self)
        var iterator = ids.makeAsyncIterator()
        let dom = TestDOM()
        dom.mount {
            SVG.svg {
                let id = state.opacity
                SVG.rect().task(id: id) { continuation.yield(id) }
            }
        }
        dom.runNextFrame()
        #expect(await iterator.next() == 1)

        state.opacity = 0.5
        dom.runNextFrame()
        #expect(await iterator.next() == 0.5)
    }

    @Test
    func animatesSVGElementsWhenTheValueChanges() {
        #expect(animatedChanges(disablingAnimations: false) == [true])
    }

    @Test
    func leavesSVGElementsStillWhenAnimationsAreDisabled() {
        #expect(animatedChanges(disablingAnimations: true) == [false])
    }

    @Test
    func modifiersOnTheRootElementAreUnambiguous() {
        var appeared = false
        let dom = TestDOM()
        dom.mount {
            Group {
                SVG.svg {}
                    .animation(.default, value: 1)
                    .transaction { _ in }
                    .onChange(of: 1) {}
                    .task {}
                    .onAppear { appeared = true }
            }
        }
        dom.runNextFrame()

        #expect(appeared)
    }

    private func animatedChanges(disablingAnimations: Bool) -> [Bool] {
        var transactions: [Bool] = []
        let state = SVGTestState()
        _ = patchOps {
            SVG.svg {
                SVG.rect()
                    .opacity(state.opacity)
                    .transaction(value: state.opacity) { transactions.append($0.animation != nil) }
                    .animation(.linear(duration: 1), value: state.opacity)
                    .transaction { $0.disablesAnimation = disablingAnimations }
            }
        } toggle: {
            state.opacity = 0
        }
        return transactions
    }
}

@Reactive
private final class SVGTestState {
    var isVisible = true
    var opacity = 1.0
}
