/// A modifier that you apply to an HTML view, producing a modified version of it.
///
/// Modifier methods like ``View/opacity(_:)`` wrap their view in a ``ModifiedContent``
/// with a `ViewModifier`.
protocol ViewModifier: _MountableModifier where _ResultTag: HTMLTagDefinition {}

/// A modifier that you apply to an SVG view, producing a modified version of it.
protocol SVGViewModifier: _MountableModifier where _ResultTag: SVGTagDefinition {}

/// The runtime side of a modifier: how it mounts, updates and renders its content.
///
/// A modifier mounts its content as the child of its node and keeps what it needs between
/// updates as `_MountedState`. What it writes into the context its content mounts in decides
/// how far it reaches:
///
/// - Scoped inputs, like environment values, reach every descendant.
/// - Element modifiers and transitions are taken by the nearest elements, so each element of
///   a group gets its own.
/// - A modifier that writes nothing affects only the node it sits on, like a task or an
///   `onChange` action.
protocol _MountableModifier {
    /// The tag of the modified view; modifiers that keep their content's tag carry it as a parameter.
    associatedtype _ResultTag: MarkupTagDefinition
    associatedtype _MountedState: ~Copyable

    static func _makeNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _StatefulNode<_MountedState, Content._MountedNode>

    static func _patchNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        node: inout _StatefulNode<_MountedState, Content._MountedNode>,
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
extension _MountableModifier {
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
