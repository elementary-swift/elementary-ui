import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public enum RouteMacro {}
public enum PathMacro {}

// MARK: @Path (marker only)

extension PathMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard declaration.is(EnumCaseDeclSyntax.self) else {
            context.diagnose(routerDiagnostic(node, "@Path can only be applied to enum cases of a @Route enum", id: "path-placement"))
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

// MARK: @Route

extension RouteMacro: ExtensionMacro {
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            context.diagnose(routerDiagnostic(node, "@Route can only be applied to enums", id: "route-placement"))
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
                    routerDiagnostic(caseDecl, "Every case of a @Route enum needs a @Path(\"...\") pattern", id: "missing-path")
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
        let writeCode = cases.map(generateWrite).joined(separator: "\n")
        let switchBody = cases.isEmpty ? "break" : "switch self {\n\(writeCode)\n}"
        let equalCases = cases.map(generateEqual).joined(separator: "\n")
        let equalBody =
            cases.isEmpty
            ? "true"
            : "switch (lhs, rhs) {\n\(equalCases)\n\(cases.count > 1 ? "default: false\n" : "")}"

        let ext: DeclSyntax = """
            extension \(type.trimmed): ElementaryRouter.Route {
                \(raw: access)static func parse(from path: inout ElementaryRouter.RouteParser) -> Self? {
                    \(raw: parseCode)
                    return nil
                }

                \(raw: access)func write(to path: inout ElementaryRouter.RouteWriter) {
                    \(raw: switchBody)
                }

                \(raw: access)static func == (lhs: Self, rhs: Self) -> Bool {
                    \(raw: equalBody)
                }
            }
            """

        return [ext.formatted().cast(ExtensionDeclSyntax.self)]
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

    /// Associated values are bound as `v0`, `v1`, … so labels never shadow `path`.
    private static func generateParse(_ routeCase: RouteCase) -> String {
        var conditions: [String] = []
        var endsWithTail = false

        for token in routeCase.tokens {
            switch token {
            case let .literal(text):
                conditions.append("$0.segment(\"\(text)\")")
            case let .capture(name):
                let index = routeCase.values.firstIndex { $0.label == name }!
                conditions.append("let v\(index) = $0.segment((\(routeCase.values[index].type)).self)")
            case let .rest(name):
                let index = routeCase.values.firstIndex { $0.label == name }!
                conditions.append("let v\(index) = $0.rest((\(routeCase.values[index].type)).self)")
            case .tail:
                endsWithTail = true
            }
        }
        if let nestedIndex = routeCase.nestedIndex {
            conditions.append("let v\(nestedIndex) = $0.route((\(routeCase.values[nestedIndex].type)).self)")
        }
        if !endsWithTail {
            conditions.append("$0.isAtEnd")
        }

        let construction: String
        if routeCase.values.isEmpty {
            construction = ".\(routeCase.name)"
        } else {
            let arguments = routeCase.values.indices.map { index in
                routeCase.values[index].label.map { "\($0): v\(index)" } ?? "v\(index)"
            }
            construction = ".\(routeCase.name)(\(arguments.joined(separator: ", ")))"
        }

        if conditions == ["$0.isAtEnd"] {
            return "if path.isAtEnd { return \(construction) }"
        }

        var lines = conditions.isEmpty ? [] : ["guard \(conditions.joined(separator: ", ")) else { return nil }"]
        if endsWithTail { lines.append("$0.tail()") }
        lines.append("return \(construction)")
        return "if let route: Self = path.attempt({\n\(lines.joined(separator: "\n"))\n}) { return route }"
    }

    /// Strings compare by UTF-8 bytes, so a generated `==` never pulls in Unicode normalization.
    private static func generateEqual(_ routeCase: RouteCase) -> String {
        guard !routeCase.values.isEmpty else { return "case (.\(routeCase.name), .\(routeCase.name)): true" }
        let indices = routeCase.values.indices
        let lhs = indices.map { "let l\($0)" }.joined(separator: ", ")
        let rhs = indices.map { "let r\($0)" }.joined(separator: ", ")
        let comparisons = indices.map { index in
            index == routeCase.nestedIndex ? "l\(index) == r\(index)" : "ElementaryRouter.__routeValuesEqual(l\(index), r\(index))"
        }
        return "case (.\(routeCase.name)(\(lhs)), .\(routeCase.name)(\(rhs))): \(comparisons.joined(separator: " && "))"
    }

    private static func generateWrite(_ routeCase: RouteCase) -> String {
        let bindings =
            routeCase.values.isEmpty ? "" : "(" + routeCase.values.indices.map { "let v\($0)" }.joined(separator: ", ") + ")"

        var statements: [String] = []
        for token in routeCase.tokens {
            switch token {
            case let .literal(text):
                statements.append("path.segment(\"\(text)\")")
            case let .capture(name):
                statements.append("path.segment(v\(routeCase.values.firstIndex { $0.label == name }!))")
            case let .rest(name):
                statements.append("path.rest(v\(routeCase.values.firstIndex { $0.label == name }!))")
            case .tail:
                break
            }
        }
        if let nestedIndex = routeCase.nestedIndex {
            statements.append("path.route(v\(nestedIndex))")
        }
        if statements.isEmpty { statements.append("break") }

        return "case .\(routeCase.name)\(bindings):\n    " + statements.joined(separator: "\n    ")
    }
}
