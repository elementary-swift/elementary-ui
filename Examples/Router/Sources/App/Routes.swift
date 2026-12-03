import ElementaryRouter

@Routes
enum AppRoute {
    @Path("/") case home
    @Path("/users/:id") case user(id: Int)
    @Path("/search") case search
    @Path("/settings") case settings(SettingsRoute)
    @Path("/docs/*") case docs
}

@Routes
enum SettingsRoute {
    @Path("/") case index
    @Path("/profile") case profile
}

@Routes
enum DocsRoute {
    @Path("/") case index
    @Path("/:page") case page(page: String)
}

@QueryParams
struct SearchQuery {
    var q: String = ""
    var page: Int = 1
}
