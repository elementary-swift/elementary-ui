#if ExperimentalRouter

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

/// A navigation guard of a mounted view.
final class NavigationGuard {
    /// The router of the registering view, for relative redirects.
    var router: Router?
    var handler: (inout NavigationAttempt) -> Void

    init(router: Router? = nil, handler: @escaping (inout NavigationAttempt) -> Void = { _ in }) {
        self.router = router
        self.handler = handler
    }
}

@View
struct _NavigationGuardView<Wrapped: View> {
    @Environment(#Key(\.router)) var router
    @State var navigationGuard = NavigationGuard()

    let wrapped: Wrapped
    @ViewEquatableIgnored let handler: (inout NavigationAttempt) -> Void

    var body: some View<Wrapped.Tag> {
        let _ = update()
        wrapped
            .receive(NavigationGuardSource(state: router.state, navigationGuard: navigationGuard)) { _ in }
    }

    /// The guard outlives this render, so it must see the latest handler and matches.
    private func update() {
        navigationGuard.router = router
        navigationGuard.handler = handler
    }
}

/// Keeps a guard on the router state for as long as the view is mounted.
struct NavigationGuardSource: EventSource {
    typealias Event = Never

    let state: RouterState
    let navigationGuard: NavigationGuard

    func subscribe(_ callback: @escaping (Never) -> Void) -> EventSourceSubscription {
        let state = state
        let navigationGuard = navigationGuard
        state.register(navigationGuard)
        return EventSourceSubscription(cancel: { state.unregister(navigationGuard) })
    }
}

#endif
