import ElementaryUI

/// Whether the router handles clicks on plain same-origin `<a href>` links.
public enum LinkInterception {
    /// Same-origin link clicks navigate client-side (the default).
    case on
    /// Only ``Link`` and code navigate client-side; plain links load pages normally.
    case off
}

public extension View {
    /// Turns the router's handling of plain `<a href>` clicks on or off while this view is mounted.
    ///
    /// The most recently mounted modifier wins. Individual links opt out with a `data-router-ignore` attribute,
    /// `target`, `download`, or `rel="external"`.
    consuming func linkInterception(_ interception: LinkInterception) -> some View<Tag> {
        _LinkInterceptionView(wrapped: self, interception: interception)
    }
}

@View
struct _LinkInterceptionView<Wrapped: View> {
    @Environment(#Key(\.router)) var router

    let wrapped: Wrapped
    let interception: LinkInterception

    var body: some View<Wrapped.Tag> {
        wrapped
            .receive(LinkInterceptionSource(state: router.state, interception: interception)) { _ in }
    }
}

final class LinkInterceptionScope {
    let interception: LinkInterception

    init(_ interception: LinkInterception) {
        self.interception = interception
    }
}

struct LinkInterceptionSource: EventSource {
    typealias Event = Never

    let state: RouterState
    let interception: LinkInterception

    func subscribe(_ callback: @escaping (Never) -> Void) -> EventSourceSubscription {
        let scope = LinkInterceptionScope(interception)
        let state = state
        state.linkInterceptionScopes.append(scope)
        return EventSourceSubscription(cancel: {
            state.linkInterceptionScopes.removeAll { $0 === scope }
        })
    }
}
