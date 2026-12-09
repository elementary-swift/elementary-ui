#if ExperimentalRouter

import ElementaryRouter
import Reactivity
import Testing

@testable import ElementaryUI

@View
private struct ReactiveApp {
    var body: some View {
        Track(name: "App") {
            RouteReader(AppRoute.self) { route in
                Track(name: "switch") {
                    switch route {
                    case .home: Track(name: "home") { p { "home" } }
                    case .user(let id): UserView(id: id)
                    case .search: QueryReader()
                    default: p { "other" }
                    }
                }
            } notFound: {
                p { "not found" }
            }
        }
    }
}

@View
private struct UserView {
    let id: Int
    var body: some View {
        Track(name: "user \(id)") { p { "user \(id)" } }
    }
}

@View
private struct QueryReader {
    @Environment(#Key(\.router)) var router

    var body: some View {
        let query = router.query(SearchQuery.self)
        Track(name: "query \(query.page)") { p { "page \(query.page)" } }
    }
}

@Suite
struct RouterReactivityTests {
    @Test
    func rerendersOnPathChange() {
        let router = Router.memory(url: "/")
        let calls = trackUpdating {
            ReactiveApp().environment(#Key(\.router), router)
        } toggle: {
            router.push(AppRoute.user(id: 1))
        }
        #expect(calls == ["switch", "user 1"])
    }

    @Test
    func updatesCaptureInPlace() {
        let router = Router.memory(url: "/users/1")
        let calls = trackUpdating {
            ReactiveApp().environment(#Key(\.router), router)
        } toggle: {
            router.push(AppRoute.user(id: 2))
        }
        #expect(calls == ["switch", "user 2"])
    }

    @Test
    func queryChangeOnlyUpdatesQueryReaders() {
        let router = Router.memory(url: "/search")
        let calls = trackUpdating {
            ReactiveApp().environment(#Key(\.router), router)
        } toggle: {
            router.updateQuery(SearchQuery.self) { $0.page = 3 }
        }
        #expect(calls == ["query 3"])
    }

    @Test
    func guardsCancelAndRedirect() {
        let router = Router.memory(url: "/")
        var isDirty = true
        let dom = TestDOM()
        dom.mount {
            RouteReader(AppRoute.self) { route in
                switch route {
                case .home:
                    p { "home" }
                        .navigationGuard { attempt in
                            if isDirty { attempt.cancel() }
                            if case .tag(name: "old")? = AppRoute(path: attempt.destination.path) {
                                attempt.redirect(to: AppRoute.tag(name: "new"))
                            }
                        }
                default:
                    p { "other" }
                }
            } notFound: {
                p { "not found" }
            }
            .environment(#Key(\.router), router)
        }
        dom.runNextFrame()

        router.push(AppRoute.user(id: 1))
        #expect(router.location.path == "/")

        isDirty = false
        router.push(AppRoute.tag(name: "old"))
        #expect(router.location.path == "/tags/new")
        dom.runNextFrame()

        // the guard unregistered with its view
        router.push(AppRoute.tag(name: "old"))
        #expect(router.location.path == "/tags/old")
    }

    @Test
    func cancelledTraversalRedirectKeepsTheIndex() {
        let router = Router.memory(url: "/")
        var isBlocking = true
        let dom = TestDOM()
        dom.mount {
            p { "app" }
                .navigationGuard { attempt in
                    guard isBlocking else { return }
                    switch attempt.destination.path {
                    case "/users/1": attempt.redirect(to: AppRoute.tag(name: "x"))
                    case "/tags/x": attempt.cancel()
                    default: break
                    }
                }
                .environment(#Key(\.router), router)
        }
        dom.runNextFrame()

        isBlocking = false
        router.push(AppRoute.user(id: 1))
        router.push(AppRoute.user(id: 2))
        isBlocking = true
        router.back()
        #expect(router.location.path == "/users/2")

        isBlocking = false
        router.back()
        #expect(router.location.path == "/users/1")
    }

    @Test
    func guardsSeeTheLatestHandler() {
        let router = Router.memory(url: "/")
        let form = GuardedFormModel()
        let dom = TestDOM()
        dom.mount { GuardedFormHost(model: form).environment(#Key(\.router), router) }
        dom.runNextFrame()

        form.isDirty = true
        dom.runNextFrame()
        router.push(AppRoute.user(id: 1))
        #expect(router.location.path == "/")

        form.isDirty = false
        dom.runNextFrame()
        router.push(AppRoute.user(id: 1))
        #expect(router.location.path == "/users/1")
    }
}

@Reactive
final class GuardedFormModel {
    var isDirty = false
}

@View
private struct GuardedFormHost {
    let model: GuardedFormModel

    var body: some View {
        GuardedForm(isDirty: model.isDirty)
    }
}

@View
private struct GuardedForm {
    let isDirty: Bool

    var body: some View {
        p { "form" }
            .navigationGuard { attempt in
                if isDirty { attempt.cancel() }
            }
    }
}

#endif
