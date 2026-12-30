@testable @_spi(Benchmarking) import ElementaryUI

private extension DOM.Event {
    //init(_ event: TestDOM) { self.init(ref: event) }
}

private extension DOM.EventSink {
    init(_ sink: TestDOM.EventSink) { self.init(ref: sink) }
    var value: TestDOM.EventSink { ref as! TestDOM.EventSink }
}

private extension DOM.Node {
    init(_ node: TestDOM.NodeRef) { self.init(ref: node) }
    var value: TestDOM.NodeRef { ref as! TestDOM.NodeRef }
}

final class TestDOM: DOM.Interactor {
    enum Op: Equatable, CustomStringConvertible {
        case createElement(String)
        case createElementNS(namespaceURI: String, element: String)
        case createText(String)
        case setAttr(node: String, name: String, value: String?)
        case removeAttr(node: String, name: String)
        case setStyle(node: String, name: String, value: String)
        case removeStyle(node: String, name: String)
        case addListener(node: String, event: String)
        case removeListener(node: String, event: String)
        case patchText(node: String, to: String)
        case setChildren(parent: String, children: [String])
        case addChild(parent: String, child: String, before: String? = nil)
        case removeChild(parent: String, child: String)

        var description: String {
            switch self {
            case let .createElement(tag):
                "create <\(tag)>"
            case let .createElementNS(namespaceURI, element):
                "create <\(element)> in \(namespaceURI)"
            case let .createText(text):
                "create '\(text)'"
            case let .setAttr(node, name, value):
                "setAttr \(node) \(name)=\(value ?? "nil")"
            case let .removeAttr(node, name):
                "removeAttr \(node) \(name)"
            case let .setStyle(node, name, value):
                "setStyle \(node) \(name)=\(value)"
            case let .removeStyle(node, name):
                "removeStyle \(node) \(name)"
            case let .addListener(node, event):
                "addListener \(node) \(event)"
            case let .removeListener(node, event):
                "removeListener \(node) \(event)"
            case let .patchText(node, to):
                "patchText \(node) -> \(to)"
            case let .setChildren(parent, children):
                "setChildren \(parent) = [\(children.joined(separator: ", "))]"
            case let .addChild(parent, child, before):
                if let before {
                    "addChild \(parent) + \(child) before \(before)"
                } else {
                    "addChild \(parent) + \(child)"
                }
            case let .removeChild(parent, child):
                "removeChild \(parent) - \(child)"
            }
        }
    }
    // Element-only storage separated from node, to keep text nodes lean
    final class ElementData {
        let tag: String
        var children: [NodeRef] = []
        var attributes: [String: String?] = [:]
        var inlineStyles: [String: String] = [:]
        var listeners: Set<String> = []
        var properties: [String: DOM.PropertyValue] = [:]
        var sink: EventSink?

        init(tag: String) {
            self.tag = tag
        }
    }

    final class NodeRef {
        enum Kind {
            case element(ElementData)
            case text(String)
        }

        var kind: Kind
        weak var parent: NodeRef?

        init(kind: Kind) {
            self.kind = kind
        }

        var tagName: String? {
            if case let .element(data) = kind { return data.tag }
            return nil
        }

        var isElement: Bool {
            switch kind {
            case .element: true;
            case .text: false
            }
        }

        var textValue: String? {
            if case let .text(text) = kind { return text }
            return nil
        }

        // Convenience read-only access for tests
        var children: [NodeRef] {
            switch kind {
            case let .element(data):
                return data.children
            case .text:
                return []
            }
        }
    }

    final class EventSink {
        enum Kind: Equatable {
            case action
            case event
        }

        enum Handler {
            case action(() -> Void)
            case event((DOM.Event) -> Void)
        }

        let handler: Handler
        init(_ handler: consuming Handler) { self.handler = handler }

        var kind: Kind {
            switch handler {
            case .action: .action
            case .event: .event
            }
        }
    }

    let root: DOM.Node
    private(set) var ops: [Op] = []
    private(set) var rafCallbacks: [(Double) -> Void] = []
    private(set) var timeoutCallbacks: [(() -> Void, Double)] = []
    private(set) var queueMicrotaskCallbacks: [() -> Void] = []
    private(set) var eventSinkKinds: [EventSink.Kind] = []
    private(set) var startedAnimationCount = 0
    private(set) var canceledAnimationCount = 0
    private var animationFinishCallbacks: [() -> Void] = []
    private var currentTime: Double = 0

    var boundingRectProvider: ((DOM.Node) -> DOM.Rect)?

    var hasWorkScheduled: Bool { !rafCallbacks.isEmpty }

    init() {
        self.root = DOM.Node(NodeRef(kind: .element(ElementData(tag: ""))))
    }

    func querySelector(_ selector: String) -> DOM.Node? {
        fatalError("Not implemented")
    }

    func makeEventSink(_ handler: @escaping () -> Void) -> DOM.EventSink {
        let sink = EventSink(.action(handler))
        eventSinkKinds.append(sink.kind)
        return .init(sink)
    }

    func makeEventSink(_ handler: @escaping (DOM.Event) -> Void) -> DOM.EventSink {
        let sink = EventSink(.event(handler))
        eventSinkKinds.append(sink.kind)
        return .init(sink)
    }

    func makePropertyAccessor(_ node: DOM.Node, name: String) -> DOM.PropertyAccessor {
        guard case let .element(data) = node.value.kind else { fatalError("not an element") }
        return DOM.PropertyAccessor(
            get: { data.properties[name] },
            set: { data.properties[name] = $0 }
        )
    }

    func makeStyleAccessor(_ node: DOM.Node, cssName: String) -> DOM.StyleAccessor {
        DOM.StyleAccessor(
            get: {
                guard case let .element(data) = node.value.kind else { return "" }
                return data.inlineStyles[cssName] ?? ""
            },
            set: { [self] value in
                guard case let .element(data) = node.value.kind else { return }
                data.inlineStyles[cssName] = value
                ops.append(.setStyle(node: label(node), name: cssName, value: value))
            }
        )
    }

    func makeComputedStyleAccessor(_ node: DOM.Node) -> DOM.ComputedStyleAccessor {
        DOM.ComputedStyleAccessor { cssName in
            guard case let .element(data) = node.value.kind else { return "" }
            return data.inlineStyles[cssName] ?? ""
        }
    }

    func makeFocusAccessor(_ node: DOM.Node, onEvent: @escaping (DOM.FocusEvent) -> Void) -> DOM.FocusAccessor {
        let id = ObjectIdentifier(node.value)
        focusHandlers[id] = onEvent
        if case let .element(data) = node.value.kind { data.listeners.formUnion(["focus", "blur"]) }
        return .init(
            focus: { [self] in
                guard activeElement !== node.value, isAttached(node.value), !isInert(node.value), !hasAttribute(node, name: "disabled")
                else { return }
                blurActiveElement()
                activeElement = node.value
                focusHandlers[id]?(.focus)
            },
            blur: { [self] in
                if activeElement === node.value { blurActiveElement() }
            },
            focusSink: makeEventSink {},
            blurSink: makeEventSink {}
        )
    }

    private(set) var activeElement: NodeRef?
    private var focusHandlers: [ObjectIdentifier: (DOM.FocusEvent) -> Void] = [:]

    var focusedID: String? {
        guard case let .element(data) = activeElement?.kind else { return nil }
        return data.attributes["id"] ?? nil
    }

    func focus(id: String) {
        func find(_ node: NodeRef) -> NodeRef? {
            if case let .element(data) = node.kind, data.attributes["id"] == .some(.some(id)) { return node }
            return node.children.lazy.compactMap(find).first
        }
        if let node = find(root.value) { focus(node) }
    }

    /// What a click on the element does.
    func focus(_ node: NodeRef) {
        guard activeElement !== node else { return }
        blurActiveElement()
        activeElement = node
        focusHandlers[ObjectIdentifier(node)]?(.focus)
    }

    private func blurActiveElement() {
        guard let node = activeElement else { return }
        activeElement = nil
        focusHandlers[ObjectIdentifier(node)]?(.blur)
    }

    private func isAttached(_ node: NodeRef) -> Bool {
        var current: NodeRef? = node
        while let next = current {
            if next === root.value { return true }
            current = next.parent
        }
        return false
    }

    private func isInert(_ node: NodeRef) -> Bool {
        var current: NodeRef? = node
        while let next = current {
            if case let .element(data) = next.kind, data.attributes["inert"] != nil { return true }
            current = next.parent
        }
        return false
    }

    private func blurIfFocused(within node: NodeRef) {
        var current = activeElement
        while let next = current {
            if next === node { return blurActiveElement() }
            current = next.parent
        }
    }

    func setStyleProperty(_ node: DOM.Node, name: String, value: String) {
        guard case let .element(data) = node.value.kind else { return }
        data.inlineStyles[name] = value
        ops.append(.setStyle(node: label(node), name: name, value: value))
    }

    func removeStyleProperty(_ node: DOM.Node, name: String) {
        guard case let .element(data) = node.value.kind else { return }
        data.inlineStyles.removeValue(forKey: name)
        ops.append(.removeStyle(node: label(node), name: name))
    }

    func createText(_ text: String) -> DOM.Node {
        ops.append(.createText(text))
        return DOM.Node(NodeRef(kind: .text(text)))
    }

    func createElement(_ element: String) -> DOM.Node {
        ops.append(.createElement(element))
        return DOM.Node(NodeRef(kind: .element(ElementData(tag: element))))
    }

    func createElementNS(namespaceURI: String, element: String) -> DOM.Node {
        ops.append(.createElementNS(namespaceURI: namespaceURI, element: element))
        return DOM.Node(NodeRef(kind: .element(ElementData(tag: element))))
    }

    func setAttribute(_ node: DOM.Node, name: String, value: String?) {
        guard case let .element(data) = node.value.kind else { return }
        data.attributes[name] = value
        ops.append(.setAttr(node: label(node), name: name, value: value))
    }

    func hasAttribute(_ node: DOM.Node, name: String) -> Bool {
        guard case let .element(data) = node.value.kind else { return false }
        return data.attributes[name] != nil
    }

    func removeAttribute(_ node: DOM.Node, name: String) {
        guard case let .element(data) = node.value.kind else { return }
        data.attributes.removeValue(forKey: name)
        ops.append(.removeAttr(node: label(node), name: name))
    }

    func animateElement(_ node: DOM.Node, _ effect: DOM.Animation.KeyframeEffect, onFinish: @escaping () -> Void) -> DOM.Animation {
        startedAnimationCount += 1
        animationFinishCallbacks.append(onFinish)

        return .init(
            _cancel: { [weak self] in
                self?.canceledAnimationCount += 1
            },
            _update: { effect in
                print("TESTDOM: update animation \(effect)")
            }
        )
    }

    /// Mock bounding rect storage for FLIP tests - can be set per node
    var mockBoundingRects: [ObjectIdentifier: DOM.Rect] = [:]

    func getBoundingClientRect(_ node: DOM.Node) -> DOM.Rect {
        if let boundingRectProvider {
            return boundingRectProvider(node)
        }
        let id = ObjectIdentifier(node.value)
        return mockBoundingRects[id] ?? DOM.Rect(x: 0, y: 0, width: 0, height: 0)
    }

    /// Helper to set mock bounding rect for a node (for testing)
    func setMockBoundingRect(_ node: DOM.Node, rect: DOM.Rect) {
        mockBoundingRects[ObjectIdentifier(node.value)] = rect
    }

    /// `<p>` sits at `inFlow` until pinned, then at its `left`/`top` offset by `containingBlock`.
    func usePinnedElementRects(inFlow: (x: Double, y: Double), containingBlock: (x: Double, y: Double)) {
        boundingRectProvider = { node in
            guard case let .element(data) = node.value.kind, data.tag == "p" else {
                return DOM.Rect(x: 0, y: 0, width: 100, height: 100)
            }
            guard data.inlineStyles["position"] == "absolute",
                let left = Double(data.inlineStyles["left"]?.dropLast(2) ?? ""),
                let top = Double(data.inlineStyles["top"]?.dropLast(2) ?? "")
            else {
                return DOM.Rect(x: inFlow.x, y: inFlow.y, width: 50, height: 10)
            }
            return DOM.Rect(x: left + containingBlock.x, y: top + containingBlock.y, width: 50, height: 10)
        }
    }

    func tag(of node: DOM.Node) -> String? {
        guard case let .element(data) = node.value.kind else { return nil }
        return data.tag
    }

    func useChildIndexBoundingRects() {
        boundingRectProvider = { node in
            guard
                let parent = node.value.parent,
                let index = parent.children.firstIndex(where: { $0 === node.value })
            else {
                return DOM.Rect(x: 0, y: 0, width: 10, height: 10)
            }
            return DOM.Rect(x: Double(index * 20), y: 0, width: 10, height: 10)
        }
    }

    func addEventListener(_ node: DOM.Node, event: String, sink: borrowing DOM.EventSink) {
        guard case let .element(data) = node.value.kind else { return }
        data.listeners.insert(event)
        data.sink = sink.value
        ops.append(.addListener(node: label(node), event: event))
    }

    func removeEventListener(_ node: DOM.Node, event: String, sink: borrowing DOM.EventSink) {
        guard case let .element(data) = node.value.kind else { return }
        data.listeners.remove(event)
        if event == "blur" { focusHandlers[ObjectIdentifier(node.value)] = nil }
        ops.append(.removeListener(node: label(node), event: event))
    }

    func patchText(_ node: DOM.Node, with text: String) {
        ops.append(.patchText(node: label(node), to: text))
        node.value.kind = .text(text)
    }

    func insertChild(_ child: DOM.Node, before sibling: DOM.Node?, in parent: DOM.Node) {
        // like the DOM, inserting an attached node moves it
        if let oldParent = child.value.parent, case let .element(data) = oldParent.kind {
            data.children.removeAll { $0 === child.value }
        }
        let index: Int
        if let sibling, let i = parent.value.children.firstIndex(where: { $0 === sibling.value }) {
            index = i
        } else {
            index = parent.value.children.endIndex
        }
        child.value.parent = parent.value
        if case let .element(data) = parent.value.kind {
            data.children.insert(child.value, at: index)
        }
        ops.append(.addChild(parent: label(parent), child: label(child), before: sibling.map(label)))
    }

    func appendChild(_ child: DOM.Node, to parent: DOM.Node) {
        insertChild(child, before: nil, in: parent)
    }

    func removeChild(_ child: DOM.Node, from parent: DOM.Node) {
        if case let .element(data) = parent.value.kind, let index = data.children.firstIndex(where: { $0 === child.value }) {
            blurIfFocused(within: child.value)
            child.value.parent = nil
            data.children.remove(at: index)
            ops.append(.removeChild(parent: label(parent), child: label(child)))
        }
    }

    func clearChildren(in parent: DOM.Node) {
        guard case let .element(data) = parent.value.kind else { return }
        for child in data.children {
            blurIfFocused(within: child)
            child.parent = nil
        }
        data.children.removeAll(keepingCapacity: false)
        ops.append(.setChildren(parent: label(parent), children: []))
    }

    private static let pinnedProperties = ["position", "left", "top", "width", "height", "margin-left", "margin-top", "box-sizing"]
    private var pinnedOriginals: [ObjectIdentifier: [String]] = [:]

    func getAbsolutePositionRect(_ node: DOM.Node) -> DOM.Rect? {
        let position = makeComputedStyleAccessor(node).get("position")
        guard position != "absolute" && position != "fixed" else { return nil }
        return getBoundingClientRect(node)
    }

    func pinAbsolutePosition(_ node: DOM.Node, to rect: DOM.Rect) {
        let id = ObjectIdentifier(node.value)
        if pinnedOriginals[id] == nil {
            pinnedOriginals[id] = Self.pinnedProperties.map { makeStyleAccessor(node, cssName: $0).get() }
        }
        let values = ["absolute", "\(rect.x)px", "\(rect.y)px", "\(rect.width)px", "\(rect.height)px", "0", "0", "border-box"]
        for (name, value) in zip(Self.pinnedProperties, values) {
            makeStyleAccessor(node, cssName: name).set(value)
        }
    }

    func unpinAbsolutePosition(_ node: DOM.Node) {
        guard let originals = pinnedOriginals.removeValue(forKey: ObjectIdentifier(node.value)) else { return }
        for (name, value) in zip(Self.pinnedProperties, originals) {
            makeStyleAccessor(node, cssName: name).set(value)
        }
    }

    func requestAnimationFrame(_ callback: @escaping (Double) -> Void) {
        rafCallbacks.append(callback)
    }

    func setTimeout(_ callback: @escaping () -> Void, _ timeout: Double) {
        timeoutCallbacks.append((callback, timeout))
    }

    func queueMicrotask(_ callback: @escaping () -> Void) {
        queueMicrotaskCallbacks.append(callback)
    }

    func getCurrentTime() -> Double { currentTime }

    func getScrollOffset() -> (x: Double, y: Double) {
        (x: 0, y: 0)
    }

    func flushMicrotasks() {
        while !queueMicrotaskCallbacks.isEmpty {
            queueMicrotaskCallbacks.removeFirst()()
        }
    }

    /// Advances the simulated clock and processes one animation frame.
    func advanceTime(by seconds: Double) {
        currentTime += seconds
        runNextFrame()
    }

    func runNextFrame() {
        runAllScheduledWork()
        if !rafCallbacks.isEmpty { rafCallbacks.removeFirst()(currentTime * 1000) }
        // like browsers, which do this as they render
        if let activeElement, isInert(activeElement) { blurActiveElement() }
        runAllScheduledWork()
    }

    /// Makes the running update look slow.
    func passTime(_ seconds: Double) {
        currentTime += seconds
    }

    func finishAnimations(after seconds: Double = 10) {
        currentTime += seconds
        let callbacks = animationFinishCallbacks
        animationFinishCallbacks.removeAll()
        for callback in callbacks {
            callback()
        }
    }

    private func runAllScheduledWork() {
        flushMicrotasks()

        var ti = 0
        while ti < timeoutCallbacks.count {
            let (callback, timeout) = timeoutCallbacks[ti]
            if timeout == 0 {
                callback()
                timeoutCallbacks.remove(at: ti)
            } else {
                ti += 1
            }
        }
    }

    func clearOps() {
        ops = []
    }

    private func label(_ node: DOM.Node) -> String {
        switch node.value.kind {
        case let .element(data):
            return "<\(data.tag)>"
        case let .text(text):
            return "\(text)"
        }
    }
}

extension TestDOM.NodeRef.Kind {
    var tagName: String? {
        if case let .element(data) = self { return data.tag }
        return nil
    }
}

extension TestDOM.NodeRef.Kind: Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case let (.text(a), .text(b)):
            return a == b
        case let (.element(la), .element(lb)):
            return la.tag == lb.tag
        default:
            return false
        }
    }
}

func mountOps(@ContentBuilder _ view: @escaping () -> some View) -> [TestDOM.Op] {
    let dom = TestDOM()
    dom.mount(view)
    dom.runNextFrame()
    return dom.ops
}

func patchOps(@ContentBuilder _ view: @escaping () -> some View, toggle: () -> Void) -> [TestDOM.Op] {
    let dom = TestDOM()
    dom.mount(view)
    dom.runNextFrame()
    dom.clearOps()
    print("---- PATCHING ----")
    toggle()
    dom.runNextFrame()
    return dom.ops
}

func trackMounting(@ContentBuilder _ view: @escaping () -> some View) -> [String] {
    let dom = TestDOM()
    let tracker = RenderTracker()
    dom.mount { view().environment(#Key(\.tracker), tracker) }
    dom.flushMicrotasks()
    return tracker.calls
}

func trackUpdating(@ContentBuilder _ view: @escaping () -> some View, toggle: () -> Void) -> [String] {
    let dom = TestDOM()
    let tracker = RenderTracker()
    dom.mount { view().environment(#Key(\.tracker), tracker) }
    dom.flushMicrotasks()
    tracker.reset()
    toggle()
    dom.runNextFrame()
    return tracker.calls
}

extension TestDOM {
    @discardableResult
    func mount(_ view: @escaping () -> some View) -> MountedApplication {
        let runtime = ApplicationRuntime(dom: self, domRoot: self.root, appView: DeferredResolutionView(root: view))
        return MountedApplication(unmount: runtime.unmount)
    }

    func inlineStyles(ofFirstChildElement tag: String? = nil) -> [String: String] {
        guard case let .element(rootData) = root.value.kind else { return [:] }

        let child = rootData.children.first {
            guard case let .element(data) = $0.kind else { return false }
            guard let tag else { return true }
            return data.tag == tag
        }

        guard let child, case let .element(data) = child.kind else { return [:] }
        return data.inlineStyles
    }

}

@View
private struct DeferredResolutionView<RootView: View> {
    let root: () -> RootView

    var body: some View {
        root()
    }
}
