public protocol __FunctionView: _Mountable, MarkupContent where Body: _Mountable {
    associatedtype __ViewState

    static func __initializeState(from view: borrowing Self) -> __ViewState
    static func __restoreState(_ storage: __ViewState, in view: inout Self)

    static func __applyContext(_ context: borrowing _ViewContext, to view: inout Self)
    /// Whether the view has `@Environment` properties: it then reruns on its own when they change.
    static var __hasEnvironmentDependencies: Bool { get }
    /// Makes `dependent` depend on the environment slots `view` loaded when its context was applied.
    static func __addEnvironmentDependencies(_ view: borrowing Self, _ dependent: borrowing _EnvironmentDependent, ctx: inout _MountContext)

    static func __areEqual(a: borrowing Self, b: borrowing Self) -> Bool
}

public extension __FunctionView {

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

public extension __FunctionView {
    static var __hasEnvironmentDependencies: Bool { false }
    static func __addEnvironmentDependencies(_ view: borrowing Self, _ dependent: borrowing _EnvironmentDependent, ctx: inout _MountContext)
    {}
    static func __initializeState(from view: borrowing Self) {}
    static func __restoreState(_ storage: __ViewState, in view: inout Self) {}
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

// server rendering evaluates the body once: state renders its initial value and reads are not tracked
public extension __FunctionView {
    static func _render<Renderer: _HTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        Body._render(_serverBody(html), into: &renderer, with: context)
    }

    #if !hasFeature(Embedded)
    static func _render<Renderer: _AsyncHTMLRendering>(
        _ html: consuming Self,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await Body._render(_serverBody(html), into: &renderer, with: context)
    }
    #endif
}

private extension __FunctionView {
    static func _serverBody(_ view: consuming Self) -> Body {
        var view = view
        let state = __initializeState(from: view)
        if let store = _ServerRenderStore.current {
            __applyContext(store.context, to: &view)
        } else {
            __applyContext(.empty, to: &view)
        }
        __restoreState(state, in: &view)
        return view.body
    }
}
