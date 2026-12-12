import BasicContainers

/// A single content source shared by every instance in a modifier body.
/// The content owns the instance nodes so content updates can reach them
/// without re-evaluating the body. Each instance is dropped when the slot that
/// mounted its placeholder node unmounts.
class PlaceholderContent: Unmountable {
    typealias InstanceID = Int

    private static let inlineID: InstanceID = -1

    final private var inlineInstance: UniqueAny?
    // Slot indices are the instance IDs; unmounted slots are reused.
    final private var additionalInstances = UniqueArray<UniqueAny?>()

    static func make<Value: _Mountable>(
        _ value: consuming Value
    ) -> PlaceholderContent {
        TypedPlaceholderContent(value)
    }

    func makeInstance(context: borrowing _ViewContext, ctx: inout _MountContext) -> UniqueAny {
        fatalError("abstract")
    }

    // server rendering only renders the content value, it never mounts instances
    final func _renderValue<Renderer: _HTMLRendering>(
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        withoutActuallyEscaping(
            { (token: _HTMLRenderToken) in renderer.appendToken(token) },
            do: { emit in
                var erased = AnyHTMLRenderer(emit: emit)
                _renderErasedValue(into: &erased, with: copy context)
            }
        )
    }

    fileprivate func _renderErasedValue(
        into renderer: inout AnyHTMLRenderer,
        with context: consuming _RenderingContext
    ) {
        fatalError("abstract")
    }

    final func _renderValue<Renderer: _AsyncHTMLRendering>(
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await withoutActuallyEscaping(
            { (token: _HTMLRenderToken) async throws in try await renderer.appendToken(token) },
            do: { emit in
                var erased = AnyAsyncHTMLRenderer(emit: emit)
                try await _renderErasedValue(into: &erased, with: copy context)
            }
        )
    }

    fileprivate func _renderErasedValue(
        into renderer: inout AnyAsyncHTMLRenderer,
        with context: consuming _RenderingContext
    ) async throws {
        fatalError("abstract")
    }

    final func mountInstance(context: borrowing _ViewContext, ctx: inout _MountContext) {
        let instance = makeInstance(context: context, ctx: &ctx)
        if inlineInstance == nil {
            inlineInstance = .some(instance)
            ctx.registerUnmount(self)
            return
        }

        ctx.registerUnmount(AdditionalPlaceholderInstance(host: self, id: storeAdditionalInstance(instance)))
    }

    private final func storeAdditionalInstance(_ instance: consuming UniqueAny) -> InstanceID {
        if let id = Self.firstFreeID(in: additionalInstances.span) {
            additionalInstances[id] = .some(instance)
            return id
        }

        additionalInstances.append(.some(instance))
        return additionalInstances.count - 1
    }

    private static func firstFreeID(in instances: borrowing Span<UniqueAny?>) -> InstanceID? {
        for id in instances.indices where instances[id] == nil {
            return id
        }
        return nil
    }

    fileprivate final func dropInstance(_ id: InstanceID) {
        if id == Self.inlineID {
            inlineInstance = nil
        } else {
            additionalInstances[id] = nil
        }
    }

    final func update<Value: _Mountable>(_ value: consuming Value, tx: inout _TransactionContext) {
        unsafeDowncast(self, to: TypedPlaceholderContent<Value>.self).value = value
        patchInstances(&tx)
    }

    // Patch through the vtable so each content type does not specialize the closure.
    @inline(never)
    private final func patchInstances(_ tx: inout _TransactionContext) {
        forEachInstance { instance in patchInstance(&instance, &tx) }
    }

    func patchInstance(_ instance: inout UniqueAny, _ tx: inout _TransactionContext) {
        fatalError("abstract")
    }

    // Keep registry traversal out of each concrete content specialization.
    @inline(never)
    private final func forEachInstance(_ body: (inout UniqueAny) -> Void) {
        if inlineInstance != nil { body(&inlineInstance!) }
        for id in additionalInstances.indices where additionalInstances[id] != nil {
            body(&additionalInstances[id]!)
        }
    }

    /// Drops the inline instance, which registers the content itself.
    final func unmount(_ context: inout _CommitContext) {
        dropInstance(Self.inlineID)
    }
}

/// Drops a further instance of a content that is mounted more than once.
private final class AdditionalPlaceholderInstance: Unmountable {
    let host: PlaceholderContent
    let id: PlaceholderContent.InstanceID

    init(host: PlaceholderContent, id: PlaceholderContent.InstanceID) {
        self.host = host
        self.id = id
    }

    func unmount(_ context: inout _CommitContext) {
        host.dropInstance(id)
    }
}

/// The factory is installed once. Later mounts read the latest content value.
private class TypedPlaceholderContent<Value: _Mountable>: PlaceholderContent {
    var value: Value

    init(_ value: consuming Value) {
        self.value = value
    }

    final override func makeInstance(context: borrowing _ViewContext, ctx: inout _MountContext) -> UniqueAny {
        UniqueAny(Value._makeNode(value, context: context, ctx: &ctx))
    }

    final override func patchInstance(_ instance: inout UniqueAny, _ tx: inout _TransactionContext) {
        Value._patchNode(value, node: &instance[as: Value._MountedNode.self], tx: &tx)
    }
}

extension PlaceholderContent {
    static func makeRenderable<Value: _Mountable & _Renderable>(
        _ value: consuming Value
    ) -> PlaceholderContent {
        RenderablePlaceholderContent(value)
    }
}

private struct AnyHTMLRenderer: _HTMLRendering {
    let emit: (_HTMLRenderToken) -> Void

    mutating func appendToken(_ token: consuming _HTMLRenderToken) {
        emit(token)
    }
}

private struct AnyAsyncHTMLRenderer: _AsyncHTMLRendering {
    let emit: (_HTMLRenderToken) async throws -> Void

    mutating func appendToken(_ token: consuming _HTMLRenderToken) async throws {
        try await emit(token)
    }
}

private final class RenderablePlaceholderContent<Value: _Mountable & _Renderable>: TypedPlaceholderContent<Value> {
    override func _renderErasedValue(
        into renderer: inout AnyHTMLRenderer,
        with context: consuming _RenderingContext
    ) {
        Value._render(value, into: &renderer, with: context)
    }

    override func _renderErasedValue(
        into renderer: inout AnyAsyncHTMLRenderer,
        with context: consuming _RenderingContext
    ) async throws {
        try await Value._render(value, into: &renderer, with: context)
    }
}
