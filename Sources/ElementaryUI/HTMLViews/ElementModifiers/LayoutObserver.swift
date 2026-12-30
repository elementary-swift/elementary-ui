// Intentionally base classes: protocol witness tables keep the FLIP implementation
// reachable in minimal Wasm builds, while subclass overrides strip when FLIP is unused.

/// Pending in the context until the nearest elements take it. Each of them mounts its own observer.
class DOMLayoutModifier {
    /// Mounts an observer for the children of `node`, registering any unmount work on `ctx`.
    func mount(on node: DOM.Node, _ ctx: inout _MountContext) -> DOMLayoutObserver {
        DOMLayoutObserver()
    }
}

/// Observes the layout of one element's children.
class DOMLayoutObserver {
    func willLayoutChildren(context: inout _TransactionContext) {}
    func setLeaveStatus(_ node: DOM.Node, isLeaving: Bool, context: inout _TransactionContext) {}
    func didLayoutChildren(
        entries: borrowing Span<LayoutPass.Entry>,
        context: inout _CommitContext
    ) {}
}
