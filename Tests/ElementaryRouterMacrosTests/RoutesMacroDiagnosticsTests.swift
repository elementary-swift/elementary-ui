import ElementaryRouterMacros
import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import XCTest

final class RoutesMacroDiagnosticsTests: XCTestCase {
    private let macros: [String: Macro.Type] = [
        "Routes": RoutesMacro.self,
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
            .replacingOccurrences(of: "@Routes\n", with: "")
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

    func testRejectsUnboundAssociatedValues() {
        assertDiagnostic(
            """
            @Routes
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
            @Routes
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
            @Routes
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
            @Routes
            enum R {
                case home
            }
            """,
            "Every case of a @Routes enum needs a @Path(\"...\") pattern",
            line: 3,
            column: 5
        )
    }

    func testRejectsInvalidPatterns() {
        assertDiagnostic(
            """
            @Routes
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
            @Routes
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
