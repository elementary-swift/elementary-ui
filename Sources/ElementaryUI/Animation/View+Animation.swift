struct _ValueTransactionTransformView<Wrapped: MarkupContent & _Mountable, Value: Equatable> {
    public typealias Tag = Wrapped.Tag
    public typealias Body = Never
    public typealias _MountedNode = _StatefulNode<State, Wrapped._MountedNode>

    struct State {
        var value: Value
    }

    var wrapped: Wrapped
    var value: Value
    var transform: (inout Transaction) -> Void

    public static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        let node = Wrapped._makeNode(view.wrapped, context: context, ctx: &ctx)
        return .init(state: .init(value: view.value), child: node)
    }

    public static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        if node.state.value != view.value {
            node.state.value = view.value
            tx.withModifiedTransaction(view.transform) { tx in
                Wrapped._patchNode(view.wrapped, node: &node.child, tx: &tx)
            }
        } else {
            Wrapped._patchNode(view.wrapped, node: &node.child, tx: &tx)
        }
    }
}

extension View {
    /// Applies a transaction transform when a value changes.
    ///
    /// Use this modifier to customize the transaction used for updates when
    /// a specific value changes. This allows fine-grained control over animations
    /// and other transaction properties.
    ///
    /// ## Usage
    ///
    /// ```swift
    /// @View
    /// struct Content {
    ///     @State var count: Int = 0
    ///     @State var disableAnimation: Bool = false
    ///
    ///     var body: some View {
    ///         div { "Count: \(count)" }
    ///             .transaction(value: count) { transaction in
    ///                 transaction.animation = .smooth
    ///             }
    ///     }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - value: A value to monitor for changes. When this value changes,
    ///     the transform is applied to the transaction.
    ///   - transform: A closure that modifies the transaction.
    /// - Returns: A view that uses the transformed transaction when the value changes.
    public func transaction<Value: Equatable>(
        value: Value,
        _ transform: @escaping (inout Transaction) -> Void
    ) -> some View<Self.Tag> {
        _ValueTransactionTransformView(wrapped: self, value: value, transform: transform)
    }

    /// Applies an animation when a value changes.
    ///
    /// Use this modifier to automatically animate changes to a view when a specific
    /// value changes, without wrapping the state changes in ``withAnimation(_:_:)``.
    ///
    /// ## Usage
    ///
    /// ```swift
    /// @View
    /// struct AnimatedBox {
    ///     @State var isExpanded: Bool = false
    ///
    ///     var body: some View {
    ///         div {
    ///             button { "Toggle" }
    ///                 .onClick { isExpanded.toggle() }
    ///
    ///             if isExpanded {
    ///                 div { "Expanded content" }
    ///             }
    ///         }
    ///         .animation(.smooth, value: isExpanded)
    ///     }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - animation: The animation to use, or `nil` to disable animation.
    ///   - value: A value to monitor for changes. When this value changes,
    ///     the animation is applied.
    /// - Returns: A view that animates changes when the value changes.
    public func animation<Value: Equatable>(
        _ animation: Animation?,
        value: Value,
    ) -> some View<Self.Tag> {
        _ValueTransactionTransformView(wrapped: self, value: value, animation: animation)
    }

    /// Applies a transaction transform to every update of this view.
    ///
    /// ```swift
    /// div { "Count: \(count)" }
    ///     .transaction { $0.animation = nil }
    /// ```
    ///
    /// - Parameter transform: A closure that modifies the transaction.
    /// - Returns: A view that uses the transformed transaction for its updates.
    public func transaction(_ transform: @escaping (inout Transaction) -> Void) -> some View<Self.Tag> {
        _TransactionTransformView(wrapped: self, transform: transform)
    }
}

struct _TransactionTransformView<Wrapped: MarkupContent & _Mountable> {
    typealias Tag = Wrapped.Tag
    typealias Body = Never
    typealias _MountedNode = Wrapped._MountedNode

    let wrapped: Wrapped
    let transform: (inout Transaction) -> Void

    // nothing animates on mount, so the transform only matters for patches
    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        Wrapped._makeNode(view.wrapped, context: context, ctx: &ctx)
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        let wrapped = view.wrapped
        tx.withModifiedTransaction(view.transform) { tx in
            Wrapped._patchNode(wrapped, node: &node, tx: &tx)
        }
    }
}

extension _ValueTransactionTransformView {
    init(wrapped: Wrapped, value: Value, animation: Animation?) {
        self.init(wrapped: wrapped, value: value) { transaction in
            if !transaction.disablesAnimation {
                transaction.animation = animation
            }
        }
    }
}

extension _ValueTransactionTransformView: _Mountable {}
extension _ValueTransactionTransformView: MarkupContent {}
extension _ValueTransactionTransformView: HTML, View where Wrapped: View {}
extension _ValueTransactionTransformView: SVGContent, SVGView where Wrapped: SVGView {}

extension _TransactionTransformView: _Mountable {}
extension _TransactionTransformView: MarkupContent {}
extension _TransactionTransformView: HTML, View where Wrapped: View {}
extension _TransactionTransformView: SVGContent, SVGView where Wrapped: SVGView {}

// server rendering never animates
extension _ValueTransactionTransformView: _ServerTransparentContent {
    var _serverContent: Wrapped { wrapped }
}

extension _TransactionTransformView: _ServerTransparentContent {
    var _serverContent: Wrapped { wrapped }
}
