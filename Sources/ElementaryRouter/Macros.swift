#if ExperimentalRouter

/// Makes an enum a ``Route``: each case is one shape of the route, declared with a ``Path(_:)`` pattern.
///
/// The macro generates ``Route/parse(from:)`` and ``Route/write(to:)``; see ``Route`` for what it writes.
///
/// ```swift
/// @Route
/// enum AppRoute {
///     @Path("/")              case home
///     @Path("/users/:id")     case user(id: Int)
///     @Path("/settings")      case settings(SettingsRoute)   // nested route type
///     @Path("/docs/*")        case docs                      // opaque tail for a nested RouteReader
///     @Path("/files/*path")   case file(path: String)        // rest-of-path capture
/// }
/// ```
///
/// Pattern rules:
/// - `:name` captures one segment into the associated value labeled `name`.
/// - `*name` captures the rest of the path; a bare `*` leaves the rest to a nested ``RouteReader``.
/// - One unlabeled associated value of a `Route` type is a nested route; it parses the rest of the path.
/// - Every associated value must be bound by the pattern. Query items belong in a ``QueryParams()`` type.
///
/// Cases are matched in declaration order.
@attached(extension, conformances: Route, names: named(parse), named(write), named(==))
public macro Route() = #externalMacro(module: "ElementaryRouterMacros", type: "RouteMacro")

/// The path pattern of a case in a ``Route()`` enum.
@attached(peer)
public macro Path(_ pattern: String) = #externalMacro(module: "ElementaryRouterMacros", type: "PathMacro")

/// Declares typed query parameters on a struct whose stored properties all have defaults.
///
/// ```swift
/// @QueryParams
/// struct SearchQuery {
///     var q: String? = nil
///     var page: Int = 1
///     var tags: [String] = []    // repeated keys: ?tags=a&tags=b
/// }
/// ```
///
/// Property names are the query keys. Values that write the same as their default are left out.
/// The macro generates ``QueryParams/init(query:)`` and ``QueryParams/write(to:)``.
@attached(extension, conformances: QueryParams, names: named(init(query:)), named(write), named(==))
public macro QueryParams() = #externalMacro(module: "ElementaryRouterMacros", type: "QueryParamsMacro")

#endif
