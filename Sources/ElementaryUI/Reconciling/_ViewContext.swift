/// What a view mounts in, written by the modifiers above it.
///
/// Scoped inputs reach every descendant; element-pending values are taken by the nearest
/// elements, so nested content does not inherit them.
public struct _ViewContext {
    // scoped inputs
    var environment: EnvironmentValues = .init()

    // element-pending
    var modifiers: DOMElementModifiers = .init()
    var layoutObservers: DOMLayoutObservers = .init()
    var transition: _TransitionState?
    var functionDepth: Int = 0

    mutating func takeModifiers() -> [any DOMElementModifier] {
        modifiers.take()
    }

    mutating func takeLayoutObservers() -> [DOMLayoutObserver] {
        layoutObservers.take()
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
}
