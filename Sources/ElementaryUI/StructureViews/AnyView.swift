/// A type-erased view.
///
/// The wrapped view's type is part of its identity: a view of the same type is updated in place,
/// a view of a different type replaces it, resetting state and running transitions.
public struct AnyView: View {
    public typealias Tag = Never
    public typealias Body = Never

    // Small views fit inline in the existential and don't allocate.
    let value: Any
    let witness: _AnyViewWitness.Type

    /// Erases the type of `view`.
    public init<V: View>(_ view: V) {
        if let erased = view as? AnyView {
            self = erased
        } else {
            self.value = view
            self.witness = _AnyViewWitnessFor<V>.self
        }
    }

    // Skips the cast above when the view is statically an `AnyView`.
    public init(_ view: AnyView) {
        self = view
    }

    var key: _ViewKey {
        _ViewKey(ObjectIdentifier(witness))
    }
}

extension AnyView: _Mountable {
    public typealias _MountedNode = _KeyedNode

    public static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        let witness = view.witness
        let value = view.value
        return .init(
            key: view.key,
            context: context,
            ctx: &ctx,
            makeNode: { context, ctx in
                witness.makeNode(value, context: context, ctx: &ctx)
            }
        )
    }

    public static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        let witness = view.witness
        let value = view.value
        node.patch(
            key: view.key,
            context: &tx,
            makeNode: { context, ctx in
                witness.makeNode(value, context: context, ctx: &ctx)
            },
            patchNode: { node, tx in
                witness.patchNode(value, node: &node, tx: &tx)
            }
        )
    }
}

#if !hasFeature(Embedded)
extension AnyView: _Renderable {
    public static func _render<Renderer: _HTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        html.witness.render(html.value, into: &renderer, with: context)
    }

    public static func _render<Renderer: _AsyncHTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await html.witness.render(html.value, into: &renderer, with: context)
    }
}
#endif

// Used through metatypes only: the metatype is the erased view type.
class _AnyViewWitness {
    class func makeNode(
        _ value: consuming Any,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> UniqueAny {
        fatalError("abstract")
    }

    class func patchNode(
        _ value: consuming Any,
        node: inout UniqueAny,
        tx: inout _TransactionContext
    ) {
        fatalError("abstract")
    }

    #if !hasFeature(Embedded)
    class func render<Renderer: _HTMLRendering>(
        _ value: consuming Any,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        fatalError("abstract")
    }

    class func render<Renderer: _AsyncHTMLRendering>(
        _ value: consuming Any,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        fatalError("abstract")
    }
    #endif
}

final class _AnyViewWitnessFor<V: View>: _AnyViewWitness {
    override class func makeNode(
        _ value: consuming Any,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> UniqueAny {
        UniqueAny(V._makeNode(value as! V, context: context, ctx: &ctx))
    }

    // Patched only under the same key, so the node is V's.
    override class func patchNode(
        _ value: consuming Any,
        node: inout UniqueAny,
        tx: inout _TransactionContext
    ) {
        V._patchNode(value as! V, node: &node[as: V._MountedNode.self], tx: &tx)
    }

    #if !hasFeature(Embedded)
    override class func render<Renderer: _HTMLRendering>(
        _ value: consuming Any,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        V._render(value as! V, into: &renderer, with: context)
    }

    override class func render<Renderer: _AsyncHTMLRendering>(
        _ value: consuming Any,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await V._render(value as! V, into: &renderer, with: context)
    }
    #endif
}
