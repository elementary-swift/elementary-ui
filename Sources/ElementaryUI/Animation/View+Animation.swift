struct _ValueTransactionModifier<Value: Equatable, Tag: HTMLTagDefinition>: ViewModifier {
    typealias _ResultTag = Tag
    typealias _MountedState = State

    struct State {
        var value: Value
    }

    var value: Value
    var transform: (inout Transaction) -> Void

    static func _makeNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _StatefulNode<State, Content._MountedNode> {
        .init(state: State(value: modifier.value), child: Content._makeNode(content, context: context, ctx: &ctx))
    }

    static func _patchNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        node: inout _StatefulNode<State, Content._MountedNode>,
        tx: inout _TransactionContext
    ) {
        if node.state.value != modifier.value {
            node.state.value = modifier.value
            let content = content
            tx.withModifiedTransaction(modifier.transform) { tx in
                Content._patchNode(content, node: &node.child, tx: &tx)
            }
        } else {
            Content._patchNode(content, node: &node.child, tx: &tx)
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
        modifier(_ValueTransactionModifier<Value, Tag>(value: value, transform: transform))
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
        transaction(value: value) { transaction in
            if !transaction.disablesAnimation {
                transaction.animation = animation
            }
        }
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
        modifier(_TransactionModifier<Tag>(transform: transform))
    }
}

struct _TransactionModifier<Tag: HTMLTagDefinition>: ViewModifier {
    typealias _ResultTag = Tag
    typealias _MountedState = Void

    let transform: (inout Transaction) -> Void

    // nothing animates on mount, so the transform only matters for patches
    static func _makeNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _StatefulNode<Void, Content._MountedNode> {
        .init(state: (), child: Content._makeNode(content, context: context, ctx: &ctx))
    }

    static func _patchNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        node: inout _StatefulNode<Void, Content._MountedNode>,
        tx: inout _TransactionContext
    ) {
        let content = content
        tx.withModifiedTransaction(modifier.transform) { tx in
            Content._patchNode(content, node: &node.child, tx: &tx)
        }
    }
}
