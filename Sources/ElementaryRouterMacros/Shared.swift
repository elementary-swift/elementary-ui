import SwiftDiagnostics
import SwiftSyntax

struct RouterMacroDiagnostic: DiagnosticMessage {
    let message: String
    let diagnosticID: MessageID
    let severity: DiagnosticSeverity = .error

    init(_ message: String, id: String) {
        self.message = message
        self.diagnosticID = MessageID(domain: "ElementaryRouter", id: id)
    }
}

func routerDiagnostic(_ node: some SyntaxProtocol, _ message: String, id: String) -> Diagnostic {
    Diagnostic(node: Syntax(node), message: RouterMacroDiagnostic(message, id: id))
}

func stringLiteral(of attribute: AttributeSyntax) -> String? {
    guard case let .argumentList(arguments) = attribute.arguments,
        let first = arguments.first,
        let literal = first.expression.as(StringLiteralExprSyntax.self),
        literal.segments.count == 1,
        case let .stringSegment(segment) = literal.segments.first
    else { return nil }
    return segment.content.text
}

func accessModifier(of declaration: some DeclGroupSyntax) -> String {
    for modifier in declaration.modifiers {
        switch modifier.name.tokenKind {
        case .keyword(.public), .keyword(.open): return "public "
        case .keyword(.package): return "package "
        default: continue
        }
    }
    return ""
}
