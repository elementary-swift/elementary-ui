extension View {
    /// Associates a transition with the view, used when it is inserted or removed.
    ///
    /// ```swift
    /// if isVisible {
    ///     p { "Hello" }
    ///         .transition(.opacity.combined(with: .scale))
    /// }
    /// ```
    public func transition<T: Transition>(_ transition: T) -> some View<Tag> {
        contextModifier(TransitionContextModifier(transition: AnyTransition(transition)))
    }

    @available(
        *,
        deprecated,
        message: "Use .transition(transition.animation(animation))"
    )
    public func transition<T: Transition>(_ transition: T, animation: Animation? = nil) -> some View<Tag> {
        self.transition(AnyTransition(transition, animation: animation))
    }
}

/// Hands its transition to the nearest elements of its content, which play it when they
/// are inserted or removed.
struct TransitionContextModifier: ContextModifier {
    typealias MountedState = _TransitionState

    var transition: AnyTransition

    static func apply(
        _ modifier: consuming Self,
        to context: inout _ViewContext,
        ctx: inout _MountContext
    ) -> MountedState {
        // The indirection keeps transition removal out of transition-free builds.
        _PendingRemoval.install(_TransitionRemoval.self)
        _TransitionElement.install(_MountedTransitionElement.self)

        // Descendants retain this reference and read its latest value on each phase change.
        let transition = _TransitionState(modifier.transition)
        context.transition = transition
        return transition
    }

    static func update(
        _ modifier: consuming Self,
        state: inout MountedState,
        tx: inout _TransactionContext
    ) {
        state.value = modifier.transition
    }
}
