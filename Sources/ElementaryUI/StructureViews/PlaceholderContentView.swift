/// A placeholder view that represents content being transformed by a transition or modifier.
///
/// `PlaceholderContentView` is used internally by the framework when implementing
/// transitions and view modifiers.
public struct PlaceholderContentView<Value>: View {
    let content: PlaceholderContent

    init(content: PlaceholderContent) { self.content = content }
}

extension PlaceholderContentView: _Mountable {
    public typealias _MountedNode = _PlaceholderNode

    public static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        _PlaceholderNode(host: view.content, context: context, ctx: &ctx)
    }

    public static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
    }
}

/// The instance itself lives in the content, so updates reach it directly.
public struct _PlaceholderNode: ~Copyable {
    init(host: PlaceholderContent, context: borrowing _ViewContext, ctx: inout _MountContext) {
        host.mountInstance(context: context, ctx: &ctx)
    }
}

extension PlaceholderContentView {
    public static func _render<Renderer: _HTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        let content = html.content
        withoutActuallyEscaping(
            { (token: _HTMLRenderToken) in renderer.appendToken(token) },
            do: { emit in
                var erased = _ClosureHTMLRenderer(emit: emit)
                content._renderValue(into: &erased, with: copy context)
            }
        )
    }

    #if !hasFeature(Embedded)
    public static func _render<Renderer: _AsyncHTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await html.content._renderValue(into: &renderer, with: context)
    }
    #endif
}
