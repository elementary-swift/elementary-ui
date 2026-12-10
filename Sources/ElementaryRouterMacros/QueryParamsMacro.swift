import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public enum QueryParamsMacro {}

extension QueryParamsMacro: ExtensionMacro {
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let structDecl = declaration.as(StructDeclSyntax.self) else {
            context.diagnose(routerDiagnostic(node, "@QueryParams can only be applied to structs", id: "query-placement"))
            return []
        }

        var names: [String] = []
        var hadError = false

        for member in structDecl.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self) else { continue }
            let isStatic = variable.modifiers.contains {
                $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class)
            }
            if isStatic { continue }

            for binding in variable.bindings {
                if let accessors = binding.accessorBlock {
                    if case .getter = accessors.accessors { continue }
                    if case let .accessors(list) = accessors.accessors,
                        list.contains(where: { $0.accessorSpecifier.tokenKind == .keyword(.get) })
                    {
                        continue
                    }
                }
                guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { continue }

                if variable.bindingSpecifier.tokenKind == .keyword(.let) {
                    context.diagnose(routerDiagnostic(binding, "Query parameters must be declared with \"var\"", id: "query-let"))
                    hadError = true
                    continue
                }
                if binding.initializer == nil {
                    context.diagnose(
                        routerDiagnostic(binding, "Query parameter \"\(identifier)\" needs a default value", id: "query-default")
                    )
                    hadError = true
                    continue
                }
                if let type = binding.typeAnnotation?.type, isOptional(type),
                    let value = binding.initializer?.value, !value.is(NilLiteralExprSyntax.self)
                {
                    context.diagnose(
                        routerDiagnostic(
                            value,
                            "Optional query parameter \"\(identifier)\" must default to nil; a missing key cannot be told apart from nil",
                            id: "query-optional-default"
                        )
                    )
                    hadError = true
                    continue
                }
                names.append(identifier)
            }
        }

        let initializers = structDecl.memberBlock.members.compactMap { $0.decl.as(InitializerDeclSyntax.self) }
        if !initializers.isEmpty, !initializers.contains(where: { $0.signature.parameterClause.parameters.isEmpty }) {
            context.diagnose(
                routerDiagnostic(
                    initializers[0],
                    "@QueryParams needs an init() that keeps every default; add \"init() {}\"",
                    id: "query-missing-init"
                )
            )
            hadError = true
        }

        if hadError { return [] }

        let access = accessModifier(of: structDecl)
        let reads = names.map { "query.read(\"\($0)\", into: &self.\($0))" }.joined(separator: "\n")
        let comparisons = (["true"] + names.map { "ElementaryRouter.__routeValuesEqual(lhs.\($0), rhs.\($0))" })
            .joined(separator: "\n&& ")
        let writes = names.map { "query.write(\"\($0)\", self.\($0), default: defaults.\($0))" }.joined(separator: "\n")

        let ext: DeclSyntax = """
            extension \(type.trimmed): ElementaryRouter.QueryParams {
                \(raw: access)init(query: ElementaryRouter.QueryItems) {
                    self.init()
                    \(raw: reads)
                }

                \(raw: access)func write(to query: inout ElementaryRouter.QueryWriter) {
                    \(raw: names.isEmpty ? "" : "let defaults = Self()")
                    \(raw: writes)
                }

                \(raw: access)static func == (lhs: Self, rhs: Self) -> Bool {
                    \(raw: comparisons)
                }
            }
            """
        return [ext.cast(ExtensionDeclSyntax.self)]
    }
}

private func isOptional(_ type: TypeSyntax) -> Bool {
    if type.is(OptionalTypeSyntax.self) || type.is(ImplicitlyUnwrappedOptionalTypeSyntax.self) { return true }
    if let identifier = type.as(IdentifierTypeSyntax.self) { return identifier.name.text == "Optional" }
    return false
}
