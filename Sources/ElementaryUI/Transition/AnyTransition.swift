/// A type-erased transition.
///
/// Use `AnyTransition` when a transition needs to be stored or passed without
/// preserving its concrete type:
///
/// ```swift
/// let transition: AnyTransition = isForward ? .push(from: .trailing) : .push(from: .leading)
/// ```
public struct AnyTransition {
    // Small transitions fit inline in the existential and don't allocate.
    fileprivate let value: Any
    fileprivate let witness: _AnyTransitionWitness.Type

    /// Erases the concrete type of a transition.
    public init<T: Transition>(_ transition: T) {
        self.value = transition
        self.witness = _AnyTransitionWitnessFor<T>.self
    }

    @available(
        *,
        deprecated,
        message: "Use AnyTransition(transition).animation(animation), whose animation takes precedence over the transaction's"
    )
    public init<T: Transition>(_ transition: T, animation: Animation?) {
        self = animation.map { AnyTransition(transition.animation($0)) } ?? AnyTransition(transition)
    }

    /// Returns a transition that applies this transition and then `other`.
    public func combined(with other: AnyTransition) -> AnyTransition {
        AnyTransition(_ErasedTransition(self).combined(with: _ErasedTransition(other)))
    }

    /// Returns this transition animated with `animation`, regardless of the
    /// animation of the transaction that inserts or removes the view.
    public func animation(_ animation: Animation?) -> AnyTransition {
        AnyTransition(_ErasedTransition(self).animation(animation))
    }

    /// A transition that uses `insertion` when the view appears and `removal`
    /// when it disappears.
    public static func asymmetric(
        insertion: AnyTransition,
        removal: AnyTransition
    ) -> AnyTransition {
        AnyTransition(
            AsymmetricTransition(
                insertion: _ErasedTransition(insertion),
                removal: _ErasedTransition(removal)
            )
        )
    }
}

// Used through metatypes only: the metatype is the erased transition type.
private class _AnyTransitionWitness {
    class func makeBody(
        _ transition: Any,
        phase: TransitionPhase,
        content: PlaceholderContent,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> UniqueAny {
        fatalError("abstract")
    }

    class func patchBody(
        _ transition: Any,
        phase: TransitionPhase,
        content: PlaceholderContent,
        node: inout UniqueAny,
        tx: inout _TransactionContext
    ) {
        fatalError("abstract")
    }
}

private final class _AnyTransitionWitnessFor<T: Transition>: _AnyTransitionWitness {
    override class func makeBody(
        _ transition: Any,
        phase: TransitionPhase,
        content: PlaceholderContent,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> UniqueAny {
        UniqueAny(
            T.Body._makeNode(
                (transition as! T).body(content: .init(content: content), phase: phase),
                context: context,
                ctx: &ctx
            )
        )
    }

    override class func patchBody(
        _ transition: Any,
        phase: TransitionPhase,
        content: PlaceholderContent,
        node: inout UniqueAny,
        tx: inout _TransactionContext
    ) {
        T.Body._patchNode(
            (transition as! T).body(content: .init(content: content), phase: phase),
            node: &node[as: T.Body._MountedNode.self],
            tx: &tx
        )
    }
}

/// Only a replacement of the same type takes over: the mounted body cannot change type.
struct _AnyTransitionNode: ~Copyable {
    private var transition: AnyTransition
    private var body: UniqueAny

    init(
        _ transition: AnyTransition,
        phase: TransitionPhase,
        content: PlaceholderContent,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) {
        self.transition = transition
        self.body = transition.witness.makeBody(transition.value, phase: phase, content: content, context: context, ctx: &ctx)
    }

    mutating func patch(
        _ transition: AnyTransition,
        phase: TransitionPhase,
        content: PlaceholderContent,
        tx: inout _TransactionContext
    ) {
        if transition.witness == self.transition.witness {
            self.transition = transition
        }
        self.transition.witness.patchBody(self.transition.value, phase: phase, content: content, node: &body, tx: &tx)
    }
}

/// Lets type-erased transitions take part in composition.
struct _ErasedTransition: Transition {
    let transition: AnyTransition

    init(_ transition: AnyTransition) {
        self.transition = transition
    }

    func body(content: Content, phase: TransitionPhase) -> _ErasedTransitionBody {
        _ErasedTransitionBody(transition: transition, phase: phase, content: content.content)
    }
}

struct _ErasedTransitionBody: View {
    typealias _MountedNode = _AnyTransitionNode

    let transition: AnyTransition
    let phase: TransitionPhase
    let content: PlaceholderContent

    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        _AnyTransitionNode(view.transition, phase: view.phase, content: view.content, context: context, ctx: &ctx)
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        node.patch(view.transition, phase: view.phase, content: view.content, tx: &tx)
    }
}

extension _ErasedTransitionBody: _ServerTransparentContent {
    var _serverContent: PlaceholderContentView<Never> { .init(content: content) }
}
