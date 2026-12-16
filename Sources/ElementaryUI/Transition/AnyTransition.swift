/// A type-erased transition.
///
/// Use `AnyTransition` to choose between transitions of different types:
///
/// ```swift
/// .transition(isForward ? AnyTransition(.push(from: .trailing)) : AnyTransition(.opacity))
/// ```
///
/// A mounted view keeps a transition of another type until it is removed;
/// views inserted later use the new one.
public struct AnyTransition: Transition {
    // Small transitions fit inline in the existential and don't allocate.
    fileprivate let value: Any
    fileprivate let witness: _AnyTransitionWitness.Type

    /// Erases the concrete type of a transition.
    public init<T: Transition>(_ transition: T) {
        if let erased = transition as? AnyTransition {
            self = erased
        } else {
            self.value = transition
            self.witness = _AnyTransitionWitnessFor<T>.self
        }
    }

    @available(*, deprecated, message: "Use AnyTransition(transition).animation(animation)")
    public init<T: Transition>(_ transition: T, animation: Animation? = nil) {
        self = animation.map { AnyTransition(transition).animation($0) } ?? AnyTransition(transition)
    }

    /// Returns this transition animated with `animation`, regardless of the
    /// animation of the transaction that inserts or removes the view.
    public func animation(_ animation: Animation?) -> AnyTransition {
        AnyTransition(FilteredTransition(base: self, animation: animation))
    }

    public func body(content: Content, phase: TransitionPhase) -> some View {
        _AnyTransitionBody(transition: self, phase: phase, content: content.content)
    }

    @available(*, deprecated, renamed: "opacity")
    public static var fade: AnyTransition { AnyTransition(OpacityTransition()) }

    @available(*, deprecated, message: "Always nil: a transition's animation is now part of the transition")
    public var animation: Animation? { nil }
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

struct _AnyTransitionBody: View {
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

extension _AnyTransitionBody: _ServerTransparentContent {
    var _serverContent: PlaceholderContentView<Never> { .init(content: content) }
}
