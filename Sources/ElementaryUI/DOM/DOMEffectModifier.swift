/// Hands a ``DOMElementModifier`` to the nearest elements of its content.
struct _DOMEffectModifier<Effect: DOMElementModifier, Tag: MarkupTagDefinition>: _MountableModifier {
    typealias _ResultTag = Tag
    typealias _MountedState = Effect

    var value: Effect.Value

    static func _makeNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _StatefulNode<Effect, Content._MountedNode> {
        let effect = Effect(value: modifier.value, upstream: context.modifiers, ctx: &ctx)

        var context = copy context
        context.modifiers[Effect.key] = effect

        return .init(state: effect, child: Content._makeNode(content, context: context, ctx: &ctx))
    }

    static func _patchNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        node: inout _StatefulNode<Effect, Content._MountedNode>,
        tx: inout _TransactionContext
    ) {
        node.state.updateValue(modifier.value, &tx)
        Content._patchNode(content, node: &node.child, tx: &tx)
    }
}

extension _DOMEffectModifier: ViewModifier where Tag: HTMLTagDefinition {}
extension _DOMEffectModifier: SVGViewModifier where Tag: SVGTagDefinition {}

extension MarkupContent where Self: _Mountable {
    func effect<Effect: DOMElementModifier>(
        _: Effect.Type,
        _ value: Effect.Value
    ) -> ModifiedContent<Self, _DOMEffectModifier<Effect, Tag>> {
        modifier(_DOMEffectModifier(value: value))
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
