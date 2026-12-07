#if ExperimentalRouter

import ElementaryRouter
import Testing

@Routes
enum AppRoute: Equatable {
    @Path("/") case home
    @Path("/users/:id") case user(id: Int)
    @Path("/users/:id/posts/:kind") case userPosts(id: Int, kind: PostKind)
    @Path("/search") case search
    @Path("/settings") case settings(SettingsRoute)
    @Path("/docs/*") case docs
    @Path("/files/*path") case file(path: String)
    @Path("/tags/:name") case tag(name: String)
}

@Routes
enum SettingsRoute: Equatable {
    @Path("/") case index
    @Path("/profile") case profile
    @Path("/teams/:team") case team(team: String)
}

enum PostKind: String, RouteParameter {
    case drafts, published
}

@QueryParams
struct SearchQuery: Equatable {
    var q: String? = nil
    var page: Int = 1
    var exact: Bool = false
    var tags: [String] = []
}

enum Tab: String, RouteParameter {
    case overview, images
}

@QueryParams
struct TabQuery {
    var tab: Tab = .overview
}

@Suite
struct RouteParsingTests {
    @Test(
        arguments: [
            ("/", AppRoute.home),
            ("", AppRoute.home),
            ("/users/42", .user(id: 42)),
            ("/users/42/", .user(id: 42)),
            ("/users/-3", .user(id: -3)),
            ("/users/-9223372036854775808", .user(id: .min)),
            ("/users/7/posts/drafts", .userPosts(id: 7, kind: .drafts)),
            ("/search?q=x#top", .search),
            ("/settings", .settings(.index)),
            ("/settings/", .settings(.index)),
            ("/settings/profile", .settings(.profile)),
            ("/settings/teams/a%20b", .settings(.team(team: "a b"))),
            ("/docs", .docs),
            ("/docs/intro/getting-started", .docs),
            ("/files/a/b/c.txt", .file(path: "a/b/c.txt")),
            ("/files", .file(path: "")),
            ("/tags/caf%C3%A9", .tag(name: "café")),
        ] as [(String, AppRoute)]
    )
    func parses(path: String, route: AppRoute) {
        #expect(AppRoute(path: path) == route)
    }

    @Test(arguments: [
        "/users", "/users/abc", "/users/1/2", "/usersx/1", "/users/7/posts/other",
        "/settings/nope", "/nope", "/users/99999999999999999999999",
        "/users/9223372036854775808", "/users/-9223372036854775809", "/users/-",
    ])
    func rejects(path: String) {
        #expect(AppRoute(path: path) == nil)
    }

    @Test(
        arguments: [
            (AppRoute.home, "/"),
            (.user(id: 42), "/users/42"),
            (.userPosts(id: 7, kind: .published), "/users/7/posts/published"),
            (.settings(.index), "/settings"),
            (.settings(.profile), "/settings/profile"),
            (.settings(.team(team: "a b/c")), "/settings/teams/a%20b%2Fc"),
            (.docs, "/docs"),
            (.file(path: "a/b c"), "/files/a/b%20c"),
            (.file(path: "/a/b/"), "/files/a/b"),
            (.file(path: ""), "/files"),
            (.tag(name: "café"), "/tags/caf%C3%A9"),
        ] as [(AppRoute, String)]
    )
    func prints(route: AppRoute, path: String) {
        #expect(route.path == path)
        #expect(AppRoute(path: route.path) == route || route == .file(path: "/a/b/"))
    }

    @Test
    func readsQueryParams() {
        let items = QueryItems("?q=hello+world%21&page=3&tags=a&tags=b&unknown=1&page=9")
        #expect(SearchQuery(items) == SearchQuery(q: "hello world!", page: 3, exact: false, tags: ["a", "b"]))
        #expect(items["q"] == "hello world!")
        #expect(items["unknown"] == "1")
        #expect(items["missing"] == nil)
        #expect(items.values(for: "tags") == ["a", "b"])
    }

    @Test
    func keepsDefaultsForMalformedValues() {
        #expect(SearchQuery(QueryItems("page=abc&exact=maybe")) == SearchQuery())
        #expect(SearchQuery(QueryItems("exact=true")).exact)
    }

    @Test
    func printsQueryParamsWithoutDefaults() {
        #expect(SearchQuery().queryItems.description == "")
        #expect(SearchQuery(q: "a&b=c+d", page: 2).queryItems.description == "q=a%26b%3Dc%2Bd&page=2")
        #expect(SearchQuery(tags: ["x", "y"]).queryItems.description == "tags=x&tags=y")
        let roundTripped = SearchQuery(SearchQuery(q: "a&b=c+d ü", page: 2).queryItems)
        #expect(roundTripped == SearchQuery(q: "a&b=c+d ü", page: 2))
    }

    @Test
    func mergesQueryKeepingUnknownKeys() {
        let router = Router.memory(url: "/search?utm=x&q=old&page=4")
        router.replace(.query(SearchQuery(q: "new")))
        #expect(router.location.query.description == "q=new&utm=x")
    }

    @Test
    func printsEmptyQueryValuesAsBareKeys() {
        #expect(SearchQuery(q: "").queryItems.description == "q")
        #expect(SearchQuery(QueryItems("q")).q == "")
        let router = Router.memory(url: "/search?debug&utm=&q=old")
        router.replace(.query(SearchQuery(q: "new")))
        #expect(router.location.query.description == "q=new&debug&utm")
    }

    @Test
    func addsMissingLeadingSlash() {
        #expect(Location("about?x=1").url == "/about?x=1")
        #expect(Location("").path == "/")
        #expect(Location("https://example.com").path == "/")
    }
}

#endif
