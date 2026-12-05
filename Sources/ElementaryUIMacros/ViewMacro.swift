import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public enum ViewMacro {}

let skippableAttributesForEquating = Set<String>([
    "Environment",
    "State",
    "ViewEquatableIgnored",
    "FocusState",
])

let wrappingAttributesForEquating = Set<String>([
    "Binding"
])

extension ViewMacro: ExtensionMacro {
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard !protocols.isEmpty else { return [] }

        var result: [ExtensionDeclSyntax] = []

        let needsFunctionView = protocols.contains { $0.trimmed.description == "__FunctionView" }
        let needsView = protocols.contains { $0.trimmed.description == "View" }
        let needsSVGView = protocols.contains { $0.trimmed.description == "SVGView" }
        let needsViewEquatable = protocols.contains { $0.trimmed.description == "__ViewEquatable" }
        let members = declaration.memberBlock.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }
        let access = declaration.modifiers.first {
            $0.detail == nil && ($0.name.tokenKind == .keyword(.public) || $0.name.tokenKind == .keyword(.package))
        }
        let shouldGenerateSVGView =
            declaration.inherits(named: "SVGView")
            || members.contains { $0.bodyReturnTypeContains("SVGView") }
        let shouldGenerateHTMLView = !shouldGenerateSVGView && !declaration.inherits(named: "View")

        // add _StatefulView conformance if any @State member is declared
        if needsFunctionView {
            var decls: [DeclSyntax] = []

            let environmentNames = members.filter { $0.isEnvironmentProperty }.map { $0.trimmedIdentifier!.text }
            let stateNames = members.filter { $0.isStateProperty }.map { $0.trimmedIdentifier!.text }

            var initializations: [String] = []
            if !stateNames.isEmpty {
                let stateInitializations = stateNames.map { "view._\($0).__initializeState(into: &values)" }
                initializations.append(
                    """
                    let storage = _ViewStateStorage(count: \(stateNames.count)) { values in
                        \(stateInitializations.joined(separator: "\n"))
                    }
                    """
                )
                initializations += stateNames.enumerated().map { index, name in
                    "view._\(name).__restoreState(storage: storage, index: \(index))"
                }
            }
            initializations += environmentNames.map { "view._\($0).__load(from: &context)" }
            let moves = (stateNames + environmentNames).map { "swap(&view._\($0), &old._\($0))" }

            decls.append(
                DeclSyntax(
                    """
                    \(access)static func __initializeDynamicProperties(_ view: inout Self, context: inout _DynamicPropertyContext) {
                        \(raw: initializations.joined(separator: "\n"))
                    }
                    """
                )
            )
            decls.append(
                DeclSyntax(
                    """
                    \(access)static func __moveDynamicProperties(from old: inout Self, to view: inout Self) {
                        \(raw: moves.joined(separator: "\n"))
                    }
                    """
                )
            )

            var conformances = ["__FunctionView"]
            if shouldGenerateSVGView, needsSVGView, !declaration.inherits(named: "SVGView") {
                conformances.append("SVGView")
            } else if shouldGenerateHTMLView, needsView {
                conformances.append("View")
            }

            let extensionDecl: DeclSyntax = """
                extension \(raw: type.trimmedDescription): \(raw: conformances.joined(separator: ", ")) {
                    \(raw: decls.map { $0.description }.joined(separator: "\n"))
                }
                """

            result.append(extensionDecl.cast(ExtensionDeclSyntax.self))
        }

        if needsViewEquatable {
            let properties = members
                .lazy
                .filter { $0.isStoredProperty }
                .filter { !$0.hasAnyAttribute(named: skippableAttributesForEquating) }

            let shouldNotEvenTry = properties.contains(where: { $0.isKnownToBeClosure })

            if !shouldNotEvenTry {
                let propDecls = properties.map { property in
                    let shouldUnderscore = property.hasAnyAttribute(named: wrappingAttributesForEquating)

                    let name = shouldUnderscore ? "_\(property.trimmedIdentifier!.text)" : property.trimmedIdentifier!.text
                    return DeclSyntax("&& __ViewProperty.areKnownEqual(a.\(raw: name), b.\(raw: name))")
                }

                try result.append(
                    ExtensionDeclSyntax(
                        """
                        extension \(raw: type.trimmedDescription): __ViewEquatable {
                            \(access)static func __arePropertiesEqual(a: Self, b: Self) -> Bool {
                                return true 
                                \(raw: propDecls.map { $0.description }.joined(separator: "\n"))
                            }
                        }
                        """
                    )
                )
            }
        }

        return result
    }
}

extension ViewMacro: MemberAttributeMacro {
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingAttributesFor member: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AttributeSyntax] {
        guard let variable = member.as(VariableDeclSyntax.self), variable.isBodyProperty else {
            return []
        }

        return [AttributeSyntax("@ContentBuilder")]
    }
}

extension VariableDeclSyntax {
    var isVar: Bool {
        bindingSpecifier.trimmed.text == "var"
    }

    var isBodyProperty: Bool {
        guard isVar, let trimmedIdentifier else { return false }

        return trimmedIdentifier.text == "body"
    }

    func bodyReturnTypeContains(_ text: String) -> Bool {
        guard isBodyProperty else { return false }
        return bindings.contains { binding in
            binding.typeAnnotation?.type.trimmed.description.contains(text) ?? false
        }
    }

    var trimmedIdentifier: TokenSyntax? {
        bindings.first?.pattern.as(IdentifierPatternSyntax.self)?.identifier.trimmed
    }

    var isStateProperty: Bool {
        isVar && (hasAttribute(named: "State") || hasAttribute(named: "FocusState"))
    }

    var isEnvironmentProperty: Bool {
        isVar && hasAttribute(named: "Environment")
    }

    var isInstance: Bool {
        for modifier in modifiers {
            for token in modifier.tokens(viewMode: .all) {
                if token.tokenKind == .keyword(.static) || token.tokenKind == .keyword(.class) {
                    return false
                }
            }
        }
        return true
    }

    var isStoredProperty: Bool {
        guard isInstance else { return false }

        for binding in bindings {
            if let accessorBlock = binding.accessorBlock {
                switch accessorBlock.accessors {
                case .getter:
                    return false
                case .accessors(let accessorList):
                    for accessor in accessorList {
                        let specifier = accessor.accessorSpecifier.trimmed.text
                        if specifier == "get" || specifier == "set" {
                            return false
                        }
                    }
                    continue
                }
            }
        }
        return true
    }

    var isKnownToBeClosure: Bool {
        guard var type = bindings.first?.typeAnnotation?.type else { return false }

        if let optType = type.as(OptionalTypeSyntax.self) {
            type = optType.wrappedType
        } else if let optType = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            type = optType.wrappedType
        }

        return type.is(FunctionTypeSyntax.self)
    }

    func hasAttribute(named name: String) -> Bool {
        attributes.contains { a in a.as(AttributeSyntax.self)?.trimmedName == name }
    }

    func hasAnyAttribute(named name: Set<String>) -> Bool {
        attributes.contains { a in name.contains(a.as(AttributeSyntax.self)?.trimmedName ?? "") }
    }
}

extension DeclGroupSyntax {
    func inherits(named name: String) -> Bool {
        guard
            let inheritanceClause = self.as(StructDeclSyntax.self)?.inheritanceClause
                ?? self.as(ClassDeclSyntax.self)?.inheritanceClause
                ?? self.as(EnumDeclSyntax.self)?.inheritanceClause
        else {
            return false
        }

        return inheritanceClause.inheritedTypes.contains { inheritedType in
            inheritedType.type.trimmed.description.hasPrefix(name)
        }
    }
}

extension AttributeSyntax {
    var trimmedName: String? {
        attributeName.as(IdentifierTypeSyntax.self)?.name.trimmed.text
    }
}
