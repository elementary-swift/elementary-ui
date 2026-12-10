#if ExperimentalRouter

import ElementaryUI
@testable import ElementaryRouter
import Testing

@Route
enum AppRoute {
    @Path("/") case home
    @Path("/users/:id") case user(id: Int)
    @Path("/users/:id/posts/:kind") case userPosts(id: Int, kind: PostKind)
    @Path("/search") case search
    @Path("/settings") case settings(SettingsRoute)
    @Path("/docs/*") case docs
    @Path("/files/*path") case file(path: String)
    @Path("/tags/:name") case tag(name: String)
}

@Route
enum SettingsRoute {
    @Path("/") case index
    @Path("/profile") case profile
    @Path("/teams/:team") case team(team: String)
}

enum PostKind: String, CaseIterable, RouteParameter {
    case drafts, published
}

@QueryParams
struct SearchQuery: Equatable {
    var q: String? = nil
    var page: Int = 1
    var exact: Bool = false
    var tags: [String] = []
}

enum HandWrittenRoute: Route, Equatable {
    case home
    case user(id: Int)
    case settings(SettingsRoute)

    static func parse(from path: inout RouteParser) -> HandWrittenRoute? {
        path.attempt { $0.isAtEnd ? .home : nil }
            ?? path.attempt { path in
                guard path.segment("users"), let id = path.segment(Int.self) else { return nil }
                return .user(id: id)
            }
            ?? path.attempt { path in
                guard path.segment("settings"), let sub = path.route(SettingsRoute.self) else { return nil }
                return .settings(sub)
            }
    }

    func write(to path: inout RouteWriter) {
        switch self {
        case .home: break
        case .user(let id):
            path.segment("users")
            path.segment(id)
        case .settings(let sub):
            path.segment("settings")
            path.route(sub)
        }
    }
}

struct FilterQuery: QueryParams, Equatable {
    var name: String? = nil

    init(name: String? = nil) {
        self.name = name
    }

    init(query: QueryItems) {
        query.read("filter[name]", into: &name)
    }

    func write(to query: inout QueryWriter) {
        query.write("filter[name]", name)
    }
}

struct HandWrittenQuery: QueryParams, Equatable {
    var q: String? = nil
    var page: Int = 1

    init(q: String? = nil, page: Int = 1) {
        self.q = q
        self.page = page
    }

    init(query: QueryItems) {
        query.read("q", into: &q)
        query.read("page", into: &page)
    }

    func write(to query: inout QueryWriter) {
        query.write("q", q)
        query.write("page", page, default: 1)
    }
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
    @Test
    func pathRoutesCompareCaptures() {
        let path = PathRoute(path: "/42")!
        #expect(path.match("/:id") == path.match("/:id"))
        #expect(path.match("/:id") != path.match("/:slug"))
        #expect(path != path.match("/:id"))
    }

    @Test
    func catchAllReaderRendersNothingOutsideItsMatch() {
        let state = Router.static(url: "/home").state
        let docs = RouteMatch(parent: nil, type: nil, url: "/docs", prefixEnd: 5)
        let html = RouteReader(PathRoute.self) { path in p { path.path } }
            .environment(#Key(\.router), Router(state: state, routeMatch: docs))
            .render()
        #expect(html == "")
    }

    @Test(
        arguments: [
            ("/", AppRoute.home),
            ("/users/42", .user(id: 42)),
            ("/users/42/", .user(id: 42)),
            ("/users/007", .user(id: 7)),
            ("/users/+7", .user(id: 7)),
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
            (.tag(name: ""), "/tags"),
        ] as [(AppRoute, String)]
    )
    func prints(route: AppRoute, path: String) {
        #expect(route.writtenLocation.url == path)
    }

    @Test
    func readsQueryParams() {
        let items = QueryItems("?q=hello+world%21&page=3&tags=a&tags=b&unknown=1&page=9")
        #expect(SearchQuery(query: items) == SearchQuery(q: "hello world!", page: 3, exact: false, tags: ["a", "b"]))
        #expect(items["q"] == "hello world!")
        #expect(items["unknown"] == "1")
        #expect(items["missing"] == nil)
        #expect(items.values(for: "tags") == ["a", "b"])
    }

    @Test
    func keepsDefaultsForMalformedValues() {
        #expect(SearchQuery(query: QueryItems("page=abc&exact=maybe")) == SearchQuery())
        #expect(SearchQuery(query: QueryItems("exact=true")).exact)
        #expect(!SearchQuery(query: QueryItems("exact=1")).exact)
    }

    @Test
    func printsQueryParamsWithoutDefaults() {
        #expect(SearchQuery().queryItems.description == "")
        #expect(SearchQuery(q: "a&b=c+d", page: 2).queryItems.description == "q=a%26b%3Dc%2Bd&page=2")
        #expect(SearchQuery(tags: ["x", "y"]).queryItems.description == "tags=x&tags=y")
        #expect(SearchQuery(q: "a", page: 1, exact: true, tags: ["x"]).queryItems.description == "q=a&exact=true&tags=x")
        let roundTripped = SearchQuery(query: SearchQuery(q: "a&b=c+d ü", page: 2).queryItems)
        #expect(roundTripped == SearchQuery(q: "a&b=c+d ü", page: 2))
    }

    @Test
    func printsEmptyQueryValuesAsBareKeys() {
        #expect(SearchQuery(q: "").queryItems.description == "q")
        #expect(SearchQuery(query: QueryItems("q")).q == "")
        let router = Router.memory(url: "/search?debug&utm=&q=old")
        router.replace(.query(SearchQuery(q: "new")))
        #expect(router.location.query.description == "q=new&debug&utm")
    }

    @Test
    func appendedKeysReplaceKeptItems() {
        struct Tags: QueryParams {
            var tags: [String] = []
            init(tags: [String]) { self.tags = tags }
            init(query: QueryItems) { query.read("tag", into: &tags) }
            func write(to query: inout QueryWriter) {
                for tag in tags { query.append("tag", tag) }
            }
        }
        let router = Router.memory(url: "/?tag=a&x=1")
        router.replace(.query(Tags(tags: ["b", "c"])))
        #expect(router.location.query.description == "tag=b&tag=c&x=1")
    }

    @Test
    func conformsByHand() {
        #expect(HandWrittenRoute(path: "/") == .home)
        #expect(HandWrittenRoute(path: "/users/7/") == .user(id: 7))
        #expect(HandWrittenRoute(path: "/users/7/x") == nil)
        #expect(HandWrittenRoute(path: "/settings/teams/a%20b") == .settings(.team(team: "a b")))
        #expect(HandWrittenRoute.settings(.team(team: "a/b")).writtenLocation.url == "/settings/teams/a%2Fb")
        #expect(HandWrittenQuery(query: QueryItems("page=2&x=1")) == HandWrittenQuery(page: 2))
        #expect(HandWrittenQuery(q: "a").queryItems.description == "q=a")
    }

    @Test
    func queryKeysAreComparedDecoded() {
        let written = FilterQuery(name: "a b").queryItems
        #expect(written.description == "filter%5Bname%5D=a%20b")
        #expect(FilterQuery(query: written) == FilterQuery(name: "a b"))
        #expect(FilterQuery(query: QueryItems("filter[name]=x")) == FilterQuery(name: "x"))
        #expect(QueryItems("a+b=1")["a b"] == "1")

        let router = Router.memory(url: "/list?filter[name]=x&page=2")
        #expect(router.href(.query(FilterQuery(name: "y"))) == "/list?filter%5Bname%5D=y&page=2")
    }

    @Test
    func normalizesPaths() {
        #expect(Location("//users///1/?#").url == "/users/1")
        #expect(Location("/a/?q=1#top").path == "/a")
        #expect(Location("/a/?q=1#top").query.description == "q=1")
        #expect(Location("/a/?q=1#top").hash == "top")
        #expect(Location("/a#x?y").query.isEmpty)
    }

    @Test
    func matchesEndAtSegmentBoundaries() {
        let match = RouteMatch(parent: nil, type: nil, url: "/settings/a", prefixEnd: 9)
        #expect(match.start(in: Location("/settings/b")) == 9)
        #expect(match.start(in: Location("/settings")) == 9)
        #expect(match.start(in: Location("/settingsx")) == nil)
    }
}

#endif
