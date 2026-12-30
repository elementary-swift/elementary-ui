import Reactivity
import Testing

@testable @_spi(Benchmarking) import ElementaryUI

/// Modifiers of a transitioned view belong to its content, whatever elements the transition body adds.
@Suite
struct TransitionModifierAttachmentTests {
    @Test
    func modifiersBeforeTransitionReachContent() {
        let dom = mounted {
            button {}.onClick {}.attributes(.id("x")).transition(Wrapped())
        }
        #expect(dom.element("div").listeners.isEmpty)
        #expect(dom.element("div").attributes.isEmpty)
        #expect(dom.element("button").listeners == ["click"])
        #expect(dom.element("button").attributes["id"] == "x")
    }

    @Test
    func modifiersAfterTransitionReachContent() {
        let dom = mounted {
            button {}.transition(Wrapped()).attributes(.id("x")).onClick {}
        }
        #expect(dom.element("div").listeners.isEmpty)
        #expect(dom.element("div").attributes.isEmpty)
        #expect(dom.element("button").listeners == ["click"])
        #expect(dom.element("button").attributes["id"] == "x")
    }

    @Test
    func bindingAndFocusReachContent() {
        let dom = mounted { FocusedInput() }
        #expect(dom.element("div").listeners.isEmpty)
        #expect(dom.element("div").properties.isEmpty)
        #expect(dom.element("input").listeners == ["input", "focus", "blur"])
        guard case .string("text") = dom.element("input").properties["value"] else {
            Issue.record("binding did not write its value to the input")
            return
        }
    }

    @Test
    func bodyModifiersStayOnTheElementTheyAreAppliedTo() {
        var clicks: [String] = []
        let dom = mounted {
            button(.id("own")) {}
                .attributes(.title("view"))
                .onClick { clicks.append("view") }
                .opacity(0.5)
                .rotationEffect(.degrees(1))
                .blur(radius: 1)
                .transition(Decorated { clicks.append($0) })
        }
        let wrapper = dom.element("div")
        let content = dom.element("button")

        #expect(wrapper.attributes == ["class": "wrapper"])
        #expect(content.attributes == ["id": "own", "title": "view"])

        #expect(wrapper.inlineStyles["opacity"] == "0.8")
        #expect(content.inlineStyles["opacity"] == "0.25")
        #expect(wrapper.inlineStyles["transform"] == "rotate(3.0deg)")
        #expect(content.inlineStyles["transform"] == "rotate(1.0deg) rotate(2.0deg)")
        #expect(wrapper.inlineStyles["filter"] == "blur(3.0px)")
        #expect(content.inlineStyles["filter"] == "blur(1.0px) blur(2.0px)")

        wrapper.click()
        #expect(clicks == ["wrapper"])
        clicks = []
        content.click()
        #expect(clicks == ["content", "view"])
    }

    @Test
    func stackingWithoutAddedElementsIsUnchanged() {
        let dom = mounted {
            p {}.opacity(0.5).rotationEffect(.degrees(1)).transition(Unwrapped())
        }
        #expect(dom.element("p").inlineStyles["opacity"] == "0.25")
        #expect(dom.element("p").inlineStyles["transform"] == "rotate(1.0deg) rotate(2.0deg)")
    }

    @Test
    func everyStackedHandlerRunsInnermostFirst() {
        var clicks: [Int] = []
        let dom = mounted {
            button {}
                .onClick { clicks.append(1) }
                .onClick { clicks.append(2) }
                .onClick { clicks.append(3) }
        }
        dom.element("button").click()
        #expect(clicks == [1, 2, 3])
    }

    @Test
    func updatesReachContentOnly() {
        let state = AttachmentState()
        let dom = mounted {
            p {}
                .attributes(.id(state.label))
                .opacity(state.opacity)
                .transition(Decorated { _ in })
        }
        dom.clearOps()

        state.label = "second"
        state.opacity = 0.2
        dom.runNextFrame()
        #expect(
            Set(dom.ops.map(\.description)) == ["setAttr <p> id=second", "setStyle <p> opacity=0.1"]
        )
    }

    @Test
    func combinedTransitionsPassModifiersThroughEveryBody() {
        let dom = mounted {
            p {}.attributes(.id("x")).opacity(0.5).transition(Decorated { _ in }.combined(with: Section()))
        }
        // the content of the first body is the body of the second
        #expect(dom.element("div").attributes == ["class": "wrapper"])
        #expect(dom.element("section").attributes.isEmpty)
        #expect(dom.element("section").inlineStyles["opacity"] == "0.5")
        #expect(dom.element("p").attributes == ["id": "x"])
        #expect(dom.element("p").inlineStyles["opacity"] == "0.5")
    }

    @Test
    func transitionInsideABodyKeepsItsOwnModifiers() {
        let dom = mounted {
            button {}.attributes(.id("outer")).opacity(0.5).transition(NestedTransition())
        }
        #expect(dom.element("div").attributes.isEmpty)
        #expect(dom.element("section").attributes.isEmpty)
        #expect(dom.element("span").attributes == ["id": "inner"])
        #expect(dom.element("span").inlineStyles["opacity"] == "0.8")
        #expect(dom.element("button").attributes == ["id": "outer"])
        #expect(dom.element("button").inlineStyles["opacity"] == "0.5")
    }

    @Test
    func contentDescendantsDoNotInheritModifiers() {
        let dom = mounted {
            button { span {} }.onClick {}.attributes(.id("x")).transition(Wrapped())
        }
        #expect(dom.element("span").listeners.isEmpty)
        #expect(dom.element("span").attributes.isEmpty)
    }

    @Test
    func duplicatedContentGetsModifiersOnEveryCopy() {
        let dom = mounted {
            button {}.onClick {}.attributes(.id("x")).opacity(0.5).transition(Twice())
        }
        let copies = dom.elements("button")
        #expect(copies.count == 2)
        for copy in copies {
            #expect(copy.listeners == ["click"])
            #expect(copy.attributes == ["id": "x"])
            #expect(copy.inlineStyles["opacity"] == "0.5")
        }
        #expect(dom.element("div").listeners.isEmpty)
    }

    @Test
    func bindingUpdatesWhileContentIsOmitted() {
        let state = AttachmentState()
        state.showsContent = false
        let dom = mounted {
            let label = state.label
            return input(.type(.text))
                .bindValue(Binding(get: { label }, set: { _ in }))
                .transition(Omitting(state: state))
        }
        #expect(dom.elements("input").isEmpty)

        state.label = "second"
        dom.runNextFrame()
        state.showsContent = true
        dom.runNextFrame()

        #expect(dom.element("input").listeners == ["input"])
        guard case .string("second") = dom.element("input").properties["value"] else {
            Issue.record("the input mounted without the latest value")
            return
        }
    }

    @Test
    func bindingFollowsContentThatMoves() {
        let state = AttachmentState()
        let dom = mounted { BoundInput(state: state).transition(Moving(state: state)) }
        #expect(dom.elements("section").isEmpty)

        state.showsContent = false
        dom.runNextFrame()
        #expect(dom.elements("section").count == 1)
        #expect(dom.elements("input").map(\.text) == ["first"])

        dom.element("input").type("typed")
        #expect(state.label == "typed")

        state.label = "third"
        dom.runNextFrame()
        #expect(dom.elements("input").map(\.text) == ["third"])
    }

    @Test
    func bindingKeepsEveryCopyInSync() {
        let state = AttachmentState()
        let dom = mounted { BoundInput(state: state).transition(Twice()) }
        #expect(dom.elements("input").map(\.text) == ["first", "first"])

        dom.elements("input")[0].type("typed")
        dom.runNextFrame()
        #expect(state.label == "typed")
        #expect(dom.elements("input").map(\.text) == ["typed", "typed"])

        dom.elements("input")[1].type("other")
        dom.runNextFrame()
        #expect(dom.elements("input").map(\.text) == ["other", "other"])
    }

    @Test
    func focusFollowsContentThatMoves() {
        let state = AttachmentState()
        let focus = FocusProbe()
        let dom = mounted { FocusableInput(focus: focus, transition: Moving(state: state)) }

        focus.binding!.tryFocus(value: true)
        #expect(focus.isFocused)
        dom.runNextFrame()

        // the focused element is removed, so nothing is focused until asked again
        state.showsContent = false
        dom.runNextFrame()
        #expect(!focus.isFocused)

        focus.binding!.tryFocus(value: true)
        #expect(focus.isFocused)
        #expect(dom.activeElement === dom.nodes("input").first)
        focus.binding!.tryFocus(value: false)
        #expect(!focus.isFocused)
    }

    @Test
    func focusTracksEveryCopy() {
        let focus = FocusProbe()
        let dom = mounted { FocusableInput(focus: focus, transition: Twice()) }

        for copy in dom.nodes("input") {
            dom.focus(copy)
            #expect(focus.isFocused)
            focus.binding!.tryFocus(value: false)
            #expect(!focus.isFocused)
        }
    }

    @Test
    func everyCopyFollowsAChangedFocusValue() {
        let state = AttachmentState()
        let focus = KeyedFocusProbe()
        let dom = mounted { KeyedInput(state: state, focus: focus) }

        state.label = "second"
        dom.runNextFrame()
        for copy in dom.nodes("input") {
            dom.focus(copy)
            #expect(focus.binding!.value == "second")
        }
    }

    @Test(arguments: [false, true])
    func containerLayoutAnimatesTheContentsChildren(afterTransition: Bool) {
        let state = AttachmentState()
        let dom = TestDOM()
        dom.mount {
            Group {
                if state.showsContent {
                    if afterTransition {
                        ul { ForEach(state.items, id: \.self) { item in li { item } } }
                            .transition(Wrapped())
                            .animateContainerLayout(animateContainerSize: false)
                    } else {
                        ul { ForEach(state.items, id: \.self) { item in li { item } } }
                            .animateContainerLayout(animateContainerSize: false)
                            .transition(Wrapped())
                    }
                }
            }
        }
        dom.runNextFrame()
        dom.useChildIndexBoundingRects()

        withAnimation(.linear(duration: 1)) { state.items.reverse() }
        dom.flushMicrotasks()
        #expect(dom.startedAnimationCount == 2)
    }

    @Test
    func containerLayoutAnimatesEveryCopyOfTheContent() {
        let state = AttachmentState()
        let dom = TestDOM()
        dom.mount {
            Group {
                if true {
                    ul { ForEach(state.items, id: \.self) { item in li { item } } }
                        .animateContainerLayout(animateContainerSize: false)
                        .transition(Twice())
                }
            }
        }
        dom.runNextFrame()
        dom.useChildIndexBoundingRects()

        withAnimation(.linear(duration: 1)) { state.items.reverse() }
        dom.flushMicrotasks()
        #expect(dom.startedAnimationCount == 4)
    }

    private func mounted(@ContentBuilder _ content: @escaping () -> some View) -> TestDOM {
        let dom = TestDOM()
        // a transition needs a structural slot
        dom.mount { Group { if true { content() } } }
        dom.runNextFrame()
        return dom
    }
}

@Reactive
private final class AttachmentState {
    var label = "first"
    var opacity = 0.5
    var showsContent = true
    var items = ["A", "B"]
}

@View
private struct FocusedInput {
    @FocusState var isFocused: Bool

    var body: some View {
        if true {
            input(.type(.text))
                .bindValue(Binding(get: { "text" }, set: { _ in }))
                .focused($isFocused)
                .transition(Wrapped())
        }
    }
}

@View
private struct BoundInput {
    var state: AttachmentState

    var body: some View<HTMLTag.input> {
        let label = state.label
        input(.type(.text)).bindValue(Binding(get: { label }, set: { state.label = $0 }))
    }
}

private final class FocusProbe {
    var binding: FocusStateStorage<Bool>?
    var isFocused: Bool { binding!.value }

    func capture(_ binding: FocusState<Bool>.Binding) {
        self.binding = binding.storage
    }
}

private final class KeyedFocusProbe {
    var binding: FocusStateStorage<String?>?

    func capture(_ binding: FocusState<String?>.Binding) {
        self.binding = binding.storage
    }
}

@View
private struct KeyedInput {
    var state: AttachmentState
    var focus: KeyedFocusProbe
    @FocusState var focused: String?

    var body: some View {
        let _ = focus.capture($focused)
        let label = state.label
        if true {
            input(.type(.text)).focused($focused, equals: label).transition(Twice())
        }
    }
}

@View
private struct FocusableInput<T: Transition> {
    var focus: FocusProbe
    var transition: T
    @FocusState var isFocused: Bool

    var body: some View {
        let _ = focus.capture($isFocused)
        if true {
            input(.type(.text)).focused($isFocused).transition(transition)
        }
    }
}

private struct Moving: Transition {
    var state: AttachmentState

    func body(content: Content, phase: TransitionPhase) -> some View {
        MovingContent(content: content, state: state)
    }
}

@View
private struct MovingContent<Content: View> {
    var content: Content
    var state: AttachmentState

    var body: some View {
        if state.showsContent {
            div { content }
        } else {
            section { content }
        }
    }
}

private struct Wrapped: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        div { content }
    }
}

private struct Section: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        section { content }
    }
}

private struct Unwrapped: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.opacity(0.5).rotationEffect(.degrees(2))
    }
}

private struct Decorated: Transition {
    var onClick: (String) -> Void

    func body(content: Content, phase: TransitionPhase) -> some View {
        div {
            content
                .onClick { onClick("content") }
                .opacity(0.5)
                .rotationEffect(.degrees(2))
                .blur(radius: 2)
        }
        .onClick { onClick("wrapper") }
        .attributes(.class("wrapper"))
        .opacity(0.8)
        .rotationEffect(.degrees(3))
        .blur(radius: 3)
    }
}

private struct NestedTransition: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        div {
            if true {
                span {}.attributes(.id("inner")).opacity(0.8).transition(Section())
            }
            content
        }
    }
}

private struct Twice: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        div {
            content
            content
        }
    }
}

private struct Omitting: Transition {
    var state: AttachmentState

    func body(content: Content, phase: TransitionPhase) -> some View {
        div { OptionalContent(content: content, state: state) }
    }
}

@View
private struct OptionalContent<Content: View> {
    var content: Content
    var state: AttachmentState

    var body: some View {
        if state.showsContent { content }
    }
}

private extension TestDOM {
    func nodes(_ tag: String) -> [NodeRef] {
        func collect(_ node: NodeRef) -> [NodeRef] {
            (node.tagName == tag ? [node] : []) + node.children.flatMap(collect)
        }
        return collect(root.ref as! NodeRef)
    }

    func elements(_ tag: String) -> [ElementData] {
        nodes(tag).compactMap { node in
            guard case let .element(data) = node.kind else { return nil }
            return data
        }
    }

    func element(_ tag: String) -> ElementData {
        elements(tag).first ?? ElementData(tag: "missing \(tag)")
    }
}

private extension TestDOM.ElementData {
    var text: String? {
        guard case .string(let text) = properties["value"] else { return nil }
        return text
    }

    func type(_ text: String) {
        properties["value"] = .string(text)
        guard case .action(let action) = sink?.handler else { return }
        action()
    }

    func click() {
        guard case .action(let action) = sink?.handler else { return }
        action()
    }
}
