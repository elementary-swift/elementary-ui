/// Hands a ``DOMElementModifier`` to the nearest elements of its content.
struct ElementContextModifier<Modifier: DOMElementModifier>: ContextModifier {
    typealias MountedState = Modifier

    var value: Modifier.Value

    static func apply(
        _ modifier: consuming Self,
        to context: inout _ViewContext,
        ctx: inout _MountContext
    ) -> MountedState {
        let elementModifier = Modifier(value: modifier.value, upstream: context.elementModifiers, ctx: &ctx)

        context.elementModifiers[Modifier.key] = elementModifier
        return elementModifier
    }

    static func update(
        _ modifier: consuming Self,
        state: inout MountedState,
        tx: inout _TransactionContext
    ) {
        state.updateValue(modifier.value, &tx)
    }
}

extension MarkupContent where Self: _Mountable {
    func elementModifier<Modifier: DOMElementModifier>(
        _: Modifier.Type,
        _ value: Modifier.Value
    ) -> _ContextModifiedContent<Self, ElementContextModifier<Modifier>> {
        contextModifier(ElementContextModifier(value: value))
    }
}

#if !hasFeature(Embedded)
// NOTE: element modifiers are dropped, only bindings render their initial value
// TODO: render style modifiers once element modifiers can wrap their element
extension ElementContextModifier {
    static func render<Content: MarkupContent, Renderer: _HTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        let attributes = Modifier.serverAttributes(for: modifier.value)
        _AttributedContent._render(
            _AttributedContent(content: content, attributes: attributes),
            into: &renderer,
            with: context
        )
    }

    static func render<Content: MarkupContent, Renderer: _AsyncHTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        let attributes = Modifier.serverAttributes(for: modifier.value)
        try await _AttributedContent._render(
            _AttributedContent(content: content, attributes: attributes),
            into: &renderer,
            with: context
        )
    }
}
#endif
