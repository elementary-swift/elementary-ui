public protocol __FunctionView: _Mountable, MarkupContent where Body: _Mountable {
    static func __initializeDynamicProperties(_ view: inout Self, context: inout _DynamicPropertyContext)
    static func __moveDynamicProperties(from old: inout Self, to view: inout Self)

    static func __areEqual(a: borrowing Self, b: borrowing Self) -> Bool
}

public extension __FunctionView {
    /// Initializes without recording dependencies, as in server rendering.
    static func __initializeDynamicProperties(_ view: inout Self, context: borrowing _ViewContext) {
        _DynamicPropertyContext.withUntracked(context.environment) { dynamicContext in
            __initializeDynamicProperties(&view, context: &dynamicContext)
        }
    }

    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _FunctionNode<Self> {
        _FunctionNode(value: view, context: context, ctx: &ctx)
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _FunctionNode<Self>,
        tx: inout _TransactionContext
    ) {
        node.patch(view, tx: &tx)
    }
}

public extension __FunctionView where Self: Animatable {
    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _AnimatableFunctionNode<Self> {
        _AnimatableFunctionNode(value: view, context: context, ctx: &ctx)
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _AnimatableFunctionNode<Self>,
        tx: inout _TransactionContext
    ) {
        node.patch(view, tx: &tx)
    }
}

public extension __FunctionView {
    static func __areEqual(a: borrowing Self, b: borrowing Self) -> Bool where Self: Equatable {
        a == b
    }

    static func __areEqual(a: borrowing Self, b: Self) -> Bool where Self: __ViewEquatable {
        Self.__arePropertiesEqual(a: a, b: b)
    }

    static func __areEqual(a: borrowing Self, b: borrowing Self) -> Bool where Self: Equatable & __ViewEquatable {
        // that is the question.... but I think if explicit equality is provided, we should use it
        a == b
    }

    static func __areEqual(a: borrowing Self, b: borrowing Self) -> Bool {
        false
    }
}

#if !hasFeature(Embedded)
// server rendering evaluates the body once: state renders its initial value and reads are not tracked
public extension __FunctionView {
    static func _render<Renderer: _HTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        Body._render(_serverBody(html), into: &renderer, with: context)
    }

    static func _render<Renderer: _AsyncHTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await Body._render(_serverBody(html), into: &renderer, with: context)
    }
}
#endif

private extension __FunctionView {
    static func _serverBody(_ view: consuming Self) -> Body {
        var view = view
        if let store = _ServerRenderStore.current {
            __initializeDynamicProperties(&view, context: store.context)
        } else {
            __initializeDynamicProperties(&view, context: .empty)
        }
        return view.body
    }
}
