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
final class RouterRegistration {
    /// The router of the registering view, for relative redirects.
    var router: Router?
    var guardHandler: (inout NavigationAttempt) -> Void

    init(router: Router? = nil, guardHandler: @escaping (inout NavigationAttempt) -> Void = { _ in }) {
        self.router = router
        self.guardHandler = guardHandler
    }
}

@View
struct _NavigationGuardView<Wrapped: View> {
    @Environment(#Key(\.router)) var router
    @State var registration = RouterRegistration()

    let wrapped: Wrapped
    @ViewEquatableIgnored let handler: (inout NavigationAttempt) -> Void

    var body: some View<Wrapped.Tag> {
        let _ = update()
        wrapped
            .receive(RouterRegistrationSource(state: router.state, registration: registration)) { _ in }
    }

    /// The registration outlives this render, so it must see the latest handler and mounts.
    private func update() {
        registration.router = router
        registration.guardHandler = handler
    }
}

/// Keeps a registration on the router state for as long as the view is mounted.
struct RouterRegistrationSource: EventSource {
    typealias Event = Never

    let state: RouterState
    let registration: RouterRegistration

    func subscribe(_ callback: @escaping (Never) -> Void) -> EventSourceSubscription {
        let state = state
        let registration = registration
        state.register(registration)
        return EventSourceSubscription(cancel: { state.unregister(registration) })
    }
}

#endif
