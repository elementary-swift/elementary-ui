extension View {
    /// Associates a transition with the view, used when it is inserted or removed.
    ///
    /// ```swift
    /// if isVisible {
    ///     p { "Hello" }
    ///         .transition(.opacity.combined(with: .scale))
    /// }
    /// ```
    public func transition<T: Transition>(_ transition: T) -> some View {
        modifier(_TransitionModifier<Tag>(transition: AnyTransition(transition)))
    }

    @available(
        *,
        deprecated,
        message: "Use .transition(transition.animation(animation))"
    )
    public func transition<T: Transition>(_ transition: T, animation: Animation? = nil) -> some View {
        self.transition(AnyTransition(transition, animation: animation))
    }
}

/// Hands its transition to the nearest elements of its content, which play it when they
/// are inserted or removed.
struct _TransitionModifier<Tag: HTMLTagDefinition>: ViewModifier {
    typealias _ResultTag = Tag
    typealias _MountedState = _TransitionState

    var transition: AnyTransition

    static func _makeNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _StatefulNode<_TransitionState, Content._MountedNode> {
        // The indirection keeps transition removal out of transition-free builds.
        _PendingRemoval.install(_TransitionRemoval.self)
        _TransitionElement.install(_MountedTransitionElement.self)

        // Descendants retain this reference and read its latest value on each phase change.
        let transition = _TransitionState(modifier.transition)
        var context = copy context
        context.transition = transition

        return .init(state: transition, child: Content._makeNode(content, context: context, ctx: &ctx))
    }

    static func _patchNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        node: inout _StatefulNode<_TransitionState, Content._MountedNode>,
        tx: inout _TransactionContext
    ) {
        node.state.value = modifier.transition
        Content._patchNode(content, node: &node.child, tx: &tx)
    }
}
