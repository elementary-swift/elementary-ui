public extension View {
    /// Adds an action to perform when the given value changes.
    ///
    /// - Parameters:
    ///   - value: The value to observe for changes.
    ///   - initial: Whether the action should be run when the view initially appears.
    ///   - action: The action to perform when a change is detected.
    /// - Returns: A view that triggers the given action when the value changes.
    func onChange<V: Equatable>(
        of value: V,
        initial: Bool = false,
        _ action: @escaping () -> Void
    ) -> some View<Tag> {
        modifier(_OnChangeModifier<V, Tag>(value: value, initial: initial) { _, _ in action() })
    }

    /// Adds an action to perform when the given value changes, providing both the old and new values.
    ///
    /// - Parameters:
    ///   - value: The value to observe for changes.
    ///   - initial: Whether the action should be run when the view initially appears.
    ///   - action: The action to perform when a change is detected, receiving the old and new values.
    /// - Returns: A view that triggers the given action when the value changes.
    nonisolated func onChange<V: Equatable>(
        of value: V,
        initial: Bool = false,
        _ action: @escaping (V, V) -> Void
    ) -> some View<Tag> {
        modifier(_OnChangeModifier<V, Tag>(value: value, initial: initial, action: action))
    }
}

struct _OnChangeModifier<Value: Equatable, Tag: HTMLTagDefinition>: ViewModifier {
    typealias _ResultTag = Tag
    typealias _MountedState = State

    struct State {
        var value: Value
        var action: (Value, Value) -> Void
    }

    let value: Value
    let initial: Bool
    let action: (Value, Value) -> Void

    static func _makeNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _StatefulNode<State, Content._MountedNode> {
        let state = State(value: modifier.value, action: modifier.action)
        let child = Content._makeNode(content, context: context, ctx: &ctx)

        if modifier.initial {
            let initialValue = modifier.value
            let action = modifier.action
            ctx.scheduler.addEffect {
                action(initialValue, initialValue)
            }
        }

        return .init(state: state, child: child)
    }

    static func _patchNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        node: inout _StatefulNode<State, Content._MountedNode>,
        tx: inout _TransactionContext
    ) {
        node.state.action = modifier.action

        if node.state.value != modifier.value {
            let oldValue = node.state.value
            let newValue = modifier.value
            node.state.value = newValue

            let action = modifier.action
            tx.scheduler.addEffect {
                action(oldValue, newValue)
            }
        }

        Content._patchNode(content, node: &node.child, tx: &tx)
    }
}
