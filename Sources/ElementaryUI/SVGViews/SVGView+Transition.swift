// Disfavored so that `<svg>`, which is both a View and an SVGView, keeps using View's.
extension SVGView {
    /// Applies a type-erased transition to this content.
    @_disfavoredOverload
    public func transition(
        _ transition: AnyTransition
    ) -> some SVGView<Self.Tag> {
        DOMEffectView<SVGTransformBoxModifier, _>(value: (), wrapped: _TransitionView(transition: transition, wrapped: self))
    }

    /// Applies a transition to this content.
    ///
    /// The optional animation becomes the transition's default animation.
    @_disfavoredOverload
    public func transition<T: Transition>(
        _ transition: T,
        animation: Animation? = nil
    ) -> some SVGView<Self.Tag> {
        self.transition(
            AnyTransition(transition, animation: animation)
        )
    }
}
