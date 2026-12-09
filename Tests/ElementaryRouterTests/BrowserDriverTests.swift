#if ExperimentalRouter

import Testing

@testable import ElementaryRouter

@Suite
struct BrowserDriverTests {
    final class Log {
        var entries: [String] = []
    }

    func makeState(_ log: Log, base: BasePath = .root) -> RouterState {
        let driver = BrowserHistoryDriver(
            push: { url, index in log.entries.append("push \(url) \(index)") },
            replace: { url, index in log.entries.append("replace \(url) \(index)") },
            go: { delta, silent in log.entries.append("go \(delta) \(silent)") },
            setInterceptsLinks: { value in log.entries.append("intercepts \(value)") },
            didNavigate: { index, pathChanged, hash in log.entries.append("did \(index) \(pathChanged) \(hash)") }
        )
        return RouterState(location: Location("/"), backend: .browser(driver), base: base)
    }

    @Test
    func writesHistoryURLsBelowTheBasePath() {
        let log = Log()
        let state = makeState(log, base: BasePath("/app/"))
        state.navigate(to: Location("/users/1"), kind: .push)
        state.navigate(to: Location("/"), kind: .replace)
        #expect(log.entries == ["push /app/users/1 1", "did 1 true ", "replace /app/ 1", "did 1 true "])
    }

    @Test
    func stripsTheBasePath() {
        let base = BasePath("/app/")
        #expect(base.strip("/app") == "/")
        #expect(base.strip("/app/") == "/")
        #expect(base.strip("/app?q=1") == "/?q=1")
        #expect(base.strip("/app/users/1#top") == "/users/1#top")
        #expect(base.strip("/apple") == nil)
        #expect(base.strip("/") == nil)
        #expect(BasePath("/").strip("/x") == "/x")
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
                "push /#bottom 1", "did 1 false bottom",
                "push /users/1 2", "did 2 true ",
                "did 1 true bottom",
            ]
        )
        #expect(state.location.url == "/#bottom")
    }

    @Test
    func undoesCancelledTraversals() {
        let log = Log()
        let state = makeState(log)
        state.navigate(to: Location("/a"), kind: .push)
        state.register(RouterRegistration(router: Router(state: state), guardHandler: { $0.cancel() }))
        state.browserDidTraverse(to: Location("/"), index: 0)
        #expect(log.entries.last == "go 1 true")
        #expect(state.location.path == "/a")
        #expect(state.index == 1)
    }

    @Test
    func restoresNestedLinkInterception() {
        let log = Log()
        let state = makeState(log)
        let outer = RouterRegistrationSource(state: state, registration: RouterRegistration(interceptsLinks: false)).subscribe { _ in }
        let inner = RouterRegistrationSource(state: state, registration: RouterRegistration(interceptsLinks: false)).subscribe { _ in }
        inner.cancel()
        outer.cancel()
        #expect(log.entries == ["intercepts false", "intercepts false", "intercepts false", "intercepts true"])
    }

    @Test
    func appliesChangedLinkInterception() {
        let log = Log()
        let state = makeState(log)
        let registration = RouterRegistration(interceptsLinks: true)
        let subscription = RouterRegistrationSource(state: state, registration: registration).subscribe { _ in }
        registration.interceptsLinks = false
        state.updateLinkInterception()
        subscription.cancel()
        #expect(log.entries == ["intercepts true", "intercepts false", "intercepts true"])
    }

    @Test
    func mountsEndAtSegmentBoundaries() {
        let bytes = "/settings/a".utf8Span.span
        let mount = Mount(parent: nil, type: nil, path: bytes, end: 9)
        #expect(mount.start(in: Location("/settings/b")) == 9)
        #expect(mount.start(in: Location("/settings")) == 9)
        #expect(mount.start(in: Location("/settingsx")) == nil)
    }

    @Test
    func pathMatcherDoesNotMatchOutsideItsMount() {
        let router = Router.memory(url: "/users/1")
        let docs = router.mounted(Mount(parent: nil, type: nil, location: Location("/docs/intro"), end: 5))
        let matcher = PathMatcher(router: docs)
        #expect(matcher.match("/*") == nil)
        #expect(matcher.path == "")
        #expect(PathMatcher(router: router).match("/users/:id")?["id"] == "1")
    }

    @Test
    func pushToCurrentURLReplaces() {
        let log = Log()
        let state = makeState(log)
        state.navigate(to: Location("/a"), kind: .push)
        state.navigate(to: Location("/a"), kind: .push)
        #expect(log.entries == ["push /a 1", "did 1 true ", "replace /a 1", "did 1 false "])
    }
}

#endif
