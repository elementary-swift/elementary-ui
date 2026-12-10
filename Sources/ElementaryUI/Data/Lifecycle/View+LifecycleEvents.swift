public extension View {
    /// Adds an action to perform when this view appears.
    ///
    /// Use this modifier to run code when a view is added to the view hierarchy.
    /// This is useful for initializing state, starting timers, or setting up
    /// external resources.
    ///
    /// > Note: This fires when the view appears in the view hierarchy, not when
    /// > it becomes visible on screen. Views can be present in the hierarchy but
    /// > hidden or scrolled out of view.
    ///
    /// ## Usage
    ///
    /// ```swift
    /// div { "Hello, world!" }
    ///     .onAppear {
    ///         print("View mounted")
    ///     }
    /// ```
    ///
    /// - Parameter action: A closure to execute after the view appears.
    /// - Returns: A view that performs the action on mount.
    func onAppear(_ action: @escaping () -> Void) -> some View<Tag> {
        _LifecycleEventView(wrapped: self, listener: .onAppear(action))
    }

    /// Adds an action to perform when this view disappears.
    ///
    /// Use this modifier to run cleanup code when a view is removed from the view hierarchy.
    /// This is useful for releasing resources, canceling timers, or removing listeners.
    ///
    /// > Note: This fires when the view is removed from the view hierarchy, not when
    /// > it is hidden or scrolled out of view. Views can be present in the hierarchy but
    /// > hidden or scrolled out of view.
    ///
    /// ## Usage
    ///
    /// ```swift
    /// div { "Temporary content" }
    ///     .onUnmount {
    ///         print("View removed")
    ///         cleanupResources()
    ///     }
    /// ```
    ///
    /// - Parameter action: A closure to execute before the view disappears.
    /// - Returns: A view that performs the action on unmount.
    func onDisappear(_ action: @escaping () -> Void) -> some View<Tag> {
        _LifecycleEventView(wrapped: self, listener: .onDisappear(action))
    }

}

enum LifecycleHook {
    case onAppear(() -> Void)
    case onDisappear(() -> Void)
    case onAppearReturningCancelFunction(() -> () -> Void)
}

struct _LifecycleEventView<Wrapped: MarkupContent & _Mountable> {
    typealias Body = Never
    typealias Tag = Wrapped.Tag
    typealias _MountedNode = _StatefulNode<LifecycleState, Wrapped._MountedNode>

    let wrapped: Wrapped
    let listener: LifecycleHook

    final class LifecycleState: Unmountable {
        var onUnmount: (() -> Void)?

        init(hook: LifecycleHook, scheduler: Scheduler) {

            switch hook {
            case .onAppear(let onAppear):
                scheduler.addEffect { onAppear() }
            case .onDisappear(let callback):
                self.onUnmount = callback
            case .onAppearReturningCancelFunction(let onAppearReturningCancelFunction):
                scheduler.addEffect {
                    let cancelFunc = onAppearReturningCancelFunction()
                    self.onUnmount = cancelFunc
                }
            }
        }

        func unmount(_ context: inout _CommitContext) {
            context.scheduler.addEffect {
                self.onUnmount?()
                self.onUnmount = nil
            }
        }
    }

    static func _makeNode(
        _ view: consuming Self,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _MountedNode {
        let state = LifecycleState(hook: view.listener, scheduler: ctx.scheduler)
        let child = Wrapped._makeNode(view.wrapped, context: context, ctx: &ctx)

        return _StatefulNode(registering: state, child: child, ctx: &ctx)
    }

    static func _patchNode(
        _ view: consuming Self,
        node: inout _MountedNode,
        tx: inout _TransactionContext
    ) {
        switch view.listener {
        case .onDisappear(let callback):
            // unmount is the only lifecycle hook that can be patched
            node.state.onUnmount = callback
        default:
            break
        }

        Wrapped._patchNode(view.wrapped, node: &node.child, tx: &tx)
    }
}

extension _LifecycleEventView: _Mountable {}
extension _LifecycleEventView: MarkupContent {}
extension _LifecycleEventView: HTML, View where Wrapped: View {}
extension _LifecycleEventView: SVGContent, SVGView where Wrapped: SVGView {}

// server rendering never runs lifecycle hooks
extension _LifecycleEventView: _ServerTransparentContent {
    var _serverContent: Wrapped { wrapped }
}
