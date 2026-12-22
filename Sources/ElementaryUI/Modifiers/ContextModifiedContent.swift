/// A view with a context modifier applied to it.
struct _ContextModifiedContent<Content, Modifier> {
    var content: Content
    var modifier: Modifier

    init(content: Content, modifier: Modifier) {
        self.content = content
        self.modifier = modifier
    }
}

extension _ContextModifiedContent: _Mountable where Content: _Mountable, Modifier: ContextModifier {
    typealias _MountedNode = _StatefulNode<Modifier.MountedState, Content._MountedNode>

    // inline(__always): left to the optimizer, these end up outlined in larger bodies (code size)
    @inline(__always)
    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        var context = copy context
        let state = Modifier.apply(view.modifier, to: &context, ctx: &ctx)
        return .init(state: state, child: Content._makeNode(view.content, context: context, ctx: &ctx))
    }

    @inline(__always)
    static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        Modifier.update(view.modifier, state: &node.state, tx: &tx)
        Content._patchNode(view.content, node: &node.child, tx: &tx)
    }
}

extension _ContextModifiedContent: MarkupContent where Content: MarkupContent, Modifier: ContextModifier {
    typealias Tag = Content.Tag
    typealias Body = Never
}

extension _ContextModifiedContent: HTML, View where Content: View, Modifier: ContextModifier {}
extension _ContextModifiedContent: SVGContent, SVGView where Content: SVGView, Modifier: ContextModifier {}

#if !hasFeature(Embedded)
extension _ContextModifiedContent: _Renderable where Content: MarkupContent, Modifier: ContextModifier {
    static func _render<Renderer: _HTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        Modifier.render(html.modifier, content: html.content, into: &renderer, with: context)
    }

    static func _render<Renderer: _AsyncHTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await Modifier.render(html.modifier, content: html.content, into: &renderer, with: context)
    }
}
#endif

extension MarkupContent where Self: _Mountable {
    func contextModifier<Modifier: ContextModifier>(_ modifier: Modifier) -> _ContextModifiedContent<Self, Modifier> {
        _ContextModifiedContent(content: self, modifier: modifier)
    }
}
