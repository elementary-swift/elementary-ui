import BasicContainers
import SpanPreview

/// Collects what a mount produces into scratch frames, then hands it to its
/// owner: an element takes its children's layout nodes, a slot takes its
/// layout nodes and registrations, the root takes both.
///
/// An element's children pass their registrations on to the enclosing slot.
public struct _MountContext: ~Copyable, ~Escapable {
    private var layoutNodes: ScratchFrame<LayoutNode>
    private var registrations: ScratchFrame<SlotRegistration>

    /// Only a slot's top level may hold transition elements: a slot is what
    /// defers its removal while they play.
    private(set) var acceptsTransitions: Bool
    private(set) var isStatic: Bool = true

    let scheduler: Scheduler
    let dom: DOMInteractor
    let currentFrameTime: Double
    let transaction: Transaction

    @_lifetime(copy layoutNodes, copy registrations)
    init(
        layoutNodes: consuming ScratchFrame<LayoutNode>,
        registrations: consuming ScratchFrame<SlotRegistration>,
        acceptsTransitions: Bool = false,
        dom: DOMInteractor,
        scheduler: Scheduler,
        currentFrameTime: Double,
        transaction: Transaction
    ) {
        self.layoutNodes = layoutNodes
        self.registrations = registrations
        self.acceptsTransitions = acceptsTransitions
        self.dom = dom
        self.scheduler = scheduler
        self.currentFrameTime = currentFrameTime
        self.transaction = transaction
    }

    mutating func appendStaticElement(_ node: DOM.Node) {
        appendLayoutNode(.elementNode(node))
    }

    mutating func appendStaticText(_ node: DOM.Node) {
        appendLayoutNode(.textNode(node))
    }

    mutating func appendContainer(_ container: MountContainer) {
        appendLayoutNode(.container(container))
    }

    /// Registers unmount work with the enclosing slot. Register after mounting
    /// children so the slot unmounts children first.
    mutating func registerUnmount(_ entry: any Unmountable) {
        registrations.append(.unmountable(entry))
    }

    /// Makes `dependent` depend on `source` until the enclosing slot is dropped.
    mutating func addDependency(of dependent: DependencyNode, on source: DependencyNode) {
        registrations.addDependency(of: dependent, on: source)
    }

    /// Call before registering `dependent`, so its slot removes the dependencies first.
    mutating func withDynamicPropertyContext<R>(
        of dependent: DependencyNode,
        _ context: borrowing _ViewContext,
        _ body: (inout _DynamicPropertyContext) -> R
    ) -> R {
        var dynamicContext = _DynamicPropertyContext(
            environment: context.environment,
            dependent: dependent,
            registrations: registrations.nested()
        )
        let result = body(&dynamicContext)
        dynamicContext.finish()
        return result
    }

    /// Register after mounting its body.
    mutating func registerFunction(_ node: SchedulableNode) {
        registrations.append(.function(node))
    }

    /// Register after mounting its slots.
    mutating func registerContainer(_ container: MountContainer) {
        registrations.append(.container(container))
    }

    mutating func registerFocusTarget(_ target: any FocusTarget) {
        registrations.append(.focusTarget(target))
    }

    mutating func registerTransition(_ element: _TransitionElement) {
        precondition(acceptsTransitions)
        registrations.append(.transition(element))
    }

    // MARK: nested mounts

    /// Mounts an element's content into `domNode`, then the modifiers pending for the element.
    ///
    /// Registrations stay with the enclosing slot, which unmounts the content first.
    // inline(never): keeps layout mounting out of every element (code size)
    @inline(never)
    mutating func mountElement(
        _ domNode: DOM.Node,
        context: borrowing _ViewContext,
        makeNode: (borrowing _ViewContext, inout _MountContext) -> UniqueAny
    ) -> UniqueAny {
        let node = withNestedMount(acceptsTransitions: false) { ctx in
            let node =
                context.hasPendingModifiers
                ? makeNode(context.withoutPendingModifiers(), &ctx)
                : makeNode(context, &ctx)
            ctx.mountLayout(in: domNode, layoutModifier: context.layoutModifier, ownsAllChildren: true)
            return node
        }
        context.elementModifiers.mount(on: domNode, &self)
        return node
    }

    /// Mounts one structural slot and packages its node, layout nodes, and
    /// registrations.
    // inline(never): keeps slot mounting out of every mount site (code size)
    @inline(never)
    mutating func mountSlot(
        key: _ViewKey,
        newKeyIndex: Int,
        env: borrowing _ViewContext,
        makeNode: (Int, borrowing _ViewContext, inout _MountContext) -> UniqueAny
    ) -> MountContainer.Slot {
        withNestedMount(acceptsTransitions: true) { ctx in
            let node = makeNode(newKeyIndex, env, &ctx)
            let layoutNodes = ctx.takeSlotLayoutNodes()
            return MountContainer.Slot(
                key: key,
                node: node,
                layoutNodes: layoutNodes,
                registrations: ctx.takeSlotRegistrations()
            )
        }
    }

    /// Runs `body` with empty frames. It must take the layout nodes; registrations
    /// it leaves go to the enclosing mount.
    ///
    /// Reuses this context, as a nested one would retain everything it refers to.
    @inline(__always)
    private mutating func withNestedMount<R: ~Copyable>(
        acceptsTransitions: Bool,
        _ body: (inout _MountContext) -> R
    ) -> R {
        let outer = (self.acceptsTransitions, isStatic, layoutNodes.start, registrations.start)
        self.acceptsTransitions = acceptsTransitions
        isStatic = true
        layoutNodes.start = layoutNodes.end
        registrations.start = registrations.end

        let result = body(&self)

        assert(layoutNodes.isEmpty, "nested mount left layout nodes")
        (self.acceptsTransitions, isStatic, layoutNodes.start, registrations.start) = outer
        return result
    }

    // MARK: finishing

    /// Mounts the root's layout into `domNode` and hands over its registrations.
    mutating func mountRoot(in domNode: DOM.Node) -> SlotRegistrations {
        mountLayout(in: domNode, layoutModifier: nil, ownsAllChildren: false)
        return takeSlotRegistrations()
    }

    private mutating func mountLayout(
        in domNode: DOM.Node,
        layoutModifier: DOMLayoutModifier?,
        ownsAllChildren: Bool
    ) {
        if isStatic {
            let dom = dom
            layoutNodes.drain { nodes in
                for index in nodes.indices {
                    dom.appendChild(nodes[unchecked: index].staticDOMNode, to: domNode)
                }
            }
            return
        }

        let container = LayoutContainer(
            domNode: domNode,
            scheduler: scheduler,
            layoutNodes: layoutNodes.take(),
            layoutObserver: layoutModifier?.mount(on: domNode, &self),
            ownsAllChildren: ownsAllChildren
        )

        var commit = _CommitContext(
            dom: dom,
            scheduler: scheduler,
            currentFrameTime: currentFrameTime
        )

        container.commitInitialLayout(&commit)
    }

    private mutating func takeSlotRegistrations() -> SlotRegistrations {
        switch registrations.count {
        case 0: .none
        case 1: .one(registrations.popLast()!)
        default: .many(registrations.take())
        }
    }

    private mutating func takeSlotLayoutNodes() -> SlotLayoutNodes {
        guard layoutNodes.count == 1 else { return .many(layoutNodes.take()) }
        return .one(layoutNodes.popLast()!)
    }

    private mutating func appendLayoutNode(_ node: LayoutNode) {
        isStatic = isStatic && node.isStatic
        layoutNodes.append(node)
    }
}

private extension LayoutNode {
    var staticDOMNode: DOM.Node {
        switch self {
        case .elementNode(let node), .textNode(let node): node
        case .container: fatalError("dynamic container in static node list")
        }
    }
}
