import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public enum RoutesMacro {}
public enum PathMacro {}

// MARK: @Path (marker only)

extension PathMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard declaration.is(EnumCaseDeclSyntax.self) else {
            context.diagnose(routerDiagnostic(node, "@Path can only be applied to enum cases of a @Routes enum", id: "path-placement"))
            return []
        }
        return []
    }
}

// MARK: pattern model

enum PatternToken: Equatable {
    case literal(String)
    case capture(String)
    case rest(String)
    case tail
}

struct PatternError: Error { var message: String }

func parsePattern(_ pattern: String) -> Result<[PatternToken], PatternError> {
    guard pattern.hasPrefix("/") else {
        return .failure(PatternError(message: "Path patterns must start with \"/\""))
    }
    let segments = pattern.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
    var tokens: [PatternToken] = []
    for (index, segment) in segments.enumerated() {
        let isLast = index == segments.count - 1
        if segment == "*" {
            guard isLast else { return .failure(PatternError(message: "\"*\" must be the last segment of a pattern")) }
            tokens.append(.tail)
        } else if segment.hasPrefix("*") {
            guard isLast else { return .failure(PatternError(message: "\"\(segment)\" must be the last segment of a pattern")) }
            let name = String(segment.dropFirst())
            guard isValidIdentifier(name) else { return .failure(PatternError(message: "\"\(name)\" is not a valid capture name")) }
            tokens.append(.rest(name))
        } else if segment.hasPrefix(":") {
            let name = String(segment.dropFirst())
            guard isValidIdentifier(name) else { return .failure(PatternError(message: "\"\(name)\" is not a valid capture name")) }
            tokens.append(.capture(name))
        } else {
            for scalar in segment.unicodeScalars where !isAllowedLiteralScalar(scalar) {
                return .failure(
                    PatternError(message: "Path segment \"\(segment)\" contains \"\(scalar)\"; use only unreserved URL characters")
                )
            }
            tokens.append(.literal(segment))
        }
    }
    return .success(tokens)
}

private func isValidIdentifier(_ name: String) -> Bool {
    guard let first = name.unicodeScalars.first, first == "_" || first.properties.isAlphabetic else { return false }
    return name.unicodeScalars.allSatisfy { $0 == "_" || $0.properties.isAlphabetic || ("0"..."9").contains($0) }
}

private func isAllowedLiteralScalar(_ scalar: Unicode.Scalar) -> Bool {
    if ("a"..."z").contains(scalar) || ("A"..."Z").contains(scalar) || ("0"..."9").contains(scalar) { return true }
    return "-._~!$'()*,;:@&+=".unicodeScalars.contains(scalar)
}

/// `@Path` or `@ElementaryRouter.Path`.
private func isPathAttribute(_ name: TypeSyntax) -> Bool {
    if let identifier = name.as(IdentifierTypeSyntax.self) { return identifier.name.text == "Path" }
    if let member = name.as(MemberTypeSyntax.self) {
        return member.name.text == "Path" && member.baseType.trimmedDescription == "ElementaryRouter"
    }
    return false
}

private struct AssociatedValue {
    var label: String?
    var type: TypeSyntax
}

private struct RouteCase {
    var name: String
    var tokens: [PatternToken]
    var values: [AssociatedValue]
    /// Index of the unlabeled nested-route value, if any.
    var nestedIndex: Int?
}

// MARK: @Routes

extension RoutesMacro: ExtensionMacro {
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            context.diagnose(routerDiagnostic(node, "@Routes can only be applied to enums", id: "routes-placement"))
            return []
        }

        var cases: [RouteCase] = []
        var hadError = false

        for member in enumDecl.memberBlock.members {
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else { continue }

            let pathAttribute = caseDecl.attributes.lazy
                .compactMap { $0.as(AttributeSyntax.self) }
                .first { isPathAttribute($0.attributeName) }

            guard let pathAttribute else {
                context.diagnose(
                    routerDiagnostic(caseDecl, "Every case of a @Routes enum needs a @Path(\"...\") pattern", id: "missing-path")
                )
                hadError = true
                continue
            }

            guard caseDecl.elements.count == 1, let element = caseDecl.elements.first else {
                context.diagnose(routerDiagnostic(caseDecl, "Declare one case per @Path", id: "multiple-elements"))
                hadError = true
                continue
            }

            guard let pattern = stringLiteral(of: pathAttribute) else {
                context.diagnose(routerDiagnostic(pathAttribute, "@Path expects a string literal", id: "path-literal"))
                hadError = true
                continue
            }

            let tokens: [PatternToken]
            switch parsePattern(pattern) {
            case let .success(parsed): tokens = parsed
            case let .failure(error):
                context.diagnose(routerDiagnostic(pathAttribute, error.message, id: "invalid-pattern"))
                hadError = true
                continue
            }

            let values: [AssociatedValue] =
                element.parameterClause?.parameters.map {
                    AssociatedValue(label: $0.firstName?.text == "_" ? nil : $0.firstName?.text, type: $0.type.trimmed)
                } ?? []

            if let routeCase = validate(
                name: element.name.text,
                tokens: tokens,
                values: values,
                node: Syntax(element),
                context: context
            ) {
                cases.append(routeCase)
            } else {
                hadError = true
            }
        }

        if hadError { return [] }

        let access = accessModifier(of: enumDecl)
        let parseCode = cases.map(generateParse).joined(separator: "\n")
        let printCode = cases.map(generatePrint).joined(separator: "\n")
        let switchBody = cases.isEmpty ? "break" : "switch self {\n\(printCode)\n}"

        let ext: DeclSyntax = """
            extension \(type.trimmed): ElementaryRouter.Routes {
                \(raw: access)static func _parse(_ parser: inout ElementaryRouter.RouteParser) -> Self? {
                    \(raw: parseCode)
                    return nil
                }

                \(raw: access)func _print(into printer: inout ElementaryRouter.RoutePrinter) {
                    \(raw: switchBody)
                }
            }
            """

        return [ext.cast(ExtensionDeclSyntax.self)]
    }

    private static func validate(
        name: String,
        tokens: [PatternToken],
        values: [AssociatedValue],
        node: Syntax,
        context: some MacroExpansionContext
    ) -> RouteCase? {
        var ok = true
        var boundNames: [String] = []
        let hasTail = tokens.contains(.tail)
        let hasRest = tokens.contains { if case .rest = $0 { true } else { false } }

        for token in tokens {
            switch token {
            case let .capture(captureName), let .rest(captureName):
                if boundNames.contains(captureName) {
                    context.diagnose(routerDiagnostic(node, "Capture \"\(captureName)\" is used more than once", id: "duplicate-capture"))
                    ok = false
                }
                boundNames.append(captureName)
                if !values.contains(where: { $0.label == captureName }) {
                    context.diagnose(
                        routerDiagnostic(
                            node,
                            "Capture \"\(captureName)\" has no associated value labeled \"\(captureName)\"",
                            id: "unknown-capture"
                        )
                    )
                    ok = false
                }
            default:
                break
            }
        }

        var nestedIndex: Int?
        for (index, value) in values.enumerated() {
            if let label = value.label {
                if !boundNames.contains(label) {
                    context.diagnose(
                        routerDiagnostic(
                            node,
                            "Associated value \"\(label)\" is not bound by the path pattern; routes model the path only, use a @QueryParams type for query items",
                            id: "unbound-value"
                        )
                    )
                    ok = false
                }
            } else if nestedIndex == nil {
                nestedIndex = index
            } else {
                context.diagnose(
                    routerDiagnostic(
                        node,
                        "A route case can embed at most one nested route (the unlabeled associated value)",
                        id: "multiple-nested"
                    )
                )
                ok = false
            }
        }

        if nestedIndex != nil, hasTail || hasRest {
            context.diagnose(
                routerDiagnostic(
                    node,
                    "A nested route consumes the rest of the path; it cannot be combined with \"*\"",
                    id: "nested-with-tail"
                )
            )
            ok = false
        }

        guard ok else { return nil }
        return RouteCase(name: name, tokens: tokens, values: values, nestedIndex: nestedIndex)
    }

    private static func generateParse(_ routeCase: RouteCase) -> String {
        var conditions: [String] = []
        var captureIndex = 0
        var endsOpen = false

        for token in routeCase.tokens {
            switch token {
            case let .literal(text):
                conditions.append("p._literal(\"\(text)\")")
            case let .capture(name):
                let type = routeCase.values.first { $0.label == name }!.type
                conditions.append("let __c\(captureIndex) = p._segment()")
                conditions.append("let __v_\(name) = (\(type))(routeComponent: __c\(captureIndex))")
                captureIndex += 1
            case let .rest(name):
                let type = routeCase.values.first { $0.label == name }!.type
                conditions.append("let __v_\(name) = (\(type))(routeComponent: p._rest())")
                endsOpen = true
            case .tail:
                conditions.append("p._tail()")
                endsOpen = true
            }
        }

        if let nestedIndex = routeCase.nestedIndex {
            let type = routeCase.values[nestedIndex].type
            conditions.append("p._mount((\(type)).self)")
            conditions.append("let __nested = (\(type))._parse(&p)")
        } else if !endsOpen {
            conditions.append("p._isAtEnd")
        }

        let construction: String
        if routeCase.values.isEmpty {
            construction = ".\(routeCase.name)"
        } else {
            let arguments = routeCase.values.map { value in
                value.label.map { "\($0): __v_\($0)" } ?? "__nested"
            }
            construction = ".\(routeCase.name)(\(arguments.joined(separator: ", ")))"
        }

        if conditions == ["p._isAtEnd"] {
            return """
                if parser._isAtEnd {
                    return \(construction)
                }
                """
        }

        let conditionList = conditions.joined(separator: ",\n        ")
        return """
            do {
                var p = parser
                if \(conditionList) {
                    parser = p
                    return \(construction)
                }
            }
            """
    }

    private static func generatePrint(_ routeCase: RouteCase) -> String {
        let bindings: String
        if routeCase.values.isEmpty {
            bindings = ""
        } else {
            bindings = "(" + routeCase.values.indices.map { "let __p\($0)" }.joined(separator: ", ") + ")"
        }

        var statements: [String] = []
        for token in routeCase.tokens {
            switch token {
            case let .literal(text):
                statements.append("printer._literal(\"\(text)\")")
            case let .capture(name):
                let index = routeCase.values.firstIndex { $0.label == name }!
                statements.append("printer._segment(__p\(index))")
            case let .rest(name):
                let index = routeCase.values.firstIndex { $0.label == name }!
                statements.append("printer._rest(__p\(index))")
            case .tail:
                break
            }
        }
        if let nestedIndex = routeCase.nestedIndex {
            statements.append("__p\(nestedIndex)._print(into: &printer)")
        }
        if statements.isEmpty { statements.append("break") }

        return "case .\(routeCase.name)\(bindings):\n    " + statements.joined(separator: "\n    ")
    }
}
