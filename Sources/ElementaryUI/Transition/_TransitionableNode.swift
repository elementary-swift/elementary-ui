public struct _TransitionableNode<Node: ~Copyable>:
    ~Copyable
{
    // NOTE: this looks like it should be an enum, but that causes code size bloat
    // Spelled out, these have no implicit nil default: init assigns each once
    // instead of destroying a default first (code size, per specialization).
    private var node: Optional<Node>
    private var transitionedElement: Optional<_TransitionElement>

    init<Content: _Mountable>(
        _ value: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) where Content._MountedNode == Node {
        defer {
            assert(node != nil || transitionedElement != nil)
            assert(node == nil || transitionedElement == nil)
        }

        guard let transition = context.transition else {
            self.node = Content._makeNode(value, context: context, ctx: &ctx)
            self.transitionedElement = nil
            return
        }

        // An element consumes the transition modifier; it must never leak into
        // structural content mounted below that element.
        let nodeContext = context.withoutTransition()

        // Without a structural owner there is nothing that can defer removal.
        guard ctx.acceptsTransitions else {
            self.node = Content._makeNode(value, context: nodeContext, ctx: &ctx)
            self.transitionedElement = nil
            return
        }

        self.node = nil
        self.transitionedElement = _TransitionElement.make(
            transition: transition,
            context: nodeContext,
            ctx: &ctx,
            content: PlaceholderContent.make(value)
        )
    }

    mutating func update<Content: _Mountable>(
        _ value: consuming Content,
        _ tx: inout _TransactionContext
    ) where Content._MountedNode == Node {
        if node != nil {
            Content._patchNode(value, node: &node!, tx: &tx)
        } else if let transitionedElement {
            transitionedElement.content.update(value, tx: &tx)
        }
    }
}

/// The generic reconciler stores only this base class, keeping its transitioned
/// branches short and preventing specialization of the concrete implementation.
class _TransitionElement {
    let content: PlaceholderContent
    /// Set when the owning slot is dropped; scheduled patches skip it.
    final var isUnmounted = false

    init(content: PlaceholderContent) { self.content = content }

    private static var type: _TransitionElement.Type? = nil

    static func install(_ type: _TransitionElement.Type) {
        self.type = type
    }

    class func make(
        transition: _TransitionState,
        context: borrowing _ViewContext,
        ctx: inout _MountContext,
        content: PlaceholderContent
    ) -> _TransitionElement {
        guard let type else { preconditionFailure("No transition element type installed") }
        return type.make(transition: transition, context: context, ctx: &ctx, content: content)
    }

    func patchPhase(
        _ phase: TransitionPhase,
        tx: inout _TransactionContext
    ) {
        fatalError("abstract")
    }
}

/// Owns a mounted transition body and every placeholder where that body mounts
/// its underlying element. Custom transition bodies may omit or duplicate it.
final class _MountedTransitionElement: _TransitionElement {
    private let transition: _TransitionState
    private var body: _AnyTransitionNode
    private var phase: TransitionPhase

    override class func make(
        transition: _TransitionState,
        context: borrowing _ViewContext,
        ctx: inout _MountContext,
        content: PlaceholderContent
    ) -> _TransitionElement {
        _MountedTransitionElement(transition: transition, context: context, ctx: &ctx, content: content)
    }

    @inline(never)
    init(
        transition: _TransitionState,
        context: borrowing _ViewContext,
        ctx: inout _MountContext,
        content: PlaceholderContent
    ) {
        let phase: TransitionPhase = ctx.transaction.disablesAnimation ? .identity : .willAppear
        self.transition = transition
        self.phase = phase

        // The modifiers belong to the content, not to elements the body adds.
        content.pendingModifiers = context.pendingModifiers
        self.body = _AnyTransitionNode(
            transition.value,
            phase: phase,
            content: content,
            context: context.withoutPendingModifiers(),
            ctx: &ctx
        )
        super.init(content: content)
        ctx.registerTransition(self)

        guard phase == .willAppear else { return }
        // enter once the mount has committed, unless a removal got there first
        let transaction = ctx.transaction
        ctx.scheduler.scheduleUpdate { [self] tx in
            guard !isUnmounted, self.phase == .willAppear else { return }
            tx.withModifiedTransaction({ $0 = transaction }) { tx in
                patchPhase(.identity, tx: &tx)
            }
        }
    }

    override func patchPhase(
        _ phase: TransitionPhase,
        tx: inout _TransactionContext
    ) {
        self.phase = phase
        body.patch(transition.value, phase: phase, content: content, tx: &tx)
    }
}
