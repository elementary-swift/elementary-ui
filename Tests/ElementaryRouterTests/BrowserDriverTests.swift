#if ExperimentalRouter

import Testing

@testable import ElementaryRouter

@Suite
struct BrowserDriverTests {
    final class Log {
        var entries: [String] = []
    }

    func makeState(_ log: Log) -> RouterState {
        let driver = BrowserHistoryDriver(
            push: { url, index in log.entries.append("push \(url) \(index)") },
            replace: { url, index in log.entries.append("replace \(url) \(index)") },
            go: { delta, silent in log.entries.append("go \(delta) \(silent)") },
            setInterceptsLinks: { value in log.entries.append("intercepts \(value)") },
            didNavigate: { kind, index, pathChanged, hash in log.entries.append("did \(kind) \(index) \(pathChanged) \(hash)") }
        )
        return RouterState(location: Location("/"), backend: .browser(driver))
    }

    @Test
    func reportsTraversals() {
        let log = Log()
        let state = makeState(log)
        state.navigate(to: Location("/#bottom"), kind: .push)
        state.navigate(to: Location("/users/1"), kind: .push)
        state.browserDidTraverse(to: Location("/#bottom"), index: 1)
        #expect(
            log.entries == [
                "push /#bottom 1", "did push 1 false bottom",
                "push /users/1 2", "did push 2 true ",
                "did traverse 1 true bottom",
            ]
        )
        #expect(state.location.url == "/#bottom")
    }

    @Test
    func undoesCancelledTraversals() {
        let log = Log()
        let state = makeState(log)
        state.navigate(to: Location("/a"), kind: .push)
        state.guards.append(NavigationGuard(router: Router(state: state)) { $0.cancel() })
        state.browserDidTraverse(to: Location("/"), index: 0)
        #expect(log.entries.last == "go 1 true")
        #expect(state.location.path == "/a")
        #expect(state.index == 1)
    }

    @Test
    func restoresNestedLinkInterception() {
        let log = Log()
        let state = makeState(log)
        let outer = LinkInterceptionSource(state: state, scope: LinkInterceptionScope(.off)).subscribe { _ in }
        let inner = LinkInterceptionSource(state: state, scope: LinkInterceptionScope(.off)).subscribe { _ in }
        inner.cancel()
        outer.cancel()
        #expect(log.entries == ["intercepts false", "intercepts false", "intercepts false", "intercepts true"])
    }

    @Test
    func appliesChangedLinkInterception() {
        let log = Log()
        let state = makeState(log)
        let scope = LinkInterceptionScope(.on)
        let subscription = LinkInterceptionSource(state: state, scope: scope).subscribe { _ in }
        scope.interception = .off
        state.updateLinkInterception()
        subscription.cancel()
        #expect(log.entries == ["intercepts true", "intercepts false", "intercepts true"])
    }

    @Test
    func pushToCurrentURLReplaces() {
        let log = Log()
        let state = makeState(log)
        state.navigate(to: Location("/a"), kind: .push)
        state.navigate(to: Location("/a"), kind: .push)
        #expect(log.entries == ["push /a 1", "did push 1 true ", "replace /a 1", "did replace 1 false "])
    }
}

#endif
