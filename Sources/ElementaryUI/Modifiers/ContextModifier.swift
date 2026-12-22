/// A modifier that only writes what its content reads from the context it mounts in.
///
/// It never touches the content itself, so the modified view keeps its content's tag. What it
/// writes decides how far it reaches:
///
/// - Scoped inputs, like environment values, reach every descendant.
/// - Element modifiers and transitions are taken by the nearest elements, so each element of
///   a group gets its own.
///
/// Anything that runs around its content or tracks its lifetime is a view of its own instead.
protocol _ContextModifier {
    associatedtype _MountedState

    /// Writes into the context the content is about to mount in.
    static func _apply(
        _ modifier: consuming Self,
        to context: inout _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedState

    /// Runs before the content is patched.
    static func _update(
        _ modifier: consuming Self,
        state: inout _MountedState,
        tx: inout _TransactionContext
    )

    #if !hasFeature(Embedded)
    static func _render<Content: MarkupContent, Renderer: _HTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    )

    static func _render<Content: MarkupContent, Renderer: _AsyncHTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws
    #endif
}

#if !hasFeature(Embedded)
// Most modifiers only act on the client, so the server renders their content as is.
extension _ContextModifier {
    static func _render<Content: MarkupContent, Renderer: _HTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        Content._render(content, into: &renderer, with: context)
    }

    static func _render<Content: MarkupContent, Renderer: _AsyncHTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await Content._render(content, into: &renderer, with: context)
    }
}
#endif
