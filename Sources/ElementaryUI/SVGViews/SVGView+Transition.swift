// Disfavored so that `<svg>`, which is both a View and an SVGView, keeps using View's.
extension SVGView {
    /// Associates a transition with the content, used when it is inserted or removed.
    ///
    /// Transitions that scale, rotate or move by a share of the size use the shape's own box,
    /// and leaving content lets clicks through to what is behind it.
    @_disfavoredOverload
    public func transition<T: Transition>(_ transition: T) -> some SVGView<Self.Tag> {
        DOMEffectView<SVGTransformBoxModifier, _>(
            value: (),
            wrapped: _TransitionView(transition: AnyTransition(transition), wrapped: self)
        )
    }
}
