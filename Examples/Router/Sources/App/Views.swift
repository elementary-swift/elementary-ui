import ElementaryRouter
import ElementaryUI

@View
struct AppView {
    @Environment(#Key(\.router)) var router

    var body: some View {
        header {
            nav {
                RouterAnchor(to: AppRoute.home, activeMatch: .exact) { "Home" }
                RouterAnchor(to: AppRoute.user(id: 1), activeMatch: .exact) { "User 1" }
                RouterAnchor(to: AppRoute.search.query(SearchQuery(q: "swift")), activeMatch: .exact) { "Search" }
                RouterAnchor(to: AppRoute.settings(.index), activeMatch: .prefix) { "Settings" }
                RouterAnchor(to: AppRoute.docs, activeMatch: .prefix) { "Docs" }
                a(.href(router.href(AppRoute.user(id: 2)))) { "Plain <a> to user 2" }
                RouterAnchor(to: AppRoute.oldProfile) { "Old profile URL" }
                RouterAnchor(to: .path("/nope")) { "Broken link" }
            }
        }
        main {
            RouteReader(AppRoute.self) { route in
                switch route {
                case .home: HomePage()
                case .user(let id): UserPage(id: id)
                case .search: SearchPage()
                case .settings: SettingsSection()
                case .docs: DocsSection()
                case .oldProfile: Redirect(to: AppRoute.settings(.profile))
                }
            } notFound: {
                NotFoundPage()
            }
        }
    }
}

@View
struct HomePage {
    var body: some View {
        h1 { "Home" }
        p { "Pick a page above." }
        div(.class("tall")) {}
        a(.href("#bottom")) { "jump" }
        p(.id("bottom")) { "bottom" }
    }
}

@View
struct NotFoundPage {
    @Environment(#Key(\.router)) var router

    var body: some View {
        h1 { "Not found" }
        p { "Nothing lives at \(router.location.path)." }
        RouterAnchor(to: AppRoute.home) { "Go home" }
    }
}

@View
struct UserPage {
    @Environment(#Key(\.router)) var router
    let id: Int

    var body: some View {
        h1 { "User \(id)" }
        button { "Next user" }
            .onClick { router.push(AppRoute.user(id: id + 1)) }
        button { "Back" }
            .onClick { router.back() }
    }
}

@View
struct SearchPage {
    @Environment(#Key(\.router)) var router

    var body: some View {
        h1 { "Search" }
        QueryReader(SearchQuery.self) { query in
            p { "Results for \"\(query.q)\", page \(query.page)" }
            RouterAnchor(to: .query(query.updating { $0.page += 1 })) { "Next page" }
        }
        button { "Back to page 1" }
            .onClick { router.updateQuery(SearchQuery.self) { $0.page = 1 } }
    }
}

@View
struct SettingsSection {
    var body: some View {
        div(.class("settings")) {
            nav {
                RouterAnchor(to: .relative(SettingsRoute.index), activeMatch: .exact) { "Overview" }
                RouterAnchor(to: .relative(SettingsRoute.profile), activeMatch: .exact) { "Profile" }
            }
            div(.class("settings-content")) {
                RouteReader(SettingsRoute.self) { route in
                    switch route {
                    case .index: p { "Settings overview" }
                    case .profile: ProfileForm()
                    }
                } notFound: {
                    p { "Settings page not found" }
                }
                .transition(.opacity.animation(.snappy))
            }
        }
    }
}

@View
struct ProfileForm {
    @State var name = ""

    var body: some View {
        section {
            h2 { "Profile" }
            input(.type(.text), .placeholder("Type to make the form dirty"))
                .bindValue($name)
            p { name.isEmpty ? "No unsaved changes" : "Unsaved changes: leaving is blocked" }
                .navigationGuard { attempt in
                    if !name.isEmpty && attempt.changesPath { attempt.cancel() }
                }
        }
    }
}

@View
struct DocsSection {
    var body: some View {
        RouteReader(DocsRoute.self) { route in
            switch route {
            case .index:
                h1 { "Docs" }
                RouterAnchor(to: .relative(DocsRoute.page(page: "intro")), activeMatch: .exact) { "Intro" }
            case .page(let page):
                h1 { "Docs: \(page)" }
                RouterAnchor(to: .relative(DocsRoute.index)) { "All docs" }
            }
        } notFound: {
            h1 { "Docs page not found" }
        }
    }
}
