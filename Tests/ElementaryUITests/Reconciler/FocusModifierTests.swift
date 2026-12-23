import Reactivity
import Testing

@testable import ElementaryUI

@Suite
struct FocusModifierTests {
    private let model = FocusModel()
    private let dom = TestDOM()

    private func mount(_ view: some View) {
        dom.mount { view }
        dom.runNextFrame()
    }

    @Test
    func focusesElementInsertedByTheSameUpdate() {
        mount(InsertedElement(model: model))

        model.focus(1)
        model.isShown = true
        dom.runNextFrame()

        #expect(dom.focusedID == "input")
        #expect(model.renderedFocus == 1)
    }

    @Test
    func replacingTheFocusedElementClearsFocus() {
        mount(SwappedElements(model: model, transition: AnyTransition(.identity)))
        model.focus(1)
        #expect(dom.focusedID == "a")
        dom.runNextFrame()

        model.isShown = true
        dom.runNextFrame()

        #expect(dom.focusedID == nil)
        #expect(model.renderedFocus == nil)
    }

    @Test
    func requestGoesToReplacementOfTheFocusedElement() {
        mount(SwappedElements(model: model, transition: AnyTransition(.identity)))
        model.focus(1)

        model.focus(1)
        model.isShown = true
        dom.runNextFrame()

        #expect(dom.focusedID == "b")
        #expect(model.renderedFocus == 1)
    }

    @Test
    func leavingElementGivesUpFocusBeforeItsTransitionEnds() {
        mount(SwappedElements(model: model, transition: AnyTransition(.opacity)))
        model.focus(1)
        dom.runNextFrame()

        withAnimation(.linear(duration: 1)) { model.isShown = true }
        dom.runNextFrame()
        #expect(dom.focusedID == nil)
        #expect(model.focused() == nil)

        model.focus(1)
        #expect(dom.focusedID == "b")
        dom.runNextFrame()

        withAnimation(.linear(duration: 1)) { model.isShown = false }
        dom.runNextFrame()
        #expect(dom.focusedID == nil)

        model.focus(1)
        #expect(dom.focusedID == "a")
        #expect(model.focused() == 1)
    }

    @Test
    func requestGoesToReplacementWhileTheFocusedElementLeaves() {
        mount(SwappedElements(model: model, transition: AnyTransition(.opacity)))
        model.focus(1)

        model.focus(1)
        withAnimation(.linear(duration: 1)) { model.isShown = true }
        dom.runNextFrame()
        #expect(dom.focusedID == "b")

        model.focus(1)
        withAnimation(.linear(duration: 1)) { model.isShown = false }
        dom.runNextFrame()
        #expect(dom.focusedID == "a")
        #expect(model.renderedFocus == 1)
    }

    @Test
    func followsChangedValue() {
        mount(ChangingValueElement(model: model))
        model.focus(1)

        model.id = 2
        dom.runNextFrame()
        #expect(dom.focusedID == "input")
        #expect(model.renderedFocus == 2)

        model.focus(nil)
        #expect(dom.focusedID == nil)
        model.focus(2)
        #expect(dom.focusedID == "input")
        #expect(model.focused() == 2)
    }

    @Test
    func requestGoesToElementThatGetsItsValueInTheSameUpdate() {
        mount(ChangingValueElement(model: model))

        model.id = 2
        model.focus(2)
        dom.runNextFrame()

        #expect(dom.focusedID == "input")
        #expect(model.renderedFocus == 2)
    }

    @Test
    func effectsSeeThatTheFocusedElementIsGone() {
        model.isShown = true
        mount(FallbackElement(model: model))
        model.focus(1)

        model.isShown = false
        dom.runNextFrame()

        #expect(dom.focusedID == "fallback")
        #expect(model.renderedFocus == 0)
    }

    @Test
    func resetsWhenTheElementCannotTakeFocus() {
        model.isDisabled = true
        mount(InsertedElement(model: model))

        model.isShown = true
        model.focus(1)
        dom.runNextFrame()

        #expect(dom.focusedID == nil)
        #expect(model.focused() == nil)
    }

    @Test
    func focusesElementEnabledByTheSameUpdate() {
        model.isShown = true
        model.isDisabled = true
        mount(InsertedElement(model: model))

        model.focus(1)
        model.isDisabled = false
        dom.runNextFrame()

        #expect(dom.focusedID == "input")
        #expect(model.renderedFocus == 1)
    }

    @Test
    func requestWaitsForItsElement() {
        mount(InsertedElement(model: model))

        model.focus(1)
        dom.runNextFrame()
        #expect(model.focused() == nil)

        model.isShown = true
        dom.runNextFrame()
        #expect(dom.focusedID == "input")
        #expect(model.renderedFocus == 1)
    }

    @Test
    func clearingFocusCancelsWaitingRequest() {
        mount(InsertedElement(model: model))

        model.focus(1)
        model.focus(nil)
        model.isShown = true
        dom.runNextFrame()

        #expect(dom.focusedID == nil)
    }

    @Test
    func unmetRequestLeavesFocusWhereItIs() {
        mount(SwappedElements(model: model, transition: AnyTransition(.identity)))
        model.focus(1)

        model.focus(7)
        dom.runNextFrame()

        #expect(dom.focusedID == "a")
        #expect(model.focused() == 1)
    }

    @Test
    func slowUpdateFocusesWithTheNextOne() {
        mount(InsertedElement(model: model))
        model.onRender = { [dom] in dom.passTime(1) }

        model.isShown = true
        model.focus(1)
        dom.runNextFrame()

        #expect(dom.focusedID == "input")
        #expect(model.renderedFocus == 1)
    }

    @Test
    func requestWaitsWhileItsOnlyElementLeaves() {
        model.isShown = true
        mount(InsertedElement(model: model, transition: AnyTransition(.opacity)))

        withAnimation(.linear(duration: 1)) { model.isShown = false }
        dom.runNextFrame()
        model.focus(1)
        dom.runNextFrame()
        #expect(model.focused() == nil)

        model.isShown = true
        dom.runNextFrame()
        #expect(dom.focusedID == "input")
        #expect(model.renderedFocus == 1)
    }

    @Test
    func duplicatesKeepFocusWhereItIs() {
        mount(ListOfElements(model: model))
        model.ids = [1, 1]
        dom.runNextFrame()
        for id in ["0", "1"] {
            dom.focus(id: id)
            model.focus(1)
            dom.runNextFrame()
            #expect(dom.focusedID == id)
        }
    }

    @Test
    func elementsCanTradeValues() {
        model.ids = [1, 2]
        mount(ListOfElements(model: model))
        model.focus(1)
        dom.runNextFrame()

        model.ids = [2, 1]
        dom.runNextFrame()
        #expect(dom.focusedID == "0")
        #expect(model.renderedFocus == 2)

        model.focus(1)
        #expect(dom.focusedID == "1")
    }

    @Test
    func assigningTheFocusedValueWhileTradingFollowsTheValue() {
        model.ids = [1, 2]
        mount(ListOfElements(model: model))
        model.focus(1)
        dom.runNextFrame()

        model.focus(1)
        model.ids = [2, 1]
        dom.runNextFrame()
        #expect(dom.focusedID == "1")
        #expect(model.renderedFocus == 1)
    }

    // moving focus renders the animated change before `focus()` returns
    @Test
    func requestFollowsValueThatMovesDuringTheFocusCall() {
        model.ids = [1, 2]
        mount(ListOfElements(model: model))
        model.focus(1)
        dom.runNextFrame()

        withAnimation(.linear(duration: 1)) { model.ids = [2, 3] }
        model.focus(2)
        dom.runNextFrame()
        #expect(dom.focusedID == "0")
        #expect(model.renderedFocus == 2)
    }

    @Test
    func focusingAnotherElementCancelsWaitingRequest() {
        model.ids = [1]
        mount(ListOfElements(model: model))
        model.focus(2)
        dom.runNextFrame()
        dom.focus(id: "0")

        model.ids = [1, 2]
        dom.runNextFrame()
        #expect(dom.focusedID == "0")
        #expect(model.renderedFocus == 1)
    }

    @Test
    func removedElementsAreReleased() {
        model.ids = Array(1...50)
        mount(ListOfElements(model: model))
        #expect(model.binding.storage.registry.targets.count == 50)
        model.focus(7)
        dom.runNextFrame()
        model.ids = []
        dom.runNextFrame()
        #expect(model.binding.storage.registry.targets.isEmpty)
        #expect(model.binding.storage.registry.focused == nil)
        #expect(model.renderedFocus == nil)
    }
}

@Reactive
private final class FocusModel {
    var isShown = false
    var isDisabled = false
    var id = 1
    var ids: [Int] = []
    @ReactiveIgnored var binding: FocusState<Int?>.Binding!
    @ReactiveIgnored var renderedFocus: Int?
    @ReactiveIgnored var onRender: () -> Void = {}

    func focus(_ value: Int?) { binding.storage.tryFocus(value: value) }
    func focused() -> Int? { binding.storage.value }

    func render(_ focused: Int?, _ binding: FocusState<Int?>.Binding) -> String {
        self.binding = binding
        renderedFocus = focused
        onRender()
        return ""
    }
}

@View
private struct InsertedElement {
    var model: FocusModel
    var transition: AnyTransition = AnyTransition(.identity)
    @FocusState var focused: Int?

    var body: some View {
        p { model.render(focused, $focused) }
        if model.isShown {
            div {
                input(.id("input")).attributes(.disabled, when: model.isDisabled).focused($focused, equals: 1)
            }
            .transition(transition)
        }
    }
}

@View
private struct FallbackElement {
    var model: FocusModel
    @FocusState var focused: Int?

    var body: some View {
        p { model.render(focused, $focused) }
            .onChange(of: model.isShown) {
                if focused == nil { focused = 0 }
            }
        input(.id("fallback")).focused($focused, equals: 0)
        if model.isShown {
            input(.id("input")).focused($focused, equals: 1)
        }
    }
}

@View
private struct SwappedElements {
    var model: FocusModel
    var transition: AnyTransition
    @FocusState var focused: Int?

    var body: some View {
        p { model.render(focused, $focused) }
        if model.isShown {
            input(.id("b")).focused($focused, equals: 1).transition(transition)
        } else {
            input(.id("a")).focused($focused, equals: 1).transition(transition)
        }
    }
}

@View
private struct ChangingValueElement {
    var model: FocusModel
    @FocusState var focused: Int?

    var body: some View {
        p { model.render(focused, $focused) }
        input(.id("input")).focused($focused, equals: model.id)
    }
}

@View
private struct ListOfElements {
    var model: FocusModel
    @FocusState var focused: Int?

    var body: some View {
        p { model.render(focused, $focused) }
        ForEach(Array(model.ids.indices), key: \.description) { index in
            input(.id("\(index)")).focused($focused, equals: model.ids[index])
        }
    }
}
