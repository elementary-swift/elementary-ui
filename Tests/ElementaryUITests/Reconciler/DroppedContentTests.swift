import Reactivity
import Testing

@testable @_spi(Benchmarking) import ElementaryUI

@Reactive
private final class DropModel {
    var name: String? = "a"
    var isVisible = true
    var showsInner = true
    var tracks = false
    var label = "label 1"
    var detail = "detail 1"
}

private final class DropProbe: @unchecked Sendable {
    var renders: [String] = []
    var appeared = 0
    var disappeared = 0
    var tasksStarted = 0

    func record(_ value: String) -> String {
        renders.append(value)
        return value
    }
}

// MARK: - views

/// Compares equal to its previous value, which a probe property would prevent.
nonisolated(unsafe) private var quietRenders: [String] = []

private func quietRecord(_ value: String) -> String {
    quietRenders.append(value)
    return value
}

@View
private struct GuardingParent {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        if model.name != nil {
            NameChild(model: model, probe: probe)
        } else {
            p { "no name" }
        }
    }
}

@View
private struct NameChild {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        // stands in for `model.name!`, which relies on the parent's guard
        span { probe.record(model.name ?? "nil") }
    }
}

@View
private struct LifecycleParent {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        if model.name != nil {
            LifecycleChild(model: model, probe: probe)
        }
    }
}

@View
private struct LifecycleChild {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        if model.name == nil {
            p {}
                .onAppear { probe.appeared += 1 }
                .onDisappear { probe.disappeared += 1 }
                .task { probe.tasksStarted += 1 }
        } else {
            span { "named" }
        }
    }
}

@View
private struct FadingParent {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        if model.isVisible {
            div {
                LabelChild(model: model, probe: probe)
            }
            .transition(.opacity)
        }
    }
}

@View
private struct LabelChild {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        p { probe.record(model.label) }
        DetailGrandchild(model: model, probe: probe)
    }
}

@View
private struct DetailGrandchild {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        span { probe.record(model.detail) }
    }
}

@View
private struct LateTrackingParent {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        if model.isVisible {
            LateTrackingChild(model: model, probe: probe, tracks: model.tracks)
        }
    }
}

@View
private struct LateTrackingChild {
    let model: DropModel
    let probe: DropProbe
    let tracks: Bool

    var body: some View {
        // reads nothing reactive until `tracks` is set
        if tracks {
            p { probe.record(model.label) }
        } else {
            p { "static" }
        }
    }
}

@View
private struct NestedExitParent {
    let model: DropModel

    var body: some View {
        if model.isVisible {
            NestedExitChild(model: model)
            span { "sibling" }
        }
    }
}

@View
private struct NestedExitChild {
    let model: DropModel

    var body: some View {
        if model.showsInner {
            p { "inner" }.transition(.opacity)
        }
    }
}

private struct ProbeTransition: Transition {
    let model: DropModel
    let probe: DropProbe

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
        PhaseProbe(model: model, probe: probe, phase: phase)
    }
}

@View
private struct PhaseProbe {
    let model: DropModel
    let probe: DropProbe
    let phase: TransitionPhase

    var body: some View {
        span { probe.record("\(phase) \(model.label)") }
    }
}

@View
private struct ProbeTransitionParent {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        if model.isVisible {
            p { "content" }
                .transition(ProbeTransition(model: model, probe: probe).animation(.linear(duration: 1)))
        }
    }
}

private struct BlurTransition: Transition {
    let probe: DropProbe

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
        BlurProbe(probe: probe, amount: phase == .identity ? 0 : 1)
    }
}

@View
private struct BlurProbe: Animatable {
    let probe: DropProbe
    var amount: Double

    var animatableValue: Double {
        get { amount }
        set { amount = newValue }
    }

    var body: some View {
        span { probe.record("\(amount)") }
    }
}

@View
private struct BlurTransitionParent {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        if model.isVisible {
            p { "content" }
                .transition(BlurTransition(probe: probe).animation(.linear(duration: 1)))
        }
    }
}

/// Reads the model only while exiting.
private struct ExitProbeTransition: Transition {
    let model: DropModel
    let probe: DropProbe

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.opacity(phase == .identity ? 1 : 0)
        ExitProbe(model: model, probe: probe, isExiting: phase == .didDisappear)
    }
}

@View
private struct ExitProbe {
    let model: DropModel
    let probe: DropProbe
    let isExiting: Bool

    var body: some View {
        if isExiting {
            span { probe.record(model.label) }
        }
    }
}

@View
private struct ExitProbeParent {
    let model: DropModel
    let probe: DropProbe

    var body: some View {
        if model.isVisible {
            p { "content" }
                .transition(ExitProbeTransition(model: model, probe: probe).animation(.linear(duration: 1)))
        }
    }
}

@View
private struct NestedFadingParent {
    let model: DropModel

    var body: some View {
        if model.isVisible {
            div {
                if model.showsInner {
                    QuietDetail(model: model)
                }
            }
            .transition(.opacity)
        }
    }
}

@View
private struct QuietFadingParent {
    let model: DropModel

    var body: some View {
        if model.isVisible {
            div {
                QuietLabel(model: model)
            }
            .transition(.opacity)
        }
    }
}

@View
private struct QuietLabel {
    let model: DropModel

    var body: some View {
        p { quietRecord(model.label) }
        QuietDetail(model: model)
    }
}

@View
private struct QuietDetail {
    let model: DropModel

    var body: some View {
        span { quietRecord(model.detail) }
    }
}

@View
private struct InertFadingParent {
    let model: DropModel

    var body: some View {
        if model.isVisible {
            div(.custom(name: "inert", value: "")) {}
                .transition(.opacity)
        }
    }
}

// MARK: - tests

@Suite(.serialized)
struct DroppedContentTests {
    @Test
    func droppedChildDoesNotRunWithStateItsParentGuardsAgainst() {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        dom.mount { GuardingParent(model: model, probe: probe) }
        dom.runNextFrame()
        #expect(probe.renders == ["a"])

        model.name = nil
        dom.runNextFrame()

        #expect(probe.renders == ["a"])
        #expect(dom.rootElement.textContent == "no name")
    }

    @Test
    func droppedChildMountsNoGhostLifecycleEvents() async throws {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        dom.mount { LifecycleParent(model: model, probe: probe) }
        dom.runNextFrame()

        model.name = nil
        dom.runNextFrame()
        dom.runNextFrame()
        try await Task.sleep(for: .milliseconds(50))

        #expect(probe.appeared == 0)
        #expect(probe.disappeared == 0)
        #expect(probe.tasksStarted == 0)
        #expect(dom.rootElement.children.isEmpty)
    }

    @Test
    func leavingContentDoesNotRerenderDuringItsExitTransition() {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        dom.mount { FadingParent(model: model, probe: probe) }
        dom.runNextFrame()
        probe.renders.removeAll()

        withAnimation(.linear(duration: 1)) {
            model.isVisible = false
            model.label = "label 2"
        }
        dom.runNextFrame()

        model.detail = "detail 2"
        dom.advanceTime(by: 0.5)

        #expect(probe.renders.isEmpty)
        #expect(dom.rootElement.textContent == "label 1detail 1")

        dom.finishAnimations()
        dom.runNextFrame()
        #expect(dom.rootElement.children.isEmpty)
    }

    @Test
    func animatableTransitionBodyAnimatesTheExit() {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        dom.mount { BlurTransitionParent(model: model, probe: probe) }
        dom.runNextFrame()
        probe.renders.removeAll()

        model.isVisible = false
        dom.runNextFrame()
        dom.advanceTime(by: 0.5)

        #expect(probe.renders.contains("0.5"))
    }

    @Test
    func revivedLeavingContentIsUpToDate() {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        dom.mount { FadingParent(model: model, probe: probe) }
        dom.runNextFrame()

        withAnimation(.linear(duration: 1)) {
            model.isVisible = false
        }
        dom.runNextFrame()

        model.label = "label 2"
        model.detail = "detail 2"
        dom.advanceTime(by: 0.5)

        withAnimation(.linear(duration: 1)) {
            model.isVisible = true
        }
        dom.runNextFrame()
        #expect(dom.rootElement.textContent == "label 2detail 2")

        // revived content tracks again
        model.detail = "detail 3"
        dom.runNextFrame()
        #expect(dom.rootElement.textContent == "label 2detail 3")

        dom.finishAnimations()
        dom.runNextFrame()
        #expect(dom.rootElement.children.count == 1)
    }

    @Test
    func transitionBodyFunctionViewsFollowExitAndRevival() {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        dom.mount { ProbeTransitionParent(model: model, probe: probe) }
        dom.runNextFrame()
        probe.renders.removeAll()

        model.isVisible = false
        dom.runNextFrame()
        #expect(probe.renders == ["didDisappear label 1"])

        model.label = "label 2"
        dom.runNextFrame()
        #expect(probe.renders == ["didDisappear label 1"])

        model.isVisible = true
        dom.runNextFrame()
        #expect(probe.renders.last == "identity label 2")

        model.label = "label 3"
        dom.runNextFrame()
        #expect(probe.renders.last == "identity label 3")

        model.isVisible = false
        dom.runNextFrame()
        dom.finishAnimations()
        dom.runNextFrame()
        #expect(dom.rootElement.children.isEmpty)
    }

    @Test
    func droppedChildThatStartedTrackingLateDoesNotRerender() {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        dom.mount { LateTrackingParent(model: model, probe: probe) }
        dom.runNextFrame()

        model.tracks = true
        dom.runNextFrame()
        #expect(probe.renders == ["label 1"])

        model.label = "label 2"
        model.isVisible = false
        dom.runNextFrame()

        #expect(probe.renders == ["label 1"])
        #expect(dom.rootElement.children.isEmpty)
    }

    @Test
    func nestedContentOfLeavingContentRunsNoUpdatesUntilRevived() {
        let model = DropModel()
        let dom = TestDOM()
        dom.mount { NestedFadingParent(model: model) }
        dom.runNextFrame()
        quietRenders.removeAll()

        withAnimation(.linear(duration: 1)) {
            model.isVisible = false
        }
        dom.runNextFrame()
        model.detail = "detail 2"
        dom.advanceTime(by: 0.5)
        #expect(quietRenders.isEmpty)
        #expect(dom.rootElement.textContent == "detail 1")

        withAnimation(.linear(duration: 1)) {
            model.isVisible = true
        }
        dom.runNextFrame()
        #expect(quietRenders == ["detail 2"])
        #expect(dom.rootElement.textContent == "detail 2")

        model.detail = "detail 3"
        dom.runNextFrame()
        #expect(dom.rootElement.textContent == "detail 3")
    }

    @Test
    func revivalRerendersOnlyWhatChangedWhileLeaving() {
        let model = DropModel()
        let dom = TestDOM()
        dom.mount { QuietFadingParent(model: model) }
        dom.runNextFrame()
        quietRenders.removeAll()

        withAnimation(.linear(duration: 1)) {
            model.isVisible = false
        }
        dom.runNextFrame()
        model.detail = "detail 2"
        dom.runNextFrame()
        withAnimation(.linear(duration: 1)) {
            model.isVisible = true
        }
        dom.runNextFrame()

        #expect(quietRenders == ["detail 2"])
        #expect(dom.rootElement.textContent == "label 1detail 2")
    }

    @Test
    func nodeThatStartsTrackingAsTheExitStartsRunsNoUpdates() {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        dom.mount { ExitProbeParent(model: model, probe: probe) }
        dom.runNextFrame()

        model.isVisible = false
        dom.runNextFrame()
        #expect(probe.renders == ["label 1"])

        model.label = "label 2"
        dom.runNextFrame()
        #expect(probe.renders == ["label 1"])

        dom.finishAnimations()
        dom.runNextFrame()
        #expect(dom.rootElement.children.isEmpty)
    }

    @Test
    func unmountedAppRunsNoQueuedUpdates() {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        let app = dom.mount { FadingParent(model: model, probe: probe) }
        dom.runNextFrame()
        probe.renders.removeAll()

        withAnimation(.linear(duration: 1)) {
            model.isVisible = false
        }
        dom.runNextFrame()
        model.label = "label 2"
        app.unmount()
        model.detail = "detail 2"
        dom.runNextFrame()
        dom.finishAnimations()
        dom.runNextFrame()

        #expect(probe.renders.isEmpty)
    }

    @Test
    func parentRemovedWhileChildIsLeavingLeavesNoDOM() {
        let model = DropModel()
        let dom = TestDOM()
        dom.mount { NestedExitParent(model: model) }
        dom.runNextFrame()

        withAnimation(.linear(duration: 1)) {
            model.showsInner = false
        }
        dom.runNextFrame()
        model.isVisible = false
        dom.runNextFrame()

        dom.finishAnimations()
        dom.runNextFrame()
        #expect(dom.rootElement.children.isEmpty)
    }

    @Test
    func childDroppedTogetherWithItsParentExitsWithTheParent() {
        let model = DropModel()
        let dom = TestDOM()
        dom.mount { NestedExitParent(model: model) }
        dom.runNextFrame()

        withAnimation(.linear(duration: 1)) {
            model.showsInner = false
            model.isVisible = false
        }
        dom.runNextFrame()
        // the child's update doesn't run; it exits with its parent
        #expect(dom.rootElement.children.map(\.tagName) == ["p", "span"])

        dom.finishAnimations()
        dom.runNextFrame()
        #expect(dom.rootElement.children.isEmpty)
    }
    @Test
    func leavingContentIsInertUntilRevived() {
        let model = DropModel()
        let probe = DropProbe()
        let dom = TestDOM()
        dom.mount { FadingParent(model: model, probe: probe) }
        dom.runNextFrame()
        let div = dom.rootElement.children[0]
        #expect(!div.isInert)

        withAnimation(.linear(duration: 1)) {
            model.isVisible = false
        }
        dom.runNextFrame()
        #expect(div.isInert)

        withAnimation(.linear(duration: 1)) {
            model.isVisible = true
        }
        dom.runNextFrame()
        #expect(dom.rootElement.children.count == 1)
        #expect(!div.isInert)

        withAnimation(.linear(duration: 1)) {
            model.isVisible = false
        }
        dom.runNextFrame()
        #expect(div.isInert)
        dom.finishAnimations()
        dom.runNextFrame()
        #expect(dom.rootElement.children.isEmpty)
    }
    @Test
    func revivalKeepsInertTheContentSetItself() {
        let model = DropModel()
        let dom = TestDOM()
        dom.mount { InertFadingParent(model: model) }
        dom.runNextFrame()
        let div = dom.rootElement.children[0]

        withAnimation(.linear(duration: 1)) {
            model.isVisible = false
        }
        dom.runNextFrame()
        withAnimation(.linear(duration: 1)) {
            model.isVisible = true
        }
        dom.runNextFrame()

        #expect(div.isInert)
    }
}

private extension TestDOM {
    var rootElement: TestDOM.NodeRef { root.ref as! TestDOM.NodeRef }
}

private extension TestDOM.NodeRef {
    var textContent: String {
        textValue ?? children.map(\.textContent).joined()
    }

    var isInert: Bool {
        guard case let .element(data) = kind else { return false }
        return data.attributes["inert"] != nil
    }
}
