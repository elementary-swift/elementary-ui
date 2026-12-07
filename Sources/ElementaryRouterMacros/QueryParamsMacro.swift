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
                names.append(identifier)
            }
        }

        if hadError { return [] }

        let access = accessModifier(of: structDecl)
        let reads = names.map { "items._read(\"\($0)\", into: &self.\($0))" }.joined(separator: "\n")
        let prints = names.map { "printer._write(\"\($0)\", self.\($0), default: __defaults.\($0))" }.joined(separator: "\n")
        let ownsKey =
            names.isEmpty ? "false" : names.map { "ElementaryRouter.QueryItems._key(key, is: \"\($0)\")" }.joined(separator: " || ")

        let ext: DeclSyntax = """
            extension \(type.trimmed): ElementaryRouter.QueryParams {
                \(raw: access)mutating func _read(from items: ElementaryRouter.QueryItems) {
                    \(raw: reads)
                }

                \(raw: access)func _print(into printer: inout ElementaryRouter.QueryPrinter) {
                    \(raw: names.isEmpty ? "" : "let __defaults = Self()")
                    \(raw: prints)
                }

                \(raw: access)static func _ownsKey(_ key: UTF8Span) -> Bool {
                    \(raw: ownsKey)
                }
            }
            """
        return [ext.cast(ExtensionDeclSyntax.self)]
    }
}
