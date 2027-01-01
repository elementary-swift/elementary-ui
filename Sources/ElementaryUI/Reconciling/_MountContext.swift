import BasicContainers
import SpanPreview

/// Collects what a mount produces into scratch buffers, then hands it to its
/// owner: an element takes its children's layout nodes, a slot takes its
/// layout nodes and registrations, the root takes both.
///
/// An element's children pass their registrations on to the enclosing slot.
public struct _MountContext: ~Copyable, ~Escapable {
    /// What differs between a mount and the mounts nested in it.
    private struct Scope {
        let acceptsTransitions: Bool
        /// Where this mount's elements start in the buffers; those before belong to the
        /// mounts around it.
        let firstLayoutNode: Int
        let firstRegistration: Int
        var isStatic = true

        /// A scope for what is collected from now on.
        init(acceptsTransitions: Bool, startingIn buffers: borrowing MountBuffers) {
            self.acceptsTransitions = acceptsTransitions
            firstLayoutNode = buffers.layoutNodes.count
            firstRegistration = buffers.registrations.count
        }
    }

    private var buffers: _MutableRef<MountBuffers>
    private var scope: Scope

    let scheduler: Scheduler
    let dom: DOMInteractor
    let currentFrameTime: Double
    let transaction: Transaction

    @_lifetime(&buffers)
    init(
        buffers: inout MountBuffers,
        dom: DOMInteractor,
        scheduler: Scheduler,
        currentFrameTime: Double,
        transaction: Transaction
    ) {
        self.scope = Scope(acceptsTransitions: false, startingIn: buffers)
        self.buffers = _MutableRef(&buffers)
        self.dom = dom
        self.scheduler = scheduler
        self.currentFrameTime = currentFrameTime
        self.transaction = transaction
    }

    /// Only a slot's top level may hold transition elements: a slot is what
    /// defers its removal while they play.
    var acceptsTransitions: Bool { scope.acceptsTransitions }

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
        register(.unmountable(entry))
    }

    /// Makes `dependent` depend on `source` until the enclosing slot is dropped.
    mutating func addDependency(of dependent: DependencyNode, on source: DependencyNode) {
        register(.dependency(dependent.addDependency(on: source)))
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
            registrations: &buffers.value.registrations
        )
        return body(&dynamicContext)
    }

    /// Register after mounting its body.
    mutating func registerFunction(_ node: SchedulableNode) {
        register(.function(node))
    }

    /// Register after mounting its slots.
    mutating func registerContainer(_ container: MountContainer) {
        register(.container(container))
    }

    mutating func registerFocusTarget(_ target: any FocusTarget) {
        register(.focusTarget(target))
    }

    mutating func registerTransition(_ element: _TransitionElement) {
        precondition(acceptsTransitions)
        register(.transition(element))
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

    /// Runs `body` as a nested mount, which has to take the layout nodes it collects.
    /// Registrations it does not take belong to this mount afterwards.
    ///
    /// Switches the scope of this context, as a second one would retain all it refers to.
    @inline(__always)
    private mutating func withNestedMount<R: ~Copyable>(
        acceptsTransitions: Bool,
        _ body: (inout _MountContext) -> R
    ) -> R {
        let enclosing = scope
        scope = Scope(acceptsTransitions: acceptsTransitions, startingIn: buffers.value)
        defer {
            assert(layoutNodeCount == 0, "nested mount left layout nodes")
            scope = enclosing
        }
        return body(&self)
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
        if scope.isStatic {
            let dom = dom
            buffers.value.layoutNodes.drain(from: scope.firstLayoutNode) { nodes in
                for index in nodes.indices {
                    dom.appendChild(nodes[unchecked: index].staticDOMNode, to: domNode)
                }
            }
            return
        }

        let container = LayoutContainer(
            domNode: domNode,
            scheduler: scheduler,
            layoutNodes: buffers.value.layoutNodes.take(from: scope.firstLayoutNode),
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
        switch buffers.value.registrations.count - scope.firstRegistration {
        case 0: .none
        case 1: .one(buffers.value.registrations.removeLast())
        default: .many(buffers.value.registrations.take(from: scope.firstRegistration))
        }
    }

    private mutating func takeSlotLayoutNodes() -> SlotLayoutNodes {
        layoutNodeCount == 1
            ? .one(buffers.value.layoutNodes.removeLast())
            : .many(buffers.value.layoutNodes.take(from: scope.firstLayoutNode))
    }

    // MARK: collecting

    private var layoutNodeCount: Int { buffers.value.layoutNodes.count - scope.firstLayoutNode }

    private mutating func appendLayoutNode(_ node: LayoutNode) {
        scope.isStatic = scope.isStatic && node.isStatic
        buffers.value.layoutNodes.append(node)
    }

    private mutating func register(_ registration: consuming SlotRegistration) {
        buffers.value.registrations.append(registration)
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
