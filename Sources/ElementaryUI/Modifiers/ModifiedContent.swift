/// A view with a modifier applied to it.
///
/// The content mounts unchanged; the modifier decides how it mounts, updates and renders
/// around it.
struct ModifiedContent<Content, Modifier> {
    var content: Content
    var modifier: Modifier

    init(content: Content, modifier: Modifier) {
        self.content = content
        self.modifier = modifier
    }
}

extension ModifiedContent: _Mountable where Content: _Mountable, Modifier: _MountableModifier {
    typealias _MountedNode = _StatefulNode<Modifier._MountedState, Content._MountedNode>

    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        Modifier._makeNode(view.modifier, content: view.content, context: context, ctx: &ctx)
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        Modifier._patchNode(view.modifier, content: view.content, node: &node, tx: &tx)
    }
}

extension ModifiedContent: MarkupContent where Content: MarkupContent, Modifier: _MountableModifier {
    typealias Tag = Modifier._ResultTag
    typealias Body = Never
}

extension ModifiedContent: HTML, View where Content: View, Modifier: ViewModifier {}
extension ModifiedContent: SVGContent, SVGView where Content: SVGView, Modifier: SVGViewModifier {}

#if !hasFeature(Embedded)
extension ModifiedContent: _Renderable where Content: MarkupContent, Modifier: _MountableModifier {
    static func _render<Renderer: _HTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        Modifier._render(html.modifier, content: html.content, into: &renderer, with: context)
    }

    static func _render<Renderer: _AsyncHTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await Modifier._render(html.modifier, content: html.content, into: &renderer, with: context)
    }
}
#endif

extension _Mountable {
    func modifier<Modifier: _MountableModifier>(_ modifier: Modifier) -> ModifiedContent<Self, Modifier> {
        ModifiedContent(content: self, modifier: modifier)
    }
}
