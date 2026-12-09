#if ExperimentalRouter

import ElementaryRouter
import ElementaryUI
import Testing

@Route
enum DocsRoute: Equatable {
    @Path("/") case index
    @Path("/:page") case page(page: String)
}

@View
struct TestApp {
    var body: some View {
        nav {
            RouterAnchor(to: AppRoute.home, activeMatch: .exact) { "Home" }
            RouterAnchor(to: AppRoute.settings(.index), activeMatch: .prefix) { "Settings" }
        }
        RouteReader(AppRoute.self) { route in
            switch route {
            case .home: p { "home" }
            case .user(let id): p { "user \(id)" }
            case .userPosts(let id, let kind): p { "posts \(id) \(kind.rawValue)" }
            case .search: SearchPage()
            case .settings(let sub):
                section {
                    RouterAnchor(to: .relative(SettingsRoute.profile), activeMatch: .exact) { "Profile" }
                    RouterAnchor(to: .relative("teams/core"), activeMatch: .exact) { "Core" }
                    switch sub {
                    case .index: p { "settings index" }
                    case .profile: p { "profile" }
                    case .team(let team): TeamPage(team: team)
                    }
                }
            case .docs: DocsSection()
            case .file(let path): p { "file \(path)" }
            case .tag(let name):
                if name == "old" {
                    Redirect(to: AppRoute.tag(name: "new"))
                } else {
                    p { "tag \(name)" }
                }
            }
        } notFound: {
            p { "not found" }
        }
    }
}

@View
struct TeamPage {
    @Environment(#Key(\.router)) var router
    let team: String

    var body: some View {
        p { "team \(team)" }
        if case .settings(.team)? = router.route(AppRoute.self) {
            span { "matched app" }
        }
        if case .team(let name)? = router.route(SettingsRoute.self) {
            span { "matched settings \(name)" }
        }
        RouterAnchor(to: .relative(SettingsRoute.index)) { "Back" }
    }
}

@View
struct DocsSection {
    var body: some View {
        RouteReader(DocsRoute.self) { route in
            switch route {
            case .index: p { "docs index" }
            case .page(let page):
                p { "docs \(page)" }
                RouterAnchor(to: .relative(DocsRoute.index)) { "Docs home" }
            }
        } notFound: {
            p { "docs not found" }
        }
    }
}

@View
struct SearchPage {
    @Environment(#Key(\.router)) var router

    var body: some View {
        let query = router.query(SearchQuery.self)
        p { "search \(query.q ?? "-") page \(query.page)" }
        RouterAnchor(to: AppRoute.search.query(SearchQuery(q: query.q, page: query.page + 1)), activeMatch: .exact) { "Next" }
    }
}

private func render(_ url: String) -> String {
    TestApp().environment(#Key(\.router), Router.static(url: url)).render()
}

private let homeNav = #"<nav><a href="/" aria-current="page">Home</a><a href="/settings">Settings</a></nav>"#
private let plainNav = #"<nav><a href="/">Home</a><a href="/settings">Settings</a></nav>"#
private let settingsNav = #"<nav><a href="/">Home</a><a href="/settings" aria-current="true">Settings</a></nav>"#

@Suite
struct RouterRenderingTests {
    @Test
    func linksAreActiveOnlyWhenOptedIn() {
        let html = div {
            RouterAnchor(to: AppRoute.home) { "Home" }
            RouterAnchor(to: AppRoute.home, activeMatch: .exact) { "Home" }
        }
        .environment(#Key(\.router), Router.static(url: "/"))
        .render()
        #expect(html == #"<div><a href="/">Home</a><a href="/" aria-current="page">Home</a></div>"#)
    }

    @Test
    func rendersBelowABasePath() {
        let router = Router.static(url: "/app/settings?x=1", base: "/app/")
        let html = div {
            RouterAnchor(to: AppRoute.home) { "Home" }
            RouterAnchor(to: AppRoute.settings(.index), activeMatch: .exact) { "Settings" }
            Redirect(to: AppRoute.home)
        }
        .environment(#Key(\.router), router)
        .render()
        #expect(router.location.url == "/settings?x=1")
        #expect(
            html == #"<div><a href="/app/">Home</a><a href="/app/settings" aria-current="page">Settings</a>"#
                + #"<meta http-equiv="refresh" content="0; url=/app/"></div>"#
        )
    }

    @Test
    func routerAnchorsTakeChainedAttributes() {
        let html = div {
            RouterAnchor(to: AppRoute.home, activeMatch: .exact) { "Home" }.attributes(.class("nav"))
        }
        .environment(#Key(\.router), Router.static(url: "/"))
        .render()
        #expect(html == #"<div><a href="/" aria-current="page" class="nav">Home</a></div>"#)
    }

    @Test
    func rendersHome() {
        #expect(render("/") == homeNav + "<p>home</p>")
    }

    @Test
    func rendersCaptures() {
        #expect(render("/users/7") == plainNav + "<p>user 7</p>")
        #expect(render("/users/7/posts/drafts") == plainNav + "<p>posts 7 drafts</p>")
        #expect(render("/files/a/b") == plainNav + "<p>file a/b</p>")
    }

    @Test
    func rendersNotFound() {
        #expect(render("/nope") == plainNav + "<p>not found</p>")
    }

    @Test
    func resolvesRelativeLinksAgainstNestedMount() {
        #expect(
            render("/settings")
                == settingsNav
                + #"<section><a href="/settings/profile">Profile</a><a href="/settings/teams/core">Core</a><p>settings index</p></section>"#
        )
    }

    @Test
    func matchesAtEveryDepth() {
        #expect(
            render("/settings/teams/core")
                == settingsNav
                + #"<section><a href="/settings/profile">Profile</a><a href="/settings/teams/core" aria-current="page">Core</a>"#
                + #"<p>team core</p><span>matched app</span><span>matched settings core</span><a href="/settings">Back</a></section>"#
        )
    }

    @Test
    func nestedRouteReaderConsumesOpaqueTail() {
        #expect(render("/docs") == plainNav + "<p>docs index</p>")
        #expect(render("/docs/intro") == plainNav + #"<p>docs intro</p><a href="/docs">Docs home</a>"#)
        #expect(render("/docs/a/b") == plainNav + "<p>docs not found</p>")
    }

    @Test
    func readsTypedQuery() {
        #expect(
            render("/search?q=swift&page=2") == plainNav
                + #"<p>search swift page 2</p><a href="/search?q=swift&amp;page=3" aria-current="page">Next</a>"#
        )  // active state ignores the query
        #expect(render("/search") == plainNav + #"<p>search - page 1</p><a href="/search?page=2" aria-current="page">Next</a>"#)
    }

    @Test
    func rendersQueryReaderAndQueryLinks() {
        func render(_ url: String) -> String {
            QueryReader(TabQuery.self) { query in
                RouterAnchor(to: .query(TabQuery(tab: .overview)), activeMatch: .exact) { "Overview" }
                RouterAnchor(to: .query(TabQuery(tab: .images)), activeMatch: .exact) { "Images" }
                QueryReader(SearchQuery.self) { search in
                    RouterAnchor(to: .query(search.updating { $0.page += 1 }), activeMatch: .exact) { "Next" }
                }
                switch query.tab {
                case .overview: p { "overview" }
                case .images: p { "images" }
                }
            }
            .environment(#Key(\.router), Router.static(url: url))
            .render()
        }

        #expect(
            render("/search?q=x&tab=images")
                == #"<a href="/search?q=x">Overview</a><a href="/search?tab=images&amp;q=x" aria-current="page">Images</a>"#
                + #"<a href="/search?q=x&amp;page=2&amp;tab=images">Next</a><p>images</p>"#
        )
        #expect(
            render("/search?tab=nope")
                == #"<a href="/search" aria-current="page">Overview</a><a href="/search?tab=images">Images</a>"#
                + #"<a href="/search?page=2&amp;tab=nope">Next</a><p>overview</p>"#
        )
    }

    @Test
    func redirectsRenderMetaRefreshOnTheServer() {
        let html = TestApp().environment(#Key(\.router), Router.static(url: "/tags/old")).render()
        #expect(html.contains(#"<meta http-equiv="refresh" content="0; url=/tags/new">"#))
    }

    @Test
    func rendersStringPatterns() {
        func render(_ url: String) -> String {
            PathReader { path in
                if path.matches("/") {
                    p { "home" }
                } else if let m = path.match("/users/:id"), let id = m["id", as: Int.self] {
                    p { "user \(id)" }
                } else if let docs = path.match("/docs/*") {
                    docs.mount { DocsSection() }
                } else {
                    p { "not found \(path.path)" }
                }
            }
            .environment(#Key(\.router), Router.static(url: url))
            .render()
        }

        #expect(render("/") == "<p>home</p>")
        #expect(render("/users/3") == "<p>user 3</p>")
        #expect(render("/users/x") == "<p>not found /users/x</p>")
        #expect(render("/docs/intro") == #"<p>docs intro</p><a href="/docs">Docs home</a>"#)
    }

    @Test
    func mountsNamedRestCaptures() {
        let html = PathReader { path in
            if let files = path.match("/files/*path") {
                files.mount { RouterAnchor(to: .relative("raw")) { "Raw" } }
            }
        }
        .environment(#Key(\.router), Router.static(url: "/files/a/b"))
        .render()
        #expect(html == #"<a href="/files/raw">Raw</a>"#)
    }

    @Test
    func rejectedTailMatchDoesNotMount() {
        let html = PathReader { path in
            if let files = path.match("/files/*path"), files["path"] == "readme" {
                p { "readme" }
            } else {
                RouterAnchor(to: .relative("home")) { "Home" }
            }
        }
        .environment(#Key(\.router), Router.static(url: "/files/x"))
        .render()
        #expect(html == #"<a href="/home">Home</a>"#)
    }
}

@Suite
struct RouterNavigationTests {
    @Test
    func pushesAndTraversesMemoryHistory() {
        let router = Router.memory(url: "/")
        router.push(AppRoute.user(id: 1))
        router.push(.path("/search?q=a"))
        #expect(router.location.url == "/search?q=a")
        #expect(router.route(AppRoute.self) == .search)

        router.back()
        #expect(router.route(AppRoute.self) == .user(id: 1))
        router.back()
        #expect(router.location.path == "/")
        router.back()
        #expect(router.location.path == "/")
        router.forward()
        #expect(router.location.path == "/users/1")

        router.replace(AppRoute.settings(.profile))
        router.back()
        #expect(router.location.path == "/")
        router.forward()
        #expect(router.location.path == "/settings/profile")
        router.forward()
        #expect(router.location.url == "/search?q=a")
    }

    @Test
    func navigatingToCurrentURLAddsNoEntry() {
        let router = Router.memory(url: "/")
        router.push(AppRoute.user(id: 1))
        router.push(AppRoute.user(id: 1))
        router.back()
        #expect(router.location.path == "/")
    }

    @Test
    func updatesQueryKeepingPathAndUnknownKeys() {
        let router = Router.memory(url: "/search?utm=x&q=a")
        router.updateQuery(SearchQuery.self) { $0.page += 1 }
        #expect(router.location.url == "/search?q=a&page=2&utm=x")
        router.push(.query(SearchQuery(q: "b")))
        #expect(router.location.url == "/search?q=b&utm=x")
        router.back()
        #expect(router.location.url == "/search?q=a&page=2&utm=x")
    }

    @Test
    func checksActiveRoutes() {
        let router = Router.memory(url: "/settings/profile/")
        #expect(router.isActive(AppRoute.settings(.profile)))
        #expect(!router.isActive(AppRoute.settings(.index)))
        #expect(router.isActive(AppRoute.settings(.index), match: .prefix))
        #expect(router.isActive(AppRoute.home, match: .prefix))
        #expect(!router.isActive(.path("/settings/pro"), match: .prefix))
        #expect(router.isActive(.path("/settings"), match: .prefix))
    }

    @Test
    func normalizesEnteringURLs() {
        let router = Router.memory(url: "/settings//profile/")
        #expect(router.location.url == "/settings/profile")
        #expect(router.isActive(AppRoute.settings(.profile)))
        router.push(.path("/settings/profile/"))
        #expect(router.location.url == "/settings/profile")
        router.back()
        #expect(router.location.url == "/settings/profile")
        #expect(router.href(.path("/a#top").query(SearchQuery(q: "x"))) == "/a?q=x#top")
        router.push(.path("/search?q=a#top"))
        router.replace(.query(SearchQuery()))
        #expect(router.location.url == "/search")
    }

    @Test
    func resolvesRelativeStringWithoutMountFromRoot() {
        let router = Router.memory(url: "/")
        #expect(router.href(.relative("a/b?x=1")) == "/a/b?x=1")
        #expect(router.href(AppRoute.settings(.profile)) == "/settings/profile")
        #expect(router.href(AppRoute.search.query(SearchQuery(q: "x y"))) == "/search?q=x%20y")
    }
}

#endif
