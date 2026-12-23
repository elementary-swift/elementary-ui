/// What a view mounts in, written by the modifiers above it.
///
/// Scoped inputs reach every descendant; element-pending values are taken by the nearest
/// elements, so nested content does not inherit them.
public struct _ViewContext {
    // scoped inputs
    var environment: EnvironmentValues = .init()
    var functionDepth: Int = 0

    // element-pending
    var elementModifiers: DOMElementModifiers = .init()
    var layoutModifier: DOMLayoutModifier?
    var transition: _TransitionState?

    var hasPendingModifiers: Bool {
        !elementModifiers.isEmpty || layoutModifier != nil
    }

    /// Takes what is pending for the nearest elements, other than the transition.
    mutating func takePendingModifiers() -> _PendingModifiers {
        let pending = _PendingModifiers(elementModifiers: elementModifiers, layoutModifier: layoutModifier)
        elementModifiers = .init()
        layoutModifier = nil
        return pending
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

    /// Adds modifiers from further out than the ones already pending.
    func prepending(_ outer: _PendingModifiers) -> _ViewContext {
        var context = self
        context.elementModifiers.prepend(outer.elementModifiers)
        context.layoutModifier = context.layoutModifier ?? outer.layoutModifier
        return context
    }
}

/// The element-pending modifiers of a view, set aside to mount with its content elsewhere.
struct _PendingModifiers {
    var elementModifiers: DOMElementModifiers = .init()
    var layoutModifier: DOMLayoutModifier?

    var isEmpty: Bool {
        elementModifiers.isEmpty && layoutModifier == nil
    }
}
