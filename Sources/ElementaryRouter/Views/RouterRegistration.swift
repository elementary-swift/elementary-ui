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
        _RouterRegistrationView(wrapped: self, guardHandler: handler, interceptsLinks: nil)
    }

    /// Whether the router handles clicks on plain same-origin `<a href>` links while this view is mounted.
    ///
    /// Links are intercepted by default; the most recently mounted modifier wins. Individual links opt out with a
    /// `data-router-ignore` attribute, `target`, `download`, or `rel="external"`.
    consuming func interceptsLinks(_ intercepts: Bool) -> some View<Tag> {
        _RouterRegistrationView(wrapped: self, guardHandler: nil, interceptsLinks: intercepts)
    }
}

/// What a mounted view contributes to navigation: a guard, a link-interception setting, or both.
final class RouterRegistration {
    /// The router of the registering view, for relative redirects.
    var router: Router?
    var guardHandler: ((inout NavigationAttempt) -> Void)?
    var interceptsLinks: Bool?

    init(
        router: Router? = nil,
        guardHandler: ((inout NavigationAttempt) -> Void)? = nil,
        interceptsLinks: Bool? = nil
    ) {
        self.router = router
        self.guardHandler = guardHandler
        self.interceptsLinks = interceptsLinks
    }
}

@View
struct _RouterRegistrationView<Wrapped: View> {
    @Environment(#Key(\.router)) var router
    @State var registration = RouterRegistration()

    let wrapped: Wrapped
    @ViewEquatableIgnored let guardHandler: ((inout NavigationAttempt) -> Void)?
    let interceptsLinks: Bool?

    var body: some View<Wrapped.Tag> {
        let _ = update()
        wrapped
            .receive(RouterRegistrationSource(state: router.state, registration: registration)) { _ in }
    }

    /// The registration outlives this render, so it must see the latest handler and mounts.
    private func update() {
        registration.router = router
        registration.guardHandler = guardHandler
        guard registration.interceptsLinks != interceptsLinks else { return }
        let isRegistered = registration.interceptsLinks != nil
        registration.interceptsLinks = interceptsLinks
        // before mounting, registering applies the setting
        if isRegistered { router.state.updateLinkInterception() }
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
