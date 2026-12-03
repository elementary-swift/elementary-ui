/// Where a navigation API goes, resolved against the mounts of a router when it is used.
enum Destination: Equatable {
    case location(Location)
    case relative(Relative)
    case relativeURL(String)
    case query(QueryUpdate)

    static func route<R: Routes>(_ route: R, query: QueryItems = .empty) -> Self {
        .location(Location(pathBytes: route.pathBytes, query: query))
    }

    static func route<R: Routes>(relative route: R, query: QueryItems = .empty) -> Self {
        .relative(Relative(route, query: query))
    }

    func resolve(in router: Router) -> Location {
        switch self {
        case let .location(location):
            location
        case let .relative(relative):
            Location(pathBytes: Array(router.relativePrefix(for: relative.typeID)) + relative.routeBytes, query: relative.query)
        case let .relativeURL(url):
            router.relativeLocation(url)
        case let .query(update):
            Location(pathBytes: router.state.store.path, query: update.apply(router.state.store.query))
        }
    }
}

/// A route printed without its prefix; the prefix is the route type's mount when the destination resolves.
struct Relative: Equatable {
    let typeID: ObjectIdentifier
    let routeBytes: [UInt8]
    let query: QueryItems

    init<R: Routes>(_ route: R, query: QueryItems) {
        var printer = RoutePrinter()
        route._print(into: &printer)
        typeID = ObjectIdentifier(R.self)
        routeBytes = printer.bytes
        self.query = query
    }
}

/// A typed query on the current path, merged into the current query when the destination resolves.
struct QueryUpdate: Equatable {
    let typeID: ObjectIdentifier
    let value: QueryItems
    let apply: (QueryItems) -> QueryItems
    /// The query as the type reads it, so keys it does not own do not affect the active state.
    let canonical: (QueryItems) -> QueryItems

    init<Q: QueryParams>(_ query: Q) {
        typeID = ObjectIdentifier(Q.self)
        value = query.queryItems
        apply = { query.merged(into: $0) }
        canonical = { Q($0).queryItems }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.typeID == rhs.typeID && lhs.value == rhs.value
    }
}
