#if ExperimentalRouter

/// Declares a closed set of typed routes on an enum.
///
/// Every case needs a ``Path(_:)`` pattern. The macro generates parsing and printing.
///
/// ```swift
/// @Routes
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
/// - One unlabeled associated value of a `@Routes` type is a nested route; it parses the rest of the path.
/// - Every associated value must be bound by the pattern. Query items belong in a ``QueryParams()`` type.
///
/// Cases are matched in declaration order.
@attached(extension, conformances: Routes, names: named(_parse), named(_print))
public macro Routes() = #externalMacro(module: "ElementaryRouterMacros", type: "RoutesMacro")

/// The path pattern of a case in a ``Routes()`` enum.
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
/// Property names are the query keys. Values that print the same as their default are left out.
@attached(extension, conformances: QueryParams, names: named(_read), named(_print), named(_ownsKey))
public macro QueryParams() = #externalMacro(module: "ElementaryRouterMacros", type: "QueryParamsMacro")

#endif
