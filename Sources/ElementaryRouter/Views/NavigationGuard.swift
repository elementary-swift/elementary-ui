import ElementaryUI

public extension View {
    /// Runs `handler` before every navigation while this view is mounted.
    ///
    /// The handler can cancel the navigation or redirect it:
    ///
    /// ```swift
    /// ProfileForm()
    ///     .navigationGuard { attempt in
    ///         if hasUnsavedChanges && attempt.changesPath { attempt.cancel() }
    ///     }
    /// ```
    ///
    /// Handlers of more deeply nested views run first; the first cancellation or redirect wins.
    /// A cancelled back or forward navigation moves the browser back to where it was.
    consuming func navigationGuard(_ handler: @escaping (inout NavigationAttempt) -> Void) -> some View<Tag> {
        _NavigationGuardView(wrapped: self, handler: handler)
    }
}

@View
struct _NavigationGuardView<Wrapped: View> {
    @Environment(#Key(\.router)) var router

    let wrapped: Wrapped
    @ViewEquatableIgnored let handler: (inout NavigationAttempt) -> Void

    var body: some View<Wrapped.Tag> {
        wrapped
            .receive(NavigationGuardSource(router: router, handler: handler)) { _ in }
    }
}

final class NavigationGuard {
    let router: Router
    let handler: (inout NavigationAttempt) -> Void

    init(router: Router, handler: @escaping (inout NavigationAttempt) -> Void) {
        self.router = router
        self.handler = handler
    }
}

/// Registers a navigation guard for as long as the view is mounted.
struct NavigationGuardSource: EventSource {
    typealias Event = Never

    let router: Router
    let handler: (inout NavigationAttempt) -> Void

    func subscribe(_ callback: @escaping (Never) -> Void) -> EventSourceSubscription {
        let navigationGuard = NavigationGuard(router: router, handler: handler)
        let state = router.state
        state.guards.append(navigationGuard)
        return EventSourceSubscription(cancel: {
            state.guards.removeAll { $0 === navigationGuard }
        })
    }
}
