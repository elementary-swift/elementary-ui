/// Hands a ``DOMElementModifier`` to the nearest elements of its content.
struct _DOMEffectModifier<Effect: DOMElementModifier>: _ContextModifier {
    typealias _MountedState = Effect

    var value: Effect.Value

    static func _apply(
        _ modifier: consuming Self,
        to context: inout _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedState {
        let effect = Effect(value: modifier.value, upstream: context.modifiers, ctx: &ctx)

        context.modifiers[Effect.key] = effect
        return effect
    }

    static func _update(
        _ modifier: consuming Self,
        state: inout _MountedState,
        tx: inout _TransactionContext
    ) {
        state.updateValue(modifier.value, &tx)
    }
}

extension MarkupContent where Self: _Mountable {
    func effect<Effect: DOMElementModifier>(
        _: Effect.Type,
        _ value: Effect.Value
    ) -> _ContextModifiedContent<Self, _DOMEffectModifier<Effect>> {
        contextModifier(_DOMEffectModifier(value: value))
    }
}

#if !hasFeature(Embedded)
// NOTE: effects are dropped, only bindings render their initial value
// TODO: render style modifiers once element modifiers can wrap their element
extension _DOMEffectModifier {
    static func _render<Content: MarkupContent, Renderer: _HTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        let attributes = Effect.serverAttributes(for: modifier.value)
        _AttributedContent._render(
            _AttributedContent(content: content, attributes: attributes),
            into: &renderer,
            with: context
        )
    }

    static func _render<Content: MarkupContent, Renderer: _AsyncHTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        let attributes = Effect.serverAttributes(for: modifier.value)
        try await _AttributedContent._render(
            _AttributedContent(content: content, attributes: attributes),
            into: &renderer,
            with: context
        )
    }
}
#endif
