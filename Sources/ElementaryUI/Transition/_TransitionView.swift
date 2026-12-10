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
        _TransitionView(transition: AnyTransition(transition), wrapped: self)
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

struct _TransitionView<V: MarkupContent & _Mountable> {
    typealias Body = Never
    typealias Tag = V.Tag
    var transition: AnyTransition
    var wrapped: V

    typealias _MountedNode = _TransitionNode<V>

    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        .init(view: view, context: context, ctx: &ctx)
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        node.patch(view, tx: &tx)
    }
}

extension _TransitionView: _Mountable {}
extension _TransitionView: MarkupContent {}
extension _TransitionView: HTML, View where V: View {}
extension _TransitionView: SVGContent, SVGView where V: SVGView {}

// transitions render in their identity phase, which is the content itself
extension _TransitionView: _ServerTransparentContent {
    var _serverContent: V { wrapped }
}
