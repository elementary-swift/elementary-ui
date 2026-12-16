import Reactivity
import Testing

@testable import ElementaryUI

@Suite
struct TransitionCompositionTests {
    @Test
    func asymmetricUsesInsertionToEnterAndRemovalToExit() {
        let state = TransitionTestState(visible: false)
        let insertion = PhaseLog()
        let removal = PhaseLog()
        let dom = TestDOM()
        dom.mount {
            Group {
                if state.visible {
                    p {}.transition(.asymmetric(insertion: LoggingTransition(log: insertion), removal: LoggingTransition(log: removal)))
                }
            }
        }
        dom.runNextFrame()

        withAnimation(.linear(duration: 1)) { state.visible = true }
        dom.runNextFrame()
        #expect(insertion.phases == [.willAppear, .identity])
        #expect(removal.phases == [.identity, .identity])

        insertion.phases = []
        removal.phases = []
        withAnimation(.linear(duration: 1)) { state.visible = false }
        dom.runNextFrame()
        #expect(insertion.phases == [.identity])
        #expect(removal.phases == [.didDisappear])
    }

    @Test
    func combinedPatchesBothParts() {
        let state = TransitionTestState(visible: false)
        let first = PhaseLog()
        let second = PhaseLog()
        let dom = TestDOM()
        dom.mount {
            Group {
                if state.visible {
                    p {}.transition(LoggingTransition(log: first).combined(with: LoggingTransition(log: second)))
                }
            }
        }
        dom.runNextFrame()

        withAnimation(.linear(duration: 1)) { state.visible = true }
        dom.runNextFrame()
        #expect(first.phases == [.willAppear, .identity])
        #expect(second.phases == [.willAppear, .identity])
    }

    @Test
    func removalWithoutAnimationIsImmediate() {
        let state = TransitionTestState()
        let dom = TestDOM()
        dom.mount { RemovableParagraph(state: state, transition: .opacity) }
        dom.runNextFrame()

        state.visible = false
        dom.runNextFrame()
        #expect(state.removed)
    }

    @Test
    func attachedAnimationRunsWithoutTransactionAnimation() {
        let state = TransitionTestState()
        let dom = TestDOM()
        dom.mount { RemovableParagraph(state: state, transition: AnyTransition(.opacity.animation(.linear(duration: 1)))) }
        dom.runNextFrame()

        state.visible = false
        dom.runNextFrame()
        #expect(!state.removed)

        dom.finishAnimations(after: 1.1)
        dom.runNextFrame()
        #expect(state.removed)
    }

    @Test
    func attachedAnimationTakesPrecedenceOverTransactionAnimation() {
        let state = TransitionTestState()
        let dom = TestDOM()
        dom.mount { RemovableParagraph(state: state, transition: AnyTransition(.opacity.animation(.linear(duration: 0.1)))) }
        dom.runNextFrame()

        withAnimation(.linear(duration: 10)) { state.visible = false }
        dom.runNextFrame()
        dom.finishAnimations(after: 0.2)
        dom.runNextFrame()
        #expect(state.removed)
    }

    @Test
    func attachedAnimationRespectsDisabledAnimation() {
        let state = TransitionTestState()
        let dom = TestDOM()
        dom.mount { RemovableParagraph(state: state, transition: AnyTransition(.opacity.animation(.linear(duration: 1)))) }
        dom.runNextFrame()

        var transaction = Transaction()
        transaction.disablesAnimation = true
        withTransaction(transaction) { state.visible = false }
        dom.runNextFrame()
        #expect(state.removed)
    }

    @Test
    func animationModifierRespectsDisabledAnimation() {
        let state = TransitionTestState()
        let dom = TestDOM()
        dom.mount {
            Group {
                if state.visible {
                    p {}
                        .onDisappear { state.removed = true }
                        .transition(.opacity)
                }
            }
            .animation(.linear(duration: 1), value: state.visible)
        }
        dom.runNextFrame()

        var transaction = Transaction()
        transaction.disablesAnimation = true
        withTransaction(transaction) { state.visible = false }
        dom.runNextFrame()
        #expect(state.removed)
    }

    @Test
    func transactionModifierAppliesToEveryUpdate() {
        let state = TransitionTestState()
        let dom = TestDOM()
        dom.mount {
            Group {
                if state.visible {
                    p {}
                        .onDisappear { state.removed = true }
                        .transition(.opacity)
                }
            }
            .transaction { $0.animation = .linear(duration: 1) }
        }
        dom.runNextFrame()

        state.visible = false
        dom.runNextFrame()
        #expect(!state.removed)

        dom.finishAnimations(after: 1.1)
        dom.runNextFrame()
        #expect(state.removed)
    }

    @Test
    func blurReplaceBlursWhileNotShown() {
        let state = TransitionTestState(visible: false)
        let dom = TestDOM()
        dom.mount {
            Group {
                if state.visible {
                    p {}.transition(.blurReplace)
                }
            }
        }
        dom.runNextFrame()

        dom.clearOps()
        withAnimation(.linear(duration: 1)) { state.visible = true }
        dom.runNextFrame()
        #expect(dom.ops.contains(.setStyle(node: "<p>", name: "filter", value: "blur(10.0px)")))
    }

    @Test
    func removalDoesNotWaitForUnrelatedAnimations() {
        let state = TransitionTestState()
        let dom = TestDOM()
        dom.mount {
            Group {
                RemovableParagraph(state: state, transition: AnyTransition(.opacity.animation(.linear(duration: 0.1))))
                span {}.opacity(state.dimmed ? 0.5 : 1)
            }
        }
        dom.runNextFrame()

        withAnimation(.linear(duration: 10)) {
            state.visible = false
            state.dimmed = true
        }
        dom.runNextFrame()
        dom.finishAnimations(after: 0.2)
        dom.runNextFrame()
        #expect(state.removed)
    }

    @Test(arguments: [false, true])
    func transactionCompletionWaitsForExit(untilRemoved: Bool) {
        let state = TransitionTestState()
        var isComplete = false
        let dom = TestDOM()
        dom.mount { RemovableParagraph(state: state, transition: .opacity) }
        dom.runNextFrame()

        withAnimation(.linear(duration: 1), completionCriteria: untilRemoved ? .removed : .logicallyComplete) {
            state.visible = false
        } completion: {
            isComplete = true
        }
        dom.runNextFrame()
        #expect(!isComplete)

        dom.finishAnimations(after: 1.1)
        dom.runNextFrame()
        #expect(isComplete)
        #expect(state.removed)
    }

    @Test
    func removalUsesLatestTransitionOfSameType() {
        let state = TransitionTestState()
        let mounted = PhaseLog()
        let latest = PhaseLog()
        let dom = TestDOM()
        dom.mount {
            Group {
                if state.visible {
                    p {}.transition(LoggingTransition(log: state.dimmed ? latest : mounted))
                }
            }
        }
        dom.runNextFrame()

        state.dimmed = true
        dom.runNextFrame()
        withAnimation(.linear(duration: 1)) { state.visible = false }
        dom.runNextFrame()

        #expect(!mounted.phases.contains(.didDisappear))
        #expect(latest.phases == [.didDisappear])
    }

    @Test
    func erasedPartOfAnotherTypeKeepsMountedTransition() {
        let state = TransitionTestState()
        let dom = TestDOM()
        dom.mount {
            RemovableParagraph(
                state: state,
                transition: AnyTransition.opacity.combined(with: state.dimmed ? .scale : .opacity)
            )
        }
        dom.runNextFrame()

        state.dimmed = true
        dom.runNextFrame()
        withAnimation(.linear(duration: 1)) { state.visible = false }
        dom.runNextFrame()
        dom.finishAnimations(after: 1.1)
        dom.runNextFrame()
        #expect(state.removed)
    }

    @Test
    func moveTranslatesByOwnSize() {
        let state = TransitionTestState(visible: false)
        let dom = TestDOM()
        dom.mount {
            Group {
                if state.visible {
                    p {}.transition(.move(edge: .leading))
                }
            }
        }
        dom.runNextFrame()

        dom.clearOps()
        withAnimation(.linear(duration: 1)) { state.visible = true }
        dom.runNextFrame()
        #expect(dom.ops.contains(.setStyle(node: "<p>", name: "transform", value: "translate(-100.0%, 0.0%)")))
    }
}

@Reactive
private final class TransitionTestState {
    var visible: Bool
    var dimmed = false
    var removed = false

    init(visible: Bool = true) {
        self.visible = visible
    }
}

private final class PhaseLog {
    var phases: [TransitionPhase] = []
}

private struct LoggingTransition: Transition {
    let log: PhaseLog

    func body(content: Content, phase: TransitionPhase) -> some View {
        log.phases.append(phase)
        return content.opacity(phase.isIdentity ? 1 : 0)
    }
}

@View
private struct RemovableParagraph {
    var state: TransitionTestState
    var transition: AnyTransition

    var body: some View {
        if state.visible {
            p {}
                .onDisappear { state.removed = true }
                .transition(transition)
        }
    }
}
