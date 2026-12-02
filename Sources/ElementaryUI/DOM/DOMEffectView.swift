// TODO: replace this with a ModifiedContent struct eventually
struct DOMEffectView<Effect: DOMElementModifier, Wrapped: MarkupContent & _Mountable> {
    typealias Body = Never
    typealias Tag = Wrapped.Tag
    var value: Effect.Value
    var wrapped: Wrapped

    typealias _MountedNode = _StatefulNode<Effect, Wrapped._MountedNode>

    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        let effect = Effect(value: view.value, upstream: context.modifiers, ctx: &ctx)

        var context = copy context
        context.modifiers[Effect.key] = effect

        return .init(state: effect, child: Wrapped._makeNode(view.wrapped, context: context, ctx: &ctx))
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        node.state.updateValue(view.value, &tx)
        Wrapped._patchNode(view.wrapped, node: &node.child, tx: &tx)
    }
}

// MarkupContent must be unconditional: HTML and SVGContent both inherit it, and a
// type conforms to a protocol only once.
extension DOMEffectView: _Mountable {}
extension DOMEffectView: MarkupContent {}
extension DOMEffectView: HTML, View where Wrapped: View {}
extension DOMEffectView: SVGContent, SVGView where Wrapped: SVGView {}

// NOTE: effects are dropped, only bindings render their initial value
// TODO: render style modifiers once element modifiers can wrap their element
extension DOMEffectView {
    static func _render<Renderer: _HTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        let attributes = Effect.serverAttributes(for: html.value)
        _AttributedContent._render(
            _AttributedContent(content: html.wrapped, attributes: attributes),
            into: &renderer,
            with: context
        )
    }

    #if !hasFeature(Embedded)
    static func _render<Renderer: _AsyncHTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        let attributes = Effect.serverAttributes(for: html.value)
        try await _AttributedContent._render(
            _AttributedContent(content: html.wrapped, attributes: attributes),
            into: &renderer,
            with: context
        )
    }
    #endif
}
