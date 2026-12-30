/// What a view mounts in, written by the modifiers above it.
///
/// Scoped inputs reach every descendant; element-pending values are taken by the nearest
/// elements, so nested content does not inherit them.
public struct _ViewContext {
    // scoped inputs
    var environment: EnvironmentValues = .init()
    var functionDepth: Int = 0

    // element-pending
    var elementModifiers: DOMElementModifiers = .none
    var layoutModifier: DOMLayoutModifier?
    var transition: _TransitionState?

    var hasPendingModifiers: Bool {
        !elementModifiers.isEmpty || layoutModifier != nil
    }

    public static var empty: Self {
        .init()
    }
}

extension _ViewContext {
    // Out of line so every element type shares one copy of the context copy.
    @inline(never)
    func withoutTransition() -> _ViewContext {
        var context = self
        context.transition = nil
        return context
    }

    /// The context for content below whatever takes the pending modifiers.
    func withoutPendingModifiers() -> _ViewContext {
        var context = self
        context.elementModifiers = .none
        context.layoutModifier = nil
        return context
    }
}
