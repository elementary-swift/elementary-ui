import ElementaryRouterMacros
import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import XCTest

final class RouteMacroDiagnosticsTests: XCTestCase {
    private let macros: [String: Macro.Type] = [
        "Route": RouteMacro.self,
        "Path": PathMacro.self,
        "QueryParams": QueryParamsMacro.self,
    ]

    private func assertDiagnostic(
        _ source: String,
        _ message: String,
        line: Int,
        column: Int,
        file: StaticString = #filePath,
        lineNumber: UInt = #line
    ) {
        assertDiagnostics(source, [DiagnosticSpec(message: message, line: line, column: column)], file: file, lineNumber: lineNumber)
    }

    private func assertDiagnostics(
        _ source: String,
        _ diagnostics: [DiagnosticSpec],
        file: StaticString = #filePath,
        lineNumber: UInt = #line
    ) {
        let expanded =
            source
            .replacingOccurrences(of: "@Route\n", with: "")
            .replacingOccurrences(of: "@QueryParams\n", with: "")
            .replacingOccurrences(of: #"@Path\("[^"]*"\) "#, with: "", options: .regularExpression)
        assertMacroExpansion(
            source,
            expandedSource: expanded,
            diagnostics: diagnostics,
            macros: macros,
            file: file,
            line: lineNumber
        )
    }

    func testExpandsToHandWritableCode() {
        assertMacroExpansion(
            """
            @Route
            public enum R {
                @Path("/") case home
                @Path("/users/:id") case user(id: Int)
                @Path("/settings") case settings(S)
                @Path("/docs/*") case docs
            }
            """,
            expandedSource: """
                public enum R {
                    case home
                    case user(id: Int)
                    case settings(S)
                    case docs
                }

                extension R: ElementaryRouter.Route {
                    public static func parse(from path: inout ElementaryRouter.RouteParser) -> Self? {
                        if path.isAtEnd {
                            return .home
                        }
                        if let route: Self = path.attempt({
                                guard $0.segment("users"), let v0 = $0.segment((Int).self), $0.isAtEnd else {
                                    return nil
                                }
                                return .user(id: v0)
                            }) {
                            return route
                        }
                        if let route: Self = path.attempt({
                                guard $0.segment("settings"), let v0 = $0.route((S).self), $0.isAtEnd else {
                                    return nil
                                }
                                return .settings(v0)
                            }) {
                            return route
                        }
                        if let route: Self = path.attempt({
                                guard $0.segment("docs") else {
                                    return nil
                                }
                                $0.tail()
                                return .docs
                            }) {
                            return route
                        }
                        return nil
                    }

                    public func write(to path: inout ElementaryRouter.RouteWriter) {
                        switch self {
                        case .home:
                            break
                        case .user(let v0):
                            path.segment("users")
                            path.segment(v0)
                        case .settings(let v0):
                            path.segment("settings")
                            path.route(v0)
                        case .docs:
                            path.segment("docs")
                        }
                    }

                    public static func == (lhs: Self, rhs: Self) -> Bool {
                        switch (lhs, rhs) {
                        case (.home, .home):
                            true
                        case (.user(let l0), .user(let r0)):
                            ElementaryRouter.__routeValuesEqual(l0, r0)
                        case (.settings(let l0), .settings(let r0)):
                            l0 == r0
                        case (.docs, .docs):
                            true
                        default:
                            false
                        }
                    }
                }
                """,
            macros: macros
        )
    }

    func testExpandsTailOnlyPattern() {
        assertMacroExpansion(
            """
            @Route
            enum R {
                @Path("/*") case any
            }
            """,
            expandedSource: """
                enum R {
                    case any
                }

                extension R: ElementaryRouter.Route {
                    static func parse(from path: inout ElementaryRouter.RouteParser) -> Self? {
                        if let route: Self = path.attempt({
                                $0.tail()
                                return .any
                            }) {
                            return route
                        }
                        return nil
                    }

                    func write(to path: inout ElementaryRouter.RouteWriter) {
                        switch self {
                        case .any:
                            break
                        }
                    }

                    static func == (lhs: Self, rhs: Self) -> Bool {
                        switch (lhs, rhs) {
                        case (.any, .any):
                            true
                        }
                    }
                }
                """,
            macros: macros
        )
    }

    func testRejectsOptionalQueryParamsWithNonNilDefault() {
        assertDiagnostic(
            """
            @QueryParams
            struct Q {
                var sort: String? = "date"
            }
            """,
            "Optional query parameter \"sort\" must default to nil; a missing key cannot be told apart from nil",
            line: 3,
            column: 25
        )
    }

    func testRequiresQueryParamsInit() {
        assertDiagnostic(
            """
            @QueryParams
            struct Q {
                var page = 1
                init(page: Int) { self.page = page }
            }
            """,
            "@QueryParams needs an init() that keeps every default; add \"init() {}\"",
            line: 4,
            column: 5
        )
    }

    func testRejectsUnboundAssociatedValues() {
        assertDiagnostic(
            """
            @Route
            enum R {
                @Path("/users/:id") case user(id: Int, tab: String)
            }
            """,
            "Associated value \"tab\" is not bound by the path pattern; routes model the path only, use a @QueryParams type for query items",
            line: 3,
            column: 30
        )
    }

    func testRejectsUnknownCaptures() {
        assertDiagnostics(
            """
            @Route
            enum R {
                @Path("/users/:id") case user(userID: Int)
            }
            """,
            [
                DiagnosticSpec(message: "Capture \"id\" has no associated value labeled \"id\"", line: 3, column: 30),
                DiagnosticSpec(
                    message:
                        "Associated value \"userID\" is not bound by the path pattern; routes model the path only, use a @QueryParams type for query items",
                    line: 3,
                    column: 30
                ),
            ]
        )
    }

    func testAcceptsQualifiedPath() {
        assertMacroExpansion(
            """
            @Route
            enum R {
                @ElementaryRouter.Path("users") case users
            }
            """,
            expandedSource: """
                enum R {
                    @ElementaryRouter.Path("users") case users
                }
                """,
            diagnostics: [DiagnosticSpec(message: "Path patterns must start with \"/\"", line: 3, column: 5)],
            macros: macros
        )
    }

    func testRequiresPathOnEveryCase() {
        assertDiagnostic(
            """
            @Route
            enum R {
                case home
            }
            """,
            "Every case of a @Route enum needs a @Path(\"...\") pattern",
            line: 3,
            column: 5
        )
    }

    func testRejectsInvalidPatterns() {
        assertDiagnostic(
            """
            @Route
            enum R {
                @Path("/files/*rest/more") case file(rest: String)
            }
            """,
            "\"*rest\" must be the last segment of a pattern",
            line: 3,
            column: 5
        )
    }

    func testRejectsNestedRouteWithTail() {
        assertDiagnostic(
            """
            @Route
            enum R {
                @Path("/docs/*") case docs(DocsRoute)
            }
            """,
            "A nested route consumes the rest of the path; it cannot be combined with \"*\"",
            line: 3,
            column: 27
        )
    }

    func testRequiresQueryDefaults() {
        assertDiagnostic(
            """
            @QueryParams
            struct Q {
                var page: Int
            }
            """,
            "Query parameter \"page\" needs a default value",
            line: 3,
            column: 9
        )
    }
}
