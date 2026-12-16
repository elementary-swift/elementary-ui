extension Transition {
    /// Returns a transition that applies this transition and then `other`.
    ///
    /// ```swift
    /// .transition(.opacity.combined(with: .scale))
    /// ```
    public func combined<T: Transition>(with other: T) -> some Transition {
        CombiningTransition(first: self, second: other)
    }

    /// Returns this transition animated with `animation`, regardless of the
    /// animation of the transaction that inserts or removes the view.
    ///
    /// The transition animates even when the view is inserted or removed
    /// without animation. Pass `nil` to make it never animate.
    ///
    /// ```swift
    /// .transition(.opacity.animation(.easeInOut))
    /// ```
    public func animation(_ animation: Animation?) -> some Transition {
        FilteredTransition(base: self) { transaction in
            if !transaction.disablesAnimation {
                transaction.animation = animation
            }
        }
    }

    /// A transition that uses `insertion` when the view appears and `removal`
    /// when it disappears.
    ///
    /// ```swift
    /// .transition(.asymmetric(insertion: .scale, removal: .opacity))
    /// ```
    public static func asymmetric<Insertion, Removal>(
        insertion: Insertion,
        removal: Removal
    ) -> Self where Self == AsymmetricTransition<Insertion, Removal> {
        AsymmetricTransition(insertion: insertion, removal: removal)
    }
}

/// A transition that uses one transition for insertion and another for removal.
public struct AsymmetricTransition<Insertion: Transition, Removal: Transition>: Transition {
    public var insertion: Insertion
    public var removal: Removal

    public init(insertion: Insertion, removal: Removal) {
        self.insertion = insertion
        self.removal = removal
    }

    public func body(content: Content, phase: TransitionPhase) -> some View {
        _NestedTransitionBody(
            outer: insertion,
            outerPhase: phase == .didDisappear ? .identity : phase,
            inner: removal,
            innerPhase: phase == .willAppear ? .identity : phase,
            content: content.content
        )
    }
}

struct CombiningTransition<First: Transition, Second: Transition>: Transition {
    let first: First
    let second: Second

    func body(content: Content, phase: TransitionPhase) -> some View {
        _NestedTransitionBody(
            outer: first,
            outerPhase: phase,
            inner: second,
            innerPhase: phase,
            content: content.content
        )
    }
}

struct FilteredTransition<Base: Transition>: Transition {
    let base: Base
    let filter: (inout Transaction) -> Void

    func body(content: Content, phase: TransitionPhase) -> some View {
        _TransactionFilterView(
            filter: filter,
            wrapped: base.body(content: .init(content: content.content), phase: phase)
        )
    }
}

/// Mounts the body of `inner` as the content of the body of `outer`.
struct _NestedTransitionBody<Outer: Transition, Inner: Transition>: View {
    let outer: Outer
    let outerPhase: TransitionPhase
    let inner: Inner
    let innerPhase: TransitionPhase
    let content: PlaceholderContent

    struct _MountedNode: ~Copyable {
        // stable, so the outer body keeps mounting the same inner body
        let innerContent: PlaceholderContent
        var outerBody: Outer.Body._MountedNode
    }

    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        let innerContent = PlaceholderContent.make(view.innerBody)
        return _MountedNode(
            innerContent: innerContent,
            outerBody: Outer.Body._makeNode(view.outerBody(innerContent), context: context, ctx: &ctx)
        )
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        node.innerContent.update(view.innerBody, tx: &tx)
        Outer.Body._patchNode(view.outerBody(node.innerContent), node: &node.outerBody, tx: &tx)
    }

    private var innerBody: Inner.Body {
        inner.body(content: .init(content: content), phase: innerPhase)
    }

    private func outerBody(_ innerContent: PlaceholderContent) -> Outer.Body {
        outer.body(content: .init(content: innerContent), phase: outerPhase)
    }
}

extension _NestedTransitionBody: _ServerTransparentContent {
    var _serverContent: PlaceholderContentView<Never> { .init(content: content) }
}

struct _TransactionFilterView<Wrapped: View>: View {
    typealias Tag = Wrapped.Tag
    typealias _MountedNode = Wrapped._MountedNode

    let filter: (inout Transaction) -> Void
    let wrapped: Wrapped

    // nothing animates on mount, so the filter only matters for patches
    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        Wrapped._makeNode(view.wrapped, context: context, ctx: &ctx)
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        let wrapped = view.wrapped
        tx.withModifiedTransaction(view.filter) { tx in
            Wrapped._patchNode(wrapped, node: &node, tx: &tx)
        }
    }
}

extension _TransactionFilterView: _ServerTransparentContent {
    var _serverContent: Wrapped { wrapped }
}
